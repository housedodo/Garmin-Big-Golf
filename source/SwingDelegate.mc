using Toybox.WatchUi;

class SwingDelegate extends WatchUi.BehaviorDelegate {
    private var model;

    function initialize(m) {
        BehaviorDelegate.initialize();
        model = m;
    }

    // START
    function onSelect() {
        if (model.state == :menu || model.state == :holed) { model.start(); }
        else if (model.state == :select || model.state == :course || model.state == :result) { model.arm(); }
        return true;
    }

    // UP
    function onPreviousPage() {
        move(-1, 1);
        return true;
    }

    // DOWN
    function onNextPage() {
        move(1, -1);
        return true;
    }

    private function move(clubStep, calibrationStep) {
        if (model.state == :menu) { model.toggleMode(); }
        else if (model.state == :select || model.state == :course) { model.changeClub(clubStep); }
        else if (model.state == :result) { model.calibrate(calibrationStep); }
    }

    function onBack() {
        if (model.state == :menu) { return false; } // leave the app
        model.back();
        return true;
    }
}
