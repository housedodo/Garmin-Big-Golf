using Toybox.Math;

// Decides whether a rotation peak is a golf swing or just a wave of the hand.
// A swing is: standing still, a large turn back, then a large fast turn through.
module Swing {
    const STILL = 60.0;    // deg/s, the most movement that counts as standing still
    const MOVED = 120.0;   // deg/s, clearly moving
    const HANGING = 0.7;   // share of gravity along the forearm (watch x axis) at address
    const BACK_DOWN = 60.0; // degrees the arm may be off its starting direction at impact

    // Carries a direction that is fixed in the room (gravity) through the watch's
    // own frame, from one sample to another, using the gyroscope.
    // sign allows for either direction convention of the sensor.
    function carry(g, x, y, z, from, to, rate, sign) {
        var v = [g[0], g[1], g[2]];
        for (var i = from; i <= to; i++) {
            var speed = Math.sqrt(x[i] * x[i] + y[i] * y[i] + z[i] * z[i]);
            if (speed > 0.001) {
                var angle = -sign * speed * Math.PI / 180.0 / rate;
                var kx = x[i] / speed;
                var ky = y[i] / speed;
                var kz = z[i] / speed;
                var c = Math.cos(angle);
                var n = Math.sin(angle);
                var along = (kx * v[0] + ky * v[1] + kz * v[2]) * (1 - c);
                v = [v[0] * c + (ky * v[2] - kz * v[1]) * n + kx * along,
                     v[1] * c + (kz * v[0] - kx * v[2]) * n + ky * along,
                     v[2] * c + (kx * v[1] - ky * v[0]) * n + kz * along];
            }
        }
        return v;
    }

    // Angle in degrees between two directions.
    function between(a, b) {
        var size = Math.sqrt((a[0] * a[0] + a[1] * a[1] + a[2] * a[2]) *
                             (b[0] * b[0] + b[1] * b[1] + b[2] * b[2]));
        if (size < 0.001) { return 180.0; }
        var c = (a[0] * b[0] + a[1] * b[1] + a[2] * b[2]) / size;
        if (c > 1.0) { c = 1.0; }
        if (c < -1.0) { c = -1.0; }
        return Math.acos(c) * 180.0 / Math.PI;
    }

    // Angle in degrees turned between two samples. Waving cancels itself out here.
    function turned(x, y, z, from, to, rate) {
        var a = 0.0;
        var b = 0.0;
        var c = 0.0;
        for (var i = from; i <= to; i++) {
            a += x[i];
            b += y[i];
            c += z[i];
        }
        return Math.sqrt(a * a + b * b + c * c) / rate;
    }

    // Returns { :ok => true, :tempo, :arm } or { :ok => false, :hint }.
    // soft is true for the wedge, which needs much smaller turns.
    // acc holds the accelerometer as three lists, [x, y, z].
    function judge(size, x, y, z, acc, impact, rate, soft) {
        // top of the backswing: slowest point 0.1 to 0.6 s before the peak
        var from = impact - rate * 6 / 10;
        var to = impact - rate / 10;
        if (from < 0 || to <= from) { return { :ok => false, :hint => "Hold still first" }; }
        var top = from;
        for (var i = from; i <= to; i++) {
            if (size[i] < size[top]) { top = i; }
        }

        // address: going back from the top, the first 0.3 s of stillness after movement
        var need = rate * 3 / 10;
        var start = -1;
        var quiet = 0;
        var moved = false;
        for (var i = top; i >= 0 && start < 0; i--) {
            if (size[i] > MOVED) { moved = true; }
            quiet = size[i] < STILL ? quiet + 1 : 0;
            if (moved && quiet >= need) { start = i + need - 1; }
        }
        if (start < 0) { return { :ok => false, :hint => "Hold still first" }; }

        // the arm hangs down while standing over the ball
        var address = [0.0, 0.0, 0.0];
        for (var i = start - need + 1; i <= start; i++) {
            address[0] += acc[0][i];
            address[1] += acc[1][i];
            address[2] += acc[2][i];
        }
        if (between(address, [address[0], 0.0, 0.0]) > Math.acos(HANGING) * 180.0 / Math.PI) {
            return { :ok => false, :hint => "Start with arm down" };
        }

        // and is pointing down again at impact. The top of the backswing is slow,
        // so the accelerometer there shows which gyroscope convention fits.
        var measured = [acc[0][top], acc[1][top], acc[2][top]];
        var plus = between(carry(address, x, y, z, start + 1, top, rate, 1), measured);
        var minus = between(carry(address, x, y, z, start + 1, top, rate, -1), measured);
        var sign = plus <= minus ? 1 : -1;
        var arm = between(carry(address, x, y, z, start + 1, impact, rate, sign), address);
        if (arm > BACK_DOWN) {
            return { :ok => false, :hint => "Arm down at impact (" + arm.format("%d") + " off)" };
        }

        // a backswing is much slower than the swing through; waving is not
        for (var i = start; i <= top - rate / 10; i++) {
            if (size[i] > 0.6 * size[impact]) { return { :ok => false, :hint => "Slower backswing" }; }
        }

        var back = (top - start).toFloat() / rate; // seconds
        if (back < 0.35 || back > 2.5) { return { :ok => false, :hint => "Swing back smoothly" }; }
        if (turned(x, y, z, start, top, rate) < (soft ? 60.0 : 120.0)) {
            return { :ok => false, :hint => "Bigger backswing" };
        }
        if (turned(x, y, z, top, impact, rate) < (soft ? 45.0 : 90.0)) {
            return { :ok => false, :hint => "Swing through more" };
        }
        return { :ok => true, :tempo => (top - start).toFloat() / (impact - top), :arm => arm };
    }
}
