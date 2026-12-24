using Toybox.Math;

// Ball flight with drag and lift. Coefficients come from tools/flight_check.py.
module Flight {
    const DT = 0.1;
    const K = 0.0191;       // 0.5 * air density * ball area / ball mass
    const RADIUS = 0.02135; // m

    // Returns [vertical, horizontal] as [ax, ay].
    function accel(vx, vy, spin) {
        var s = Math.sqrt(vx * vx + vy * vy);
        var ratio = spin * RADIUS / s;
        var cd = 0.22 + 0.2 * ratio;
        var cl = 1.8 * ratio;
        if (cl > 0.24) { cl = 0.24; }
        return [-K * s * (cd * vx + cl * vy), K * s * (cl * vx - cd * vy) - 9.81];
    }

    // speed in m/s, launch in degrees. Returns { :carry, :height, :path }.
    function simulate(speed, launch, rpm) {
        var a = launch * Math.PI / 180.0;
        var x = 0.0;
        var y = 0.0;
        var vx = speed * Math.cos(a);
        var vy = speed * Math.sin(a);
        var spin = rpm * Math.PI / 30.0;
        var height = 0.0;
        var path = [[0.0, 0.0]];

        for (var i = 1; i <= 120 && speed > 1.0; i++) {
            var a1 = accel(vx, vy, spin);
            var mx = vx + a1[0] * DT / 2;
            var my = vy + a1[1] * DT / 2;
            var a2 = accel(mx, my, spin);
            var px = x;
            var py = y;
            x += mx * DT;
            y += my * DT;
            vx += a2[0] * DT;
            vy += a2[1] * DT;
            spin *= 0.996; // spin decay
            if (y > height) { height = y; }
            if (y < 0 && vy < 0) {
                x = px + (x - px) * py / (py - y);
                path.add([x, 0.0]);
                break;
            }
            if (i % 3 == 0) { path.add([x, y]); }
        }
        return { :carry => x, :height => height, :path => path };
    }
}
