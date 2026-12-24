using Toybox.Graphics;
using Toybox.WatchUi;

class SwingView extends WatchUi.View {
    private var model;

    function initialize(m) {
        View.initialize();
        model = m;
    }

    private function text(dc, yPercent, font, str) {
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * yPercent / 100, font, str,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        if (model.state == :menu) {
            text(dc, 25, Graphics.FONT_SMALL, "Swing Sim");
            text(dc, 48, Graphics.FONT_LARGE, model.onCourse ? "Course" : "Range");
            text(dc, 68, Graphics.FONT_TINY, "UP/DOWN change");
            text(dc, 80, Graphics.FONT_TINY, "START to play");
        } else if (model.state == :select) {
            text(dc, 25, Graphics.FONT_SMALL, "Club");
            text(dc, 45, Graphics.FONT_LARGE, model.NAMES[model.club]);
            text(dc, 65, Graphics.FONT_TINY, "UP/DOWN change");
            text(dc, 77, Graphics.FONT_TINY, "START to swing");
        } else if (model.state == :armed) {
            text(dc, 40, Graphics.FONT_LARGE, "Swing!");
            text(dc, 60, Graphics.FONT_TINY, model.NAMES[model.club]);
            text(dc, 72, Graphics.FONT_TINY, model.rate + " Hz");
        } else if (model.state == :error) {
            text(dc, 45, Graphics.FONT_SMALL, "Sensor failed");
            text(dc, 60, Graphics.FONT_TINY, "BACK to return");
        } else if (model.state == :result) {
            drawResult(dc);
        } else {
            drawCourse(dc);
        }
    }

    // Screen height of a point so many metres from the tee.
    private function row(dc, metres) {
        return dc.getHeight() * (0.80 - 0.62 * metres / 380.0);
    }

    private function band(dc, color, from, to, halfWidth) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        var top = row(dc, to);
        dc.fillRectangle(dc.getWidth() / 2 - halfWidth, top, halfWidth * 2, row(dc, from) - top);
    }

    private function drawCourse(dc) {
        var c = model.course;
        var w = dc.getWidth();
        var mid = w / 2;

        band(dc, Graphics.COLOR_DK_GREEN, -10, 380, w * 0.16); // rough
        band(dc, Graphics.COLOR_GREEN, 30, 320, w * 0.09);     // fairway
        band(dc, Graphics.COLOR_BLUE, c.WATER[0], c.WATER[1], w * 0.16);
        band(dc, Graphics.COLOR_YELLOW, c.BUNKER[0], c.BUNKER[1], w * 0.06);
        band(dc, Graphics.COLOR_WHITE, -4, 4, w * 0.04);       // tee
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mid, row(dc, c.PIN), w * 0.055);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(mid, row(dc, c.PIN), mid, row(dc, c.PIN) - w * 0.05);
        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(mid, row(dc, c.PIN) - w * 0.05, w * 0.03, w * 0.02);

        // ball: moves along the hole, drawn bigger and higher above its shadow as it climbs
        var at = c.ball;
        var height = 0.0;
        if (model.state == :flying) {
            var point = model.shot[:path][model.frame];
            var scale = c.reach(model.shot[:carry]) / (model.shot[:carry] > 1 ? model.shot[:carry] : 1);
            at = c.from + c.dir * point[0] * scale;
            height = point[1] * scale;
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(mid, row(dc, at), 6);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mid + height * 1.5, row(dc, at), 7 + height / 4);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (model.state == :holed) {
            text(dc, 9, Graphics.FONT_TINY, "Holed in " + c.strokes);
            text(dc, 90, Graphics.FONT_XTINY, "START: again");
        } else {
            text(dc, 9, Graphics.FONT_TINY, c.toPin().format("%d") + " m to pin");
            if (model.state == :course) {
                text(dc, 85, Graphics.FONT_XTINY, c.message.length() > 0 ? c.message : "shot " + (c.strokes + 1));
                text(dc, 93, Graphics.FONT_TINY, model.NAMES[model.club]);
            }
        }
    }

    private function drawResult(dc) {
        var shot = model.shot;
        text(dc, 14, Graphics.FONT_TINY, model.NAMES[model.club] + " carry");
        text(dc, 28, Graphics.FONT_NUMBER_MEDIUM, shot[:carry].format("%d"));
        text(dc, 39, Graphics.FONT_XTINY, "metres");

        // flight arc, scaled to fit
        var path = shot[:path];
        var left = dc.getWidth() * 0.18;
        var width = dc.getWidth() * 0.64;
        var ground = dc.getHeight() * 0.62;
        var xScale = width / (shot[:carry] > 1 ? shot[:carry] : 1);
        var yScale = dc.getHeight() * 0.16 / (shot[:height] > 10 ? shot[:height] : 10);
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(left, ground, left + width, ground);
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        for (var i = 1; i < path.size(); i++) {
            dc.drawLine(left + path[i-1][0] * xScale, ground - path[i-1][1] * yScale,
                        left + path[i][0] * xScale, ground - path[i][1] * yScale);
        }
        dc.setPenWidth(1);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        text(dc, 69, Graphics.FONT_XTINY, "club " + (model.headSpeed * 3.6).format("%d") + " km/h");
        var tempo = model.tempo == null ? "-" : model.tempo.format("%.1f") + ":1";
        text(dc, 77, Graphics.FONT_XTINY, "tempo " + tempo);
        text(dc, 85, Graphics.FONT_XTINY, model.peak.format("%d") + " deg/s @ " + model.rate + " Hz");
    }
}
