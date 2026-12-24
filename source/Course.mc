// One straight par 4. All positions are metres from the tee.
class Course {
    const PIN = 340.0;
    const GREEN = 15.0;              // green radius
    const BUNKER = [195.0, 215.0];
    const WATER = [265.0, 290.0];

    var ball = 0.0;
    var from = 0.0;    // where the last shot started
    var dir = 1.0;     // -1 when hitting back after overshooting
    var strokes = 0;
    var message = "";

    function initialize() {
    }

    function inBunker() {
        return ball >= BUNKER[0] && ball <= BUNKER[1];
    }

    function toPin() {
        return (PIN - ball).abs();
    }

    function holed() {
        return toPin() <= GREEN;
    }

    // How far this swing goes from the current lie.
    function reach(carry) {
        return inBunker() ? carry * 0.7 : carry;
    }

    // Call when a swing is made; finish() applies the result after the flight.
    function hit() {
        from = ball;
        dir = PIN >= ball ? 1.0 : -1.0;
        strokes++;
    }

    function finish(distance) {
        ball = from + dir * distance;
        message = "";
        if (ball >= WATER[0] && ball <= WATER[1]) {
            ball = from;
            strokes++;
            message = "Water! +1";
        } else if (ball > PIN + 40 || ball < 0) {
            ball = from;
            strokes++;
            message = "Out! +1";
        } else if (holed()) {
            strokes += 2; // on the green: two putts
        } else if (inBunker()) {
            message = "In the bunker";
        }
    }
}
