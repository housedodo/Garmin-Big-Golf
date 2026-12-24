using Toybox.Graphics;

// 3D view of a shot from a camera that follows the ball.
// World: x to the side, y up, z metres ahead of where the shot started.
class Scene {
    const STEPS = 4;       // animation frames between two path points
    const BACK = 18.0;     // camera distance behind the ball
    const NEAR = 4.0;      // nothing closer to the camera than this is drawn
    const HORIZON = 0.45;
    const SIDE = 6.0;      // camera offset to the left, so the arc can be seen

    private var camY = 4.0;
    private var camZ = -18.0;
    private var w = 454;
    private var h = 454;

    function initialize() {
    }

    private function sx(x, z) {
        // shifted so that the ball stays in the middle of the screen
        return w / 2 + 0.9 * w * ((x + SIDE) / (z - camZ) - SIDE / BACK);
    }

    private function sy(y, z) {
        return h * HORIZON + 0.9 * w * (camY - y) / (z - camZ);
    }

    // A flat rectangle on the ground, centred on the line of play.
    private function ground(dc, color, z1, z2, half) {
        var a = z1 < z2 ? z1 : z2;
        var b = z1 < z2 ? z2 : z1;
        if (a < camZ + NEAR) { a = camZ + NEAR; }
        if (b <= a) { return; }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[sx(-half, a), sy(0, a)], [sx(half, a), sy(0, a)],
                        [sx(half, b), sy(0, b)], [sx(-half, b), sy(0, b)]]);
    }

    private function tree(dc, x, z) {
        if (z < camZ + NEAR) { return; }
        var size = 0.9 * w / (z - camZ);
        var px = sx(x, z);
        dc.setColor(0x0B3D1A, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[px - 3 * size, sy(1, z)], [px, sy(11, z)], [px + 3 * size, sy(1, z)]]);
    }

    // Where the ball is at a given frame, as [distance, height] before lie scaling.
    private function point(path, frame) {
        var i = frame / STEPS;
        if (i >= path.size() - 1) { return path[path.size() - 1]; }
        var t = (frame % STEPS).toFloat() / STEPS;
        return [path[i][0] + (path[i+1][0] - path[i][0]) * t,
                path[i][1] + (path[i+1][1] - path[i][1]) * t];
    }

    // course is null on the range.
    function draw(dc, shot, frame, course) {
        w = dc.getWidth();
        h = dc.getHeight();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        var path = shot[:path];
        var carry = shot[:carry] > 1 ? shot[:carry] : 1.0;
        var scale = course == null ? 1.0 : course.reach(shot[:carry]) / carry;
        var ball = point(path, frame);
        var z = ball[0] * scale;
        var y = ball[1] * scale;
        camZ = z - BACK;
        camY = 4.0 + 0.85 * y;

        // sky, darker at the top, then the ground
        var horizon = (h * HORIZON).toNumber();
        var sky = [0x0A1E4D, 0x1F4A8A, 0x4C86C6, 0x9CC8EA];
        for (var i = 0; i < 4; i++) {
            dc.setColor(sky[i], sky[i]);
            dc.fillRectangle(0, horizon * i / 4, w, horizon / 4 + 1);
        }
        dc.setColor(0x14532D, 0x14532D);
        dc.fillRectangle(0, horizon, w, h - horizon);

        var from = course == null ? 0.0 : course.from;
        var dir = course == null ? 1.0 : course.dir;

        // fairway in mown stripes
        for (var s = -10; s < 320; s += 20) {
            var color = ((s + 10) / 20) % 2 == 0 ? 0x2E9E44 : 0x37B04F;
            var end = s + 20 > 320 ? 320 : s + 20;
            ground(dc, color, (s - from) * dir, (end - from) * dir, 18);
        }

        if (course == null) {
            for (var m = 50; m <= 300; m += 50) {
                ground(dc, 0xFFFFFF, m - 0.6, m + 0.6, 18);
            }
        } else {
            ground(dc, 0x1E78D2, (course.WATER[0] - from) * dir, (course.WATER[1] - from) * dir, 34);
            ground(dc, 0xE3C16F, (course.BUNKER[0] - from) * dir, (course.BUNKER[1] - from) * dir, 12);
            var pin = (course.PIN - from) * dir;
            // round green, built from strips
            var widths = [8, 13, 15, 13, 8];
            for (var i = 0; i < 5; i++) {
                ground(dc, 0x6BD66B, pin - 15 + i * 6, pin - 9 + i * 6, widths[i]);
            }
        }

        // trees from far to near
        for (var s = 400; s >= -20; s -= 25) {
            var d = (s - from) * dir;
            if (dir < 0) { d = (400 - s - 20 - from) * dir; }
            tree(dc, -30, d);
            tree(dc, 30, d);
        }

        if (course != null) {
            var pin = (course.PIN - from) * dir;
            if (pin > camZ + NEAR) {
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawLine(sx(0, pin), sy(0, pin), sx(0, pin), sy(5, pin));
                dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[sx(0, pin), sy(5, pin)], [sx(2, pin), sy(4.4, pin)], [sx(0, pin), sy(3.8, pin)]]);
            }
        }

        // tracer: the path flown so far
        dc.setColor(0xFFD23F, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        // cut each piece where it passes too close to the camera
        var cut = camZ + 2 * NEAR;
        var lastZ = 0.0;
        var lastH = 0.0;
        for (var i = 1; i <= frame / STEPS + 1; i++) {
            var nextZ = z;
            var nextH = y;
            if (i <= frame / STEPS && i < path.size()) {
                nextZ = path[i][0] * scale;
                nextH = path[i][1] * scale;
            }
            if (nextZ > cut) {
                var az = lastZ;
                var ah = lastH;
                if (az < cut) {
                    ah = lastH + (nextH - lastH) * (cut - lastZ) / (nextZ - lastZ);
                    az = cut;
                }
                dc.drawLine(sx(0, az), sy(ah, az), sx(0, nextZ), sy(nextH, nextZ));
            }
            lastZ = nextZ;
            lastH = nextH;
        }
        dc.setPenWidth(1);

        dc.setColor(0x0A2E16, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(sx(0, z), sy(0, z), 12, 4);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(sx(0, z), sy(y, z), 11);

        dc.drawText(w / 2, h * 0.11, Graphics.FONT_TINY, z.format("%d") + " m",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
