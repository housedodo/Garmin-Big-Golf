using Toybox.Graphics;
using Toybox.Math;

// 3D view of a shot from a camera that follows the ball.
// World: x to the side, y up, z metres ahead of where the shot started.
class Scene {
    const BACK = 18.0;     // camera distance behind the ball
    const NEAR = 4.0;      // nothing closer to the camera than this is drawn
    const HORIZON = 0.45;
    const SIDE = 6.0;      // camera offset to the left, so the arc can be seen
    const HAZE = 0xB7D3E8; // distant things fade towards this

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

    // Mix two colours; t = 0 gives a, t = 1 gives b.
    private function mix(a, b, t) {
        var r = (((a >> 16) & 255) * (1 - t) + ((b >> 16) & 255) * t).toNumber();
        var g = (((a >> 8) & 255) * (1 - t) + ((b >> 8) & 255) * t).toNumber();
        var u = ((a & 255) * (1 - t) + (b & 255) * t).toNumber();
        return (r << 16) | (g << 8) | u;
    }

    private function hazed(color, z) {
        var t = (z - camZ) / 600.0;
        if (t > 0.6) { t = 0.6; }
        if (t < 0.0) { t = 0.0; }
        return mix(color, HAZE, t);
    }

    private function paint(dc, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    }

    // A flat piece of ground between two distances, with its own half width at each end.
    private function ground(dc, color, z1, half1, z2, half2) {
        var a = z1;
        var b = z2;
        var ha = half1;
        var hb = half2;
        if (z2 < z1) {
            a = z2;
            b = z1;
            ha = half2;
            hb = half1;
        }
        if (a < camZ + NEAR) { a = camZ + NEAR; }
        if (b <= a) { return; }
        paint(dc, hazed(color, a));
        dc.fillPolygon([[sx(-ha, a), sy(0, a)], [sx(ha, a), sy(0, a)],
                        [sx(hb, b), sy(0, b)], [sx(-hb, b), sy(0, b)]]);
    }

    private function sky(dc) {
        var horizon = (h * HORIZON).toNumber();
        for (var i = 0; i < 14; i++) {
            paint(dc, mix(0x0B2A6B, 0xCFE4F2, i / 13.0));
            dc.fillRectangle(0, horizon * i / 14, w, horizon / 14 + 1);
        }
        // sun
        paint(dc, 0xF8E7B0);
        dc.fillCircle(w * 0.76, h * 0.20, w * 0.055);
        paint(dc, 0xFFF8DC);
        dc.fillCircle(w * 0.76, h * 0.20, w * 0.04);
        // clouds
        paint(dc, 0xE8F1F8);
        dc.fillEllipse(w * 0.26, h * 0.23, w * 0.10, h * 0.022);
        dc.fillEllipse(w * 0.31, h * 0.21, w * 0.06, h * 0.028);
        dc.fillEllipse(w * 0.62, h * 0.31, w * 0.08, h * 0.014);
        // two ranges of hills on the horizon
        paint(dc, 0x7D9CC0);
        dc.fillPolygon([[0, horizon], [0, h * 0.38], [w * 0.16, h * 0.35], [w * 0.34, h * 0.42],
                        [w * 0.55, h * 0.37], [w * 0.72, h * 0.41], [w * 0.88, h * 0.36], [w, h * 0.40], [w, horizon]]);
        paint(dc, 0x4F7A6B);
        dc.fillPolygon([[0, horizon], [0, h * 0.43], [w * 0.22, h * 0.41], [w * 0.45, h * 0.445],
                        [w * 0.66, h * 0.42], [w, h * 0.44], [w, horizon]]);
        paint(dc, 0x1F5C33);
        dc.fillRectangle(0, horizon, w, h - horizon);
    }

    private function tree(dc, x, z, n) {
        if (z < camZ + NEAR) { return; }
        var unit = 0.9 * w / (z - camZ);   // pixels per metre
        var tall = 8 + (n * 5) % 7;
        if (unit * tall < 4) { return; }
        var px = sx(x, z);
        var base = sy(0, z);
        var dark = hazed(n % 3 == 0 ? 0x123F1E : 0x17502A, z);
        var light = hazed(n % 3 == 0 ? 0x1D5C2C : 0x277A3E, z);
        paint(dc, hazed(0x4A3421, z));
        dc.fillRectangle(px - unit * 0.4, base - unit * 3, unit * 0.8 + 1, unit * 3);
        if (n % 2 == 0) { // pine
            paint(dc, dark);
            dc.fillPolygon([[px - 3 * unit, sy(2, z)], [px, sy(tall, z)], [px + 3 * unit, sy(2, z)]]);
            paint(dc, light);
            dc.fillPolygon([[px - 2 * unit, sy(tall * 0.5, z)], [px, sy(tall + 1, z)], [px, sy(tall * 0.5, z)]]);
        } else {          // broad-leaved
            paint(dc, dark);
            dc.fillCircle(px, sy(tall * 0.6, z), unit * 3.2);
            paint(dc, light);
            dc.fillCircle(px - unit, sy(tall * 0.6, z) - unit, unit * 2.1);
        }
    }

    // Spray thrown up where the ball comes down in sand or water.
    private function spray(dc, color, z, age) {
        var unit = 0.9 * w / BACK;
        var px = sx(0, z);
        var base = sy(0, z);
        paint(dc, color);
        for (var i = 0; i < 14; i++) {
            var side = ((i * 37) % 21 - 10) / 10.0;
            var up = 1.0 + ((i * 53) % 10) / 6.0;
            var s = age / 14.0;
            dc.fillCircle(px + side * unit * 2.5 * s, base - unit * up * 4 * s * (1 - s), 2 + i % 3);
        }
    }

    function draw(dc, model) {
        w = dc.getWidth();
        h = dc.getHeight();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        var course = model.onCourse ? model.course : null;
        var path = model.shot[:path];
        var scale = model.scale();
        var ball = model.ball();
        var z = ball[0];
        var y = ball[1];
        camZ = z - BACK;
        camY = 4.0 + 0.85 * y;

        sky(dc);

        var from = course == null ? 0.0 : course.from;
        var dir = course == null ? 1.0 : course.dir;

        // fairway in mown stripes, with gently winding edges
        for (var s = -10; s < 320; s += 20) {
            var color = ((s + 10) / 20) % 2 == 0 ? 0x3A9B45 : 0x47AE52;
            var end = s + 20 > 320 ? 320 : s + 20;
            var a = 18 + 3 * Math.sin(s / 37.0);
            var b = 18 + 3 * Math.sin(end / 37.0);
            ground(dc, color, (s - from) * dir, a, (end - from) * dir, b);
        }
        // tee
        ground(dc, 0x72C96B, (-4 - from) * dir, 5, (4 - from) * dir, 5);

        if (course == null) {
            for (var m = 50; m <= 300; m += 50) {
                ground(dc, 0xFFFFFF, m - 0.6, 18, m + 0.6, 18);
            }
        } else {
            var w1 = (course.WATER[0] - from) * dir;
            var w2 = (course.WATER[1] - from) * dir;
            ground(dc, 0x7A6A45, w1 - 2, 36, w2 + 2, 36);  // bank
            ground(dc, 0x1C69B8, w1, 34, w2, 34);
            var mid = (w1 + w2) / 2;
            ground(dc, 0x5EA6E0, mid - 5, 20, mid - 4, 20);
            ground(dc, 0x5EA6E0, mid + 4, 12, mid + 5, 12);

            var b1 = (course.BUNKER[0] - from) * dir;
            var b2 = (course.BUNKER[1] - from) * dir;
            var bm = (b1 + b2) / 2;
            ground(dc, 0xB4924F, b1, 9, bm, 14);
            ground(dc, 0xB4924F, bm, 14, b2, 9);
            var lip = (b2 - b1) / 10;
            ground(dc, 0xEAD08C, b1 + lip, 8, bm, 12);
            ground(dc, 0xEAD08C, bm, 12, b2 - lip, 8);

            var pin = (course.PIN - from) * dir;
            var widths = [7, 13, 16, 13, 7];
            for (var i = 0; i < 4; i++) {
                ground(dc, 0x7BDB72, pin - 14 + i * 7, widths[i], pin - 7 + i * 7, widths[i + 1]);
            }
        }

        // trees from far to near
        for (var i = 0; i < 22; i++) {
            var n = dir > 0 ? 21 - i : i;
            var d = (n * 20 - 20 - from) * dir;
            tree(dc, -29 - (n * 7) % 9, d, n);
            tree(dc, 29 + (n * 11) % 9, d + 7 * dir, n + 1);
        }

        if (course != null) {
            var pin = (course.PIN - from) * dir;
            if (pin > camZ + NEAR) {
                paint(dc, Graphics.COLOR_WHITE);
                dc.setPenWidth(2);
                dc.drawLine(sx(0, pin), sy(0, pin), sx(0, pin), sy(5, pin));
                paint(dc, Graphics.COLOR_RED);
                dc.fillPolygon([[sx(0, pin), sy(5, pin)], [sx(2, pin), sy(4.4, pin)], [sx(0, pin), sy(3.8, pin)]]);
            }
        }

        // tracer: the path flown so far, cut where it passes too close to the camera
        paint(dc, 0xFFD23F);
        dc.setPenWidth(4);
        var cut = camZ + 2 * NEAR;
        var lastZ = 0.0;
        var lastH = 0.0;
        var done = model.pathIndex();
        for (var i = 1; i <= done + 1; i++) {
            var nextZ = z;
            var nextH = y;
            if (i <= done && i < path.size()) {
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

        var age = model.bounce;
        var splash = model.surface == :water && age > 0;
        if (!splash) {
            var shrink = 1.0 - y / 60.0;
            if (shrink < 0.4) { shrink = 0.4; }
            paint(dc, 0x123D1C);
            dc.fillEllipse(sx(0, z), sy(0, z), 13 * shrink, 4 * shrink);
            paint(dc, 0xAAB7C2);
            dc.fillCircle(sx(0, z), sy(y, z), 11);
            paint(dc, Graphics.COLOR_WHITE);
            dc.fillCircle(sx(0, z) - 2, sy(y, z) - 2, 8);
        }
        if (model.surface != :grass && age > 0 && age < 14) {
            spray(dc, model.surface == :water ? 0xD6ECFF : 0xEAD08C, z, age);
        }

        // impact flash
        if (model.tick <= 4) {
            var px = sx(0, z);
            var py = sy(y, z);
            paint(dc, 0xFFF3B0);
            dc.setPenWidth(4);
            var r = 18 + model.tick * 12;
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4;
                dc.drawLine(px + Math.cos(a) * r, py + Math.sin(a) * r,
                            px + Math.cos(a) * (r + 24), py + Math.sin(a) * (r + 24));
            }
            dc.setPenWidth(1);
            if (model.tick <= 1) {
                paint(dc, Graphics.COLOR_WHITE);
                dc.fillCircle(px, py, 34);
            }
        }

        // cinema bars during slow motion
        var label = z.format("%d") + " m";
        if (model.slow()) {
            paint(dc, Graphics.COLOR_BLACK);
            dc.fillRectangle(0, 0, w, h * 0.16);
            dc.fillRectangle(0, h * 0.84, w, h * 0.16);
            paint(dc, Graphics.COLOR_WHITE);
            dc.drawText(w / 2, h * 0.90, Graphics.FONT_XTINY, "height " + y.format("%d") + " m",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        paint(dc, Graphics.COLOR_BLACK);
        dc.drawText(w / 2 + 2, h * 0.11 + 2, Graphics.FONT_TINY, label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        paint(dc, Graphics.COLOR_WHITE);
        dc.drawText(w / 2, h * 0.11, Graphics.FONT_TINY, label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
