using Toybox.Application.Storage;
using Toybox.Attention;
using Toybox.Math;
using Toybox.Sensor;
using Toybox.Timer;
using Toybox.WatchUi;

// Club data: radius turns wrist rotation (rad/s) into clubhead speed (m/s).
// The radius values are starting guesses, which calibration corrects.
class SwingModel {
    const NAMES  = ["Driver", "7 iron", "Wedge"];
    const RADIUS = [2.0, 1.75, 1.65];
    const SMASH  = [1.45, 1.33, 1.22];
    const LAUNCH = [13.0, 18.0, 26.0];
    const SPIN   = [2700, 6500, 8800];

    const TRIGGER = 600.0; // deg/s needed for a full swing
    const SOFT    = 350.0; // lower for the wedge, so short shots count

    // :menu, :select, :course, :armed, :flying, :holed, :result, :error
    var state = :menu;
    var onCourse = false;
    var course = null;
    var frame = 0;         // animation frame of the flight
    var club = 0;
    var rate = 25;
    var peak = 0.0;        // deg/s
    var tempo = null;
    var headSpeed = 0.0;   // m/s
    var shot = null;

    private var samples = [];
    private var timer = null;

    function initialize() {
    }

    function factor() {
        var f = Storage.getValue("factor" + club);
        return f == null ? 1.0 : f;
    }

    function toggleMode() {
        onCourse = !onCourse;
        WatchUi.requestUpdate();
    }

    function start() {
        if (onCourse) {
            course = new Course();
            club = 0;
            state = :course;
        } else {
            state = :select;
        }
        WatchUi.requestUpdate();
    }

    function changeClub(step) {
        club = (club + step + NAMES.size()) % NAMES.size();
        WatchUi.requestUpdate();
    }

    function arm() {
        samples = [];
        var max = 25;
        if (Sensor has :getMaxSampleRateForSensorType) {
            max = Sensor.getMaxSampleRateForSensorType(:gyroscope);
        } else if (Sensor has :getMaxSampleRate) {
            max = Sensor.getMaxSampleRate();
        }
        rate = max > 100 ? 100 : max;
        try {
            Sensor.registerSensorDataListener(method(:onData), {
                :period => 1,
                :gyroscope => { :enabled => true, :sampleRate => rate }
            });
            state = :armed;
            buzz(200);
        } catch (e) {
            state = :error;
        }
        WatchUi.requestUpdate();
    }

    // BACK: one step towards the menu.
    function back() {
        stop();
        if (state == :armed) {
            state = onCourse ? :course : :select;
        } else if (state == :result) {
            state = :select;
        } else if (state == :flying) {
            land();
            return;
        } else {
            state = :menu;
        }
        WatchUi.requestUpdate();
    }

    // Release the sensor and the animation timer.
    function stop() {
        if (state == :armed) {
            Sensor.unregisterSensorDataListener();
        }
        if (timer != null) {
            timer.stop();
            timer = null;
        }
    }

    function onData(data as Sensor.SensorData) as Void {
        if (state != :armed || data.gyroscopeData == null) { return; }
        var g = data.gyroscopeData;
        for (var i = 0; i < g.x.size(); i++) {
            samples.add(Math.sqrt(g.x[i] * g.x[i] + g.y[i] * g.y[i] + g.z[i] * g.z[i]));
        }
        // keep the last 4 seconds
        if (samples.size() > rate * 4) {
            samples = samples.slice(samples.size() - rate * 4, null);
        }

        var best = 0;
        for (var i = 1; i < samples.size(); i++) {
            if (samples[i] > samples[best]) { best = i; }
        }
        var needed = club == 2 ? SOFT : TRIGGER;
        // wait half a second past the peak so a rising swing is not cut off
        if (samples.size() > 0 && samples[best] >= needed && samples.size() - best > rate / 2) {
            stop();
            peak = samples[best];
            tempo = findTempo(best);
            compute();
            buzz(500);
            fly();
            WatchUi.requestUpdate();
        }
    }

    private function fly() {
        if (onCourse) { course.hit(); }
        frame = 0;
        state = :flying;
        timer = new Timer.Timer();
        timer.start(method(:onFrame), 50, true);
    }

    function onFrame() as Void {
        frame++;
        // hold the landing spot for a second before moving on
        if (frame >= (shot[:path].size() - 1) * 4 + 20) {
            land();
        } else {
            WatchUi.requestUpdate();
        }
    }

    private function land() {
        stop();
        if (onCourse) {
            course.finish(course.reach(shot[:carry]));
            state = course.holed() ? :holed : :course;
        } else {
            state = :result;
        }
        buzz(200);
        WatchUi.requestUpdate();
    }

    // Backswing time divided by downswing time, or null if unclear.
    private function findTempo(impact) {
        // top of backswing: slowest point 0.1 to 0.6 s before the peak
        var from = impact - rate * 6 / 10;
        var to = impact - rate / 10;
        if (from < 0 || to <= from) { return null; }
        var top = from;
        for (var i = from; i <= to; i++) {
            if (samples[i] < samples[top]) { top = i; }
        }
        // takeaway: going back from the top, the first still moment after real movement
        var moved = false;
        for (var i = top; i >= 0; i--) {
            if (samples[i] > 120) { moved = true; }
            if (moved && samples[i] < 40) {
                return (top - i).toFloat() / (impact - top);
            }
        }
        return null;
    }

    private function compute() {
        headSpeed = peak * Math.PI / 180.0 * RADIUS[club] * factor();
        shot = Flight.simulate(headSpeed * SMASH[club], LAUNCH[club], SPIN[club]);
    }

    // Nudge the estimate towards the distance you really hit. Saved per club.
    function calibrate(step) {
        Storage.setValue("factor" + club, factor() * (1.0 + 0.02 * step));
        compute();
        WatchUi.requestUpdate();
    }

    private function buzz(ms) {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(75, ms)]);
        }
    }
}
