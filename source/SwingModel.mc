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
    const ROLL   = [0.08, 0.04, 0.015]; // roll after landing, as a share of carry

    // animation lengths in frames of 50 ms
    const FREEZE = 4;      // pause at impact
    const BOUNCE = 24;
    const HOLD   = 24;

    const TRIGGER = 600.0; // deg/s needed for a full swing
    const SOFT    = 350.0; // lower for the wedge, so short shots count

    // :menu, :select, :course, :armed, :flying, :holed, :result, :error
    var state = :menu;
    var onCourse = false;
    var course = null;
    var tick = 0;          // frames since impact
    var flown = 0.0;       // progress along the path, 4 per point
    var bounce = 0;        // frames since landing
    var hold = 0;
    var roll = 0.0;        // metres
    var surface = :grass;  // where the ball lands: :grass, :sand or :water
    var club = 0;
    var rate = 25;
    var peak = 0.0;        // deg/s
    var tempo = null;
    var headSpeed = 0.0;   // m/s
    var shot = null;

    var hint = "";         // why the last movement was not counted

    private var samples = []; // rotation speed, deg/s
    private var xs = [];
    private var ys = [];
    private var zs = [];
    private var acc = [[], [], []]; // accelerometer, milli-g
    var armOff = 0.0;         // degrees off the starting direction at impact
    private var judged = -1;  // peaks up to this sample have been rejected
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
        xs = [];
        ys = [];
        zs = [];
        acc = [[], [], []];
        judged = -1;
        hint = "";
        var max = 25;
        if (Sensor has :getMaxSampleRateForSensorType) {
            max = Sensor.getMaxSampleRateForSensorType(:gyroscope);
        } else if (Sensor has :getMaxSampleRate) {
            max = Sensor.getMaxSampleRate();
        }
        if (Sensor has :getMaxSampleRateForSensorType) {
            var other = Sensor.getMaxSampleRateForSensorType(:accelerometer);
            if (other < max) { max = other; }
        }
        rate = max > 100 ? 100 : max;
        try {
            Sensor.registerSensorDataListener(method(:onData), {
                :period => 1,
                :gyroscope => { :enabled => true, :sampleRate => rate },
                :accelerometer => { :enabled => true, :sampleRate => rate }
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
        if (state != :armed || data.gyroscopeData == null || data.accelerometerData == null) { return; }
        var g = data.gyroscopeData;
        var a = data.accelerometerData;
        var count = g.x.size() < a.x.size() ? g.x.size() : a.x.size();
        for (var i = 0; i < count; i++) {
            acc[0].add(a.x[i]);
            acc[1].add(a.y[i]);
            acc[2].add(a.z[i]);
            xs.add(g.x[i]);
            ys.add(g.y[i]);
            zs.add(g.z[i]);
            samples.add(Math.sqrt(g.x[i] * g.x[i] + g.y[i] * g.y[i] + g.z[i] * g.z[i]));
        }
        // keep the last 5 seconds
        var extra = samples.size() - rate * 5;
        if (extra > 0) {
            samples = samples.slice(extra, null);
            xs = xs.slice(extra, null);
            ys = ys.slice(extra, null);
            zs = zs.slice(extra, null);
            acc = [acc[0].slice(extra, null), acc[1].slice(extra, null), acc[2].slice(extra, null)];
            judged -= extra;
        }

        var best = -1;
        for (var i = judged < 0 ? 0 : judged + 1; i < samples.size(); i++) {
            if (best < 0 || samples[i] > samples[best]) { best = i; }
        }
        var needed = club == 2 ? SOFT : TRIGGER;
        if (best < 0 || samples[best] < needed) { return; }
        // decide once the movement is clearly slowing, or half a second has passed
        var after = samples.size() - 1 - best;
        var slowing = after >= rate * 15 / 100 && samples[samples.size() - 1] < 0.7 * samples[best];
        if (!slowing && after < rate / 2) { return; }

        var verdict = Swing.judge(samples, xs, ys, zs, acc, best, rate, club == 2);
        if (!verdict[:ok]) {
            judged = best;
            hint = verdict[:hint];
            WatchUi.requestUpdate();
            return;
        }
        stop();
        peak = samples[best];
        tempo = verdict[:tempo];
        armOff = verdict[:arm];
        compute();
        buzz(350);
        fly();
        WatchUi.requestUpdate();
    }

    // How much the lie shortens this shot.
    function scale() {
        if (!onCourse || shot[:carry] <= 1) { return 1.0; }
        return course.reach(shot[:carry]) / shot[:carry];
    }

    private function end() {
        return (shot[:path].size() - 1) * 4.0;
    }

    function pathIndex() {
        return flown.toNumber() / 4;
    }

    // Where the ball is now, as [distance, height].
    function ball() {
        var path = shot[:path];
        var k = scale();
        if (flown < end()) {
            var i = pathIndex();
            var t = (flown - i * 4) / 4.0;
            return [(path[i][0] + (path[i+1][0] - path[i][0]) * t) * k,
                    (path[i][1] + (path[i+1][1] - path[i][1]) * t) * k];
        }
        // two hops, each smaller, while the ball slows down
        var u = bounce.toFloat() / BOUNCE;
        var hop = shot[:height] * k * 0.1;
        if (hop > 2.5) { hop = 2.5; }
        var y = 0.0;
        if (surface == :grass) {
            if (u < 0.5) {
                y = hop * Math.sin(Math.PI * u / 0.5);
            } else if (u < 0.8) {
                y = hop * 0.35 * Math.sin(Math.PI * (u - 0.5) / 0.3);
            }
        }
        return [shot[:carry] * k + roll * (1 - (1 - u) * (1 - u)), y];
    }

    private function fly() {
        var landing = shot[:carry] * scale();
        surface = :grass;
        if (onCourse) {
            var spot = course.ball + (course.PIN >= course.ball ? landing : -landing);
            if (spot >= course.WATER[0] && spot <= course.WATER[1]) {
                surface = :water;
            } else if (spot >= course.BUNKER[0] && spot <= course.BUNKER[1]) {
                surface = :sand;
            }
        }
        // the ball stops dead in sand and water
        roll = surface == :grass ? landing * ROLL[club] : 0.0;
        if (onCourse) { course.hit(); }
        tick = 0;
        flown = 0.0;
        bounce = 0;
        hold = 0;
        state = :flying;
        timer = new Timer.Timer();
        timer.start(method(:onFrame), 50, true);
    }

    function onFrame() as Void {
        tick++;
        if (tick > FREEZE) {
            if (flown < end()) {
                flown += 1.0;
                if (flown >= end()) {
                    flown = end();
                    buzz(80); // landing
                }
            } else if (bounce < BOUNCE) {
                bounce++;
            } else if (hold < HOLD) {
                hold++;
            } else {
                land();
                return;
            }
        }
        WatchUi.requestUpdate();
    }

    private function land() {
        stop();
        if (onCourse) {
            course.finish(course.reach(shot[:carry]) + roll);
            state = course.holed() ? :holed : :course;
        } else {
            state = :result;
        }
        buzz(200);
        WatchUi.requestUpdate();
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
            Attention.vibrate([new Attention.VibeProfile(100, ms)]);
        }
    }
}
