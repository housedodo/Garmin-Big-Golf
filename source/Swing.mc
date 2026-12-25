using Toybox.Math;

// Decides whether a rotation peak is a golf swing or just a wave of the hand.
// A swing is: standing still, a large turn back, then a large fast turn through.
module Swing {
    const STILL = 60.0;    // deg/s, the most movement that counts as standing still
    const MOVED = 120.0;   // deg/s, clearly moving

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

    // Returns { :ok => true, :tempo } or { :ok => false, :hint }.
    // soft is true for the wedge, which needs much smaller turns.
    function judge(size, x, y, z, impact, rate, soft) {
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
        return { :ok => true, :tempo => (top - start).toFloat() / (impact - top) };
    }
}
