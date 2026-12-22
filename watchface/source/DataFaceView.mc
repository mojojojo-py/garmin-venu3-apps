import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// "Atelier" — an executive-sport watch face for Venu 3 (454x454 AMOLED).
//
// The face uses a restrained material palette: ice-to-champagne hours, outlined
// graphite minutes and a single configurable accent. Fine rules, micro icons and the
// precision bezel add detail without competing with the time.
//
//  top:       editorial day + date lock-up
//  left:      stacked time, framed by an accent rail
//  right:     four instrument-style health fields
//  bottom:    step-goal arc, steps and battery
//  bezel:     precision minute scale with a live accent index
//  always-on: outline time only, shifted to reduce AMOLED burn-in
class DataFaceView extends WatchUi.WatchFace {

    private const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    private const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];

    private const H_IDS = [Rez.Drawables.h0, Rez.Drawables.h1, Rez.Drawables.h2, Rez.Drawables.h3, Rez.Drawables.h4,
                           Rez.Drawables.h5, Rez.Drawables.h6, Rez.Drawables.h7, Rez.Drawables.h8, Rez.Drawables.h9];
    private const M_IDS = [Rez.Drawables.m0, Rez.Drawables.m1, Rez.Drawables.m2, Rez.Drawables.m3, Rez.Drawables.m4,
                           Rez.Drawables.m5, Rez.Drawables.m6, Rez.Drawables.m7, Rez.Drawables.m8, Rez.Drawables.m9];
    private const A_IDS = [Rez.Drawables.a0, Rez.Drawables.a1, Rez.Drawables.a2, Rez.Drawables.a3, Rez.Drawables.a4,
                           Rez.Drawables.a5, Rez.Drawables.a6, Rez.Drawables.a7, Rez.Drawables.a8, Rez.Drawables.a9];

    private const C_LABEL = 0x6E6E6E;
    private const C_HAIR = 0x2A2A2A;
    private const C_HAIR_SOFT = 0x171717;
    private const C_TICK = 0x2E2E2E;
    private const C_TICK5 = 0x6A6A6A;
    private const C_AOD = 0x727272;
    private const C_WARN = 0xE5484D;

    // digit cell geometry on a 454 px screen (bitmaps are 101 x 142)
    private const CELL_W = 101;
    private const OVERLAP = 20;

    private var _accent as Number = 0xD9B26F;
    private var _sleeping as Boolean = false;
    private var _s as Float = 1.0;
    private var _fValue = null;
    private var _fLabel = null;
    private var _fDate = null;

    function initialize() {
        WatchFace.initialize();
        loadSettings();
    }

    function loadSettings() as Void {
        var v = Application.Properties.getValue("Accent");
        if (v instanceof Number) {
            _accent = v;
        }
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _s = dc.getWidth() / 454.0;
        _fValue = WatchUi.loadResource(Rez.Fonts.ValueFont);
        _fLabel = WatchUi.loadResource(Rez.Fonts.LabelFont);
        _fDate = WatchUi.loadResource(Rez.Fonts.DateFont);
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var cx = w / 2;
        var cy = dc.getHeight() / 2;
        var s = _s;
        var clock = System.getClockTime();
        var settings = System.getDeviceSettings();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        var hour = clock.hour;
        if (!settings.is24Hour) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }

        if (_sleeping) {
            var shift = (clock.min % 5 - 2) * 4;
            drawPair(dc, (cx - 92 * s + shift).toNumber(), (86 * s + shift).toNumber(), hour, A_IDS);
            drawPair(dc, (cx - 92 * s + shift).toNumber(), (232 * s + shift).toNumber(), clock.min, A_IDS);
            drawAodDetails(dc, cx + shift, cy + shift, s);
            return;
        }

        drawTicks(dc, cx, cy, s, clock.min);
        drawInnerBezel(dc, cx, cy, s);

        // ---------- date ----------
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var day = DAYS[now.day_of_week - 1];
        var date = now.day.format("%d") + " " + MONTHS[now.month - 1];
        var gap = 13 * s;
        var dayW = dc.getTextWidthInPixels(day, _fDate);
        var dateW = dc.getTextWidthInPixels(date, _fDate);
        var dx = cx - (dayW + gap + dateW) / 2;
        var dy = 62 * s;
        dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dx, dy, _fDate, day, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dx + dayW + gap, dy, _fDate, date, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(C_HAIR, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(dx - 13 * s, dy, dx - 4 * s, dy);
        dc.drawLine(dx + dayW + gap + dateW + 4 * s, dy, dx + dayW + gap + dateW + 13 * s, dy);

        // ---------- stacked time ----------
        var tx = (58 * s).toNumber();
        drawTimeRail(dc, 46 * s, 103 * s, 344 * s, s);
        drawPair(dc, tx, (90 * s).toNumber(), hour, H_IDS);
        drawPair(dc, tx, (236 * s).toNumber(), clock.min, M_IDS);

        // ---------- right column ----------
        var colX = 264 * s;
        dc.setColor(C_HAIR, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(colX, 106 * s, colX, 349 * s);
        dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(colX - s, 106 * s, 3 * s, 3 * s);
        dc.fillRectangle(colX - s, 346 * s, 3 * s, 3 * s);

        var am = ActivityMonitor.getInfo();
        var hr = getHeartRate();
        var bb = getSensor(:getBodyBatteryHistory);
        var stress = getSensor(:getStressHistory);
        var temp = getTemperature();

        var lx = colX + 18 * s;
        var y0 = 118 * s;
        var step = 58 * s;
        drawField(dc, lx, y0, :heart, "PULSE", hr == null ? "--" : hr.format("%d"));
        drawField(dc, lx, y0 + step, :energy, "ENERGY", bb == null ? "--" : bb.format("%d"));
        drawField(dc, lx, y0 + step * 2, :stress, "STRESS", stress == null ? "--" : stress.format("%d"));
        drawField(dc, lx, y0 + step * 3, :temp, "TEMP", temp == null ? "--" : temp.format("%d") + "°");

        // ---------- bottom: step arc, steps, battery ----------
        var steps = am.steps != null ? am.steps : 0;
        var goal = (am.stepGoal != null && am.stepGoal > 0) ? am.stepGoal : 10000;
        drawArcGauge(dc, cx, cy, 202 * s, 238, 64, steps.toFloat() / goal);

        var stepsStr = formatThousands(steps);
        var stepsLabel = "STEPS";
        var sw = dc.getTextWidthInPixels(stepsStr, _fDate);
        var lw = dc.getTextWidthInPixels(stepsLabel, _fLabel);
        var sx = cx - (sw + 8 * s + lw) / 2;
        var sy = 383 * s;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(sx, sy, _fDate, stepsStr, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(sx + sw + 8 * s, sy + 3 * s, _fLabel, stepsLabel, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        drawBattery(dc, cx, 413 * s, s);
    }

    // ---------------------------------------------------------------- parts

    // Two digits side by side from bitmap resources; cells overlap because the glyphs are slanted.
    private function drawPair(dc, x as Number, y as Number, value as Number, ids as Array) as Void {
        var stepX = ((CELL_W - OVERLAP) * _s).toNumber();
        dc.drawBitmap(x, y, WatchUi.loadResource(ids[value / 10]));
        dc.drawBitmap(x + stepX, y, WatchUi.loadResource(ids[value % 10]));
    }

    private function drawField(dc, x, y, kind as Symbol, label as String, value as String) as Void {
        drawMetricIcon(dc, kind, x + 7 * _s, y, _s);
        dc.setColor(C_LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + 20 * _s, y, _fLabel, label, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - 2 * _s, y + 27 * _s, _fValue, value, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(C_HAIR_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(x, y + 47 * _s, x + 105 * _s, y + 47 * _s);
    }

    // A short architectural rule makes the time block feel intentional and
    // gives the accent colour a second, very restrained use.
    private function drawTimeRail(dc, x, y0, y1, s) as Void {
        dc.setPenWidth(1);
        dc.setColor(C_HAIR, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x, y0 + 10 * s, x, y1 - 10 * s);
        dc.setPenWidth((3 * s).toNumber());
        dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x, y0, x, y0 + 10 * s);
        dc.drawLine(x, y1 - 10 * s, x, y1);
    }

    private function drawInnerBezel(dc, cx, cy, s) as Void {
        dc.setColor(C_HAIR_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, 201 * s);
    }

    private function drawMetricIcon(dc, kind as Symbol, x, y, s) as Void {
        dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);

        if (kind == :heart) {
            dc.drawCircle(x - 3 * s, y - 2 * s, 3 * s);
            dc.drawCircle(x + 3 * s, y - 2 * s, 3 * s);
            dc.drawLine(x - 6 * s, y - s, x, y + 6 * s);
            dc.drawLine(x + 6 * s, y - s, x, y + 6 * s);
        } else if (kind == :energy) {
            dc.drawArc(x, y, 7 * s, Graphics.ARC_CLOCKWISE, 45, 315);
            dc.drawLine(x + s, y - 6 * s, x - 3 * s, y + s);
            dc.drawLine(x - 3 * s, y + s, x + s, y + s);
            dc.drawLine(x + s, y + s, x - s, y + 6 * s);
        } else if (kind == :stress) {
            dc.drawLine(x - 7 * s, y + 2 * s, x - 4 * s, y - 2 * s);
            dc.drawLine(x - 4 * s, y - 2 * s, x - s, y + 3 * s);
            dc.drawLine(x - s, y + 3 * s, x + 3 * s, y - 4 * s);
            dc.drawLine(x + 3 * s, y - 4 * s, x + 7 * s, y + s);
        } else {
            dc.drawCircle(x, y + 5 * s, 3 * s);
            dc.drawLine(x, y - 7 * s, x, y + 4 * s);
            dc.drawRoundedRectangle(x - 3 * s, y - 8 * s, 6 * s, 13 * s, 3 * s);
        }
    }

    private function drawTicks(dc, cx, cy, s, minute as Number) as Void {
        for (var i = 0; i < 60; i++) {
            var a = Math.toRadians(90 - i * 6);
            var c = Math.cos(a);
            var n = Math.sin(a);
            var r1 = 224 * s;
            var r0;
            if (i == minute) {
                dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth((3 * s).toNumber());
                r0 = 210 * s;
            } else if (i % 5 == 0) {
                dc.setColor(C_TICK5, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth((2 * s).toNumber());
                r0 = 211 * s;
            } else {
                dc.setColor(C_TICK, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(1);
                r0 = 218 * s;
            }
            dc.drawLine(cx + r0 * c, cy - r0 * n, cx + r1 * c, cy - r1 * n);
        }
    }

    private function drawAodDetails(dc, cx, cy, s) as Void {
        dc.setColor(C_AOD, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(cx - 12 * s, cy, cx + 12 * s, cy);
        dc.fillCircle(cx, cy, (2 * s).toNumber());
    }

    // Thin arc along the bottom of the bezel: dark track plus accent progress (counter-clockwise from start).
    private function drawArcGauge(dc, cx, cy, r, start as Number, span as Number, frac as Float) as Void {
        if (frac < 0.0) { frac = 0.0; }
        if (frac > 1.0) { frac = 1.0; }
        var pen = (4 * _s).toNumber();
        dc.setPenWidth(pen);
        dc.setColor(0x202020, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, r, Graphics.ARC_COUNTER_CLOCKWISE, start, start + span);
        var deg = (span * frac).toNumber();
        if (deg >= 1) {
            dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, r, Graphics.ARC_COUNTER_CLOCKWISE, start, start + deg);
        }
    }

    // Small outlined battery glyph followed by the percentage.
    private function drawBattery(dc, cx, y, s) as Void {
        var stats = System.getSystemStats();
        var pct = (stats.battery + 0.5).toNumber();
        var text = pct.format("%d") + "%";
        var tw = dc.getTextWidthInPixels(text, _fLabel);
        var bw = 20 * s;
        var bh = 10 * s;
        var x0 = cx - (bw + 7 * s + tw) / 2;
        var color = pct <= 20 ? C_WARN : C_LABEL;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(x0, y - bh / 2, bw, bh, 2);
        dc.fillRectangle(x0 + bw, y - bh / 4, 2 * s, bh / 2);
        dc.fillRectangle(x0 + 2 * s, y - bh / 2 + 2 * s, (bw - 4 * s) * pct / 100, bh - 4 * s);
        dc.drawText(x0 + bw + 7 * s, y, _fLabel, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ---------------------------------------------------------------- data

    private function getHeartRate() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null && sample.heartRate != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return sample.heartRate;
        }
        return null;
    }

    private function getSensor(method as Symbol) {
        if ((Toybox has :SensorHistory) && (SensorHistory has method)) {
            var fn = new Lang.Method(SensorHistory, method);
            var sample = fn.invoke({:period => 1}).next();
            if (sample != null && sample.data != null) {
                return sample.data.toNumber();
            }
        }
        return null;
    }

    private function getTemperature() {
        if (Toybox has :Weather) {
            var c = Weather.getCurrentConditions();
            if (c != null && c.temperature != null) {
                return c.temperature;
            }
        }
        return null;
    }

    private function formatThousands(n as Number) as String {
        if (n < 1000) {
            return n.format("%d");
        }
        return (n / 1000).format("%d") + "," + (n % 1000).format("%03d");
    }
}
