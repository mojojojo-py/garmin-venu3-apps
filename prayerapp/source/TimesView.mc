import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

module Colors {
    const FOCUS = 0x14452F;     // chosen row of a menu
    const BG = 0x000000;
    const PANEL = 0x0B6B45;
    const ON_PANEL = 0xC4EBD8;
    const NEXT = 0x5FD39A;
    const INK = 0xFFFFFF;
    const CLOCK = 0xFFE100;     // the time of day beside the list
    const DIM = 0x9A9A9A;
    const LINE = 0x3A3A3A;
}

// Pages: 0 today, 1 tomorrow, 2 qibla.
class TimesView extends WatchUi.View {
    var page as Number = 0;
    var searching as Boolean = false;
    private var _timer as Timer.Timer;
    private var _aligned as Boolean = false;

    function initialize() {
        View.initialize();
        _timer = new Timer.Timer();
    }

    function onShow() as Void { restartTimer(); }

    function onHide() as Void {
        _timer.stop();
        if (searching) { stopGps(); }
    }

    function restartTimer() as Void {
        _timer.stop();
        _timer.start(method(:onTick), page == 2 ? 200 : 1000, true);
    }

    function onTick() as Void { WatchUi.requestUpdate(); }

    function turn(step as Number) as Void {
        page = (page + step + 3) % 3;
        _aligned = false;
        restartTimer();
        WatchUi.requestUpdate();
    }

    function startGps() as Void {
        searching = true;
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
        WatchUi.requestUpdate();
    }

    function stopGps() as Void {
        searching = false;
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    function onPosition(info as Position.Info) as Void {
        if (!searching || info.accuracy < Position.QUALITY_POOR || info.position == null) { return; }
        var p = info.position.toDegrees();
        stopGps();
        Place.save(p[0], p[1], Time.now().value(), null);
        Reminder.schedule();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        dc.setAntiAlias(true);
        var loc = Place.get();
        if (searching) { message(dc, T.s(:gps), T.s(:gpsHint)); return; }
        if (loc == null) { message(dc, T.s(:noLoc), T.s(:tapGps)); return; }
        if (page == 2) { drawQibla(dc, loc); } else { drawTimes(dc, loc); }
        drawDots(dc);
    }

    private function message(dc, title, sub) as Void {
        var w = dc.getWidth();
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.drawText(w / 2, w * 0.44, Graphics.FONT_SMALL, title, just);
        dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, w * 0.56, Graphics.FONT_XTINY, sub, just);
    }

    private function drawDots(dc) as Void {
        var w = dc.getWidth();
        for (var i = 0; i < 3; i++) {
            var a = Math.toRadians(180 - (1 - i) * 5);
            dc.setColor(i == page ? Colors.INK : 0x555555, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(w / 2 + Math.cos(a) * w * 0.475, w / 2 - Math.sin(a) * w * 0.475, 5);
        }
    }

    private function drawTimes(dc, loc) as Void {
        var w = dc.getWidth();
        var mid = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var now = Time.now().value();
        var today = page == 0;
        var date = Prayer.midnightOf(now, page);
        var next = Prayer.next(now, loc["lat"], loc["lon"]);
        var t = Prayer.day(now, page, loc["lat"], loc["lon"]);

        dc.setColor(Colors.PANEL, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, w, w * 0.375);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        if (today && next != null) {
            dc.drawText(w / 2, w * 0.15, Graphics.FONT_SMALL, T.clock(next[1]), mid);
            dc.setColor(Colors.ON_PANEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, w * 0.06, Graphics.FONT_XTINY, T.s(Prayer.KEYS[next[0]]), mid);
            dc.drawText(w / 2, w * 0.24, Graphics.FONT_XTINY, T.s(:left) + " " + T.span(next[1] - now), mid);
            dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, w * 0.325, Graphics.FONT_XTINY, T.gregorian(date, false) + " · " + T.hijri(date), mid);
        } else {
            dc.drawText(w / 2, w * 0.12, Graphics.FONT_SMALL, today ? "--:--" : T.s(:tomorrow), mid);
            dc.setColor(Colors.ON_PANEL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, w * 0.225, Graphics.FONT_XTINY, T.gregorian(date, true), mid);
            dc.drawText(w / 2, w * 0.315, Graphics.FONT_XTINY, T.hijri(date), mid);
        }

        var left = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        var right = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
        for (var i = 0; i < 6; i++) {
            var y = w * (0.435 + i * 0.086);
            var isNext = today && next != null && t[i] == next[1];
            var color = isNext ? Colors.NEXT : (i == Prayer.SUNRISE || (today && t[i] != null && t[i] <= now) ? Colors.DIM : Colors.INK);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w * 0.24, y, Graphics.FONT_XTINY, T.s(Prayer.KEYS[i]), left);
            dc.drawText(w * 0.76, y, Graphics.FONT_XTINY, T.clock(t[i]), right);
        }
        if (today) { drawClock(dc, now); }
    }

    // The time of day: the hour left of the list, the minutes right of it.
    private function drawClock(dc, now) as Void {
        var w = dc.getWidth();
        var mid = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        // number sizes differ per watch: take the largest that fits beside the list
        var fonts = [Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL];
        var f = 0;
        while (f < fonts.size() - 1 && dc.getTextWidthInPixels("00", fonts[f]) > w * 0.165) { f++; }
        var hm = T.hourMinute(now);
        dc.setColor(Colors.CLOCK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.137, w * 0.545, fonts[f], hm[0], mid);
        dc.drawText(w * 0.863, w * 0.545, fonts[f], hm[1], mid);
    }

    // Bearing to the Kaaba in degrees from true north.
    static function bearing(lat, lon) {
        var r = Math.PI / 180.0d;
        var d = (39.8262d - lon) * r;
        var b = Math.atan2(Math.sin(d), Math.cos(lat * r) * Math.tan(21.4225d * r) - Math.sin(lat * r) * Math.cos(d)) / r;
        return b < 0 ? b + 360 : b;
    }

    private function drawQibla(dc, loc) as Void {
        var w = dc.getWidth();
        var c = w / 2;
        var mid = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var q = bearing(loc["lat"], loc["lon"]);
        var heading = Sensor.getInfo().heading;
        var off = null;
        if (heading != null) {
            off = Prayer.mod(q - Math.toDegrees(heading) + 540.0d, 360.0d) - 180.0d;
        }
        var ok = off != null && off < 5 && off > -5;
        if (ok && !_aligned && Attention has :vibrate) { Attention.vibrate([new Attention.VibeProfile(60, 150)]); }
        _aligned = ok;

        dc.setPenWidth(6);
        dc.setColor(ok ? Colors.NEXT : Colors.LINE, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(c, c, w * 0.42);
        if (off != null) {
            // north mark
            var n = -heading;
            dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(c + Math.sin(n) * w * 0.35, c - Math.cos(n) * w * 0.35, Graphics.FONT_XTINY, isId() ? "U" : "N", mid);
            // pointer to the qibla
            var a = Math.toRadians(off);
            var pts = [[0, -0.46], [0.055, -0.36], [-0.055, -0.36]];
            var out = [];
            for (var i = 0; i < 3; i++) {
                out.add([c + (pts[i][0] * Math.cos(a) - pts[i][1] * Math.sin(a)) * w,
                         c + (pts[i][0] * Math.sin(a) + pts[i][1] * Math.cos(a)) * w]);
            }
            dc.setColor(Colors.NEXT, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(out);
        }
        dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(c, w * 0.36, Graphics.FONT_XTINY, T.s(:qibla), mid);
        dc.setColor(ok ? Colors.NEXT : Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(c, c, Graphics.FONT_LARGE, (q + 0.5).toNumber() + "°", mid);
        if (off == null) {
            dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(c, w * 0.64, Graphics.FONT_XTINY, T.s(:noCompass), mid);
        }
    }

    private function isId() as Boolean { return T.isIndonesian(); }
}

class TimesDelegate extends WatchUi.BehaviorDelegate {
    private var _view as TimesView;

    function initialize(view as TimesView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean { _view.turn(1); return true; }
    function onPreviousPage() as Boolean { _view.turn(-1); return true; }
    function onMenu() as Boolean { return onSelect(); }

    function onSelect() as Boolean {
        if (_view.searching) { return true; }
        if (Place.get() == null) { _view.startGps(); return true; }
        var m = new SettingsMenu();
        WatchUi.pushView(m, new SettingsDelegate(m, _view), WatchUi.SLIDE_LEFT);
        return true;
    }

    function onBack() as Boolean {
        if (!_view.searching) { return false; }
        _view.stopGps();
        WatchUi.requestUpdate();
        return true;
    }
}
