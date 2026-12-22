import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// Pages: 0 = curve for 24 h, 1 = now, then the list of high and low waters,
// and sun and moon for the coming days.
class ForecastView extends WatchUi.View {
    private const ROWS = 6;
    private const DAYS = 4;         // days on one sun and moon page
    private const SKY_PAGES = 2;
    // Saves battery: data this new is not downloaded again on opening; "Reload" always downloads.
    private const FRESH = 1800;
    // Indoors GPS never answers, so stop looking after this many milliseconds.
    private const GPS_WAIT = 60000;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    public var name as String = T.s(:here);
    public var lat = null;
    public var lon = null;
    public var isFavorite as Boolean = false;

    private var _page as Number = 0;
    private var _d = null;
    private var _ev as Array = [];
    private var _fix as Array = [0, 0, 0];   // the user's correction
    private var _msg = null;
    private var _started as Boolean = false;

    private var _spotNo as Number = 0;         // goes up with every spot and download, so late answers are dropped
    private var _sky = null;                   // rows of the sun and moon page in view, with the key they belong to
    private var _named as Boolean = false;     // `name` is the area around the current position
    private var _byGps as Boolean = false;     // the current position is a GPS fix
    private var _seeking as Boolean = false;   // GPS is on
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize(spot) {
        View.initialize();
        open(spot);
    }

    // Shows another spot, or the current position when null. Loading starts in onShow.
    function open(spot) as Void {
        stopSeeking();
        _spotNo++;
        _page = 0;
        _msg = null;
        _started = false;
        isFavorite = spot != null;
        _named = false;
        name = isFavorite ? spot["name"] : T.s(:here);
        // The watch cannot tell indoors from outdoors: the phone's location is used at once,
        // and GPS replaces it when a fix comes in.
        if (!isFavorite) {
            LastFix.use();
            Place.fromPhone();
        }
        var at = isFavorite ? spot : GlanceSpot.position();
        lat = at == null ? null : at["lat"];
        lon = at == null ? null : at["lon"];
        _byGps = !isFavorite && at != null && Place.get()["gps"] == true;
        if (!isFavorite) { setName(); }
        use(at == null ? null : Tide.saved(at));
    }

    private function use(d) as Void {
        _d = d;
        refix();
    }

    // Applies the correction again after a change
    function refix() as Void {
        _fix = Fix.get(spot());
        _ev = _d == null || _d["h"] == null ? [] : Tide.events(_d, _fix);
    }

    // The next high (0) or low (1) water, or the height now (2), with the correction applied
    function preview(i as Number) as String {
        var now = Time.now().value();
        if (i == 2) {
            var v = _d == null || _d["h"] == null ? null : Tide.at(_d, _ev, _fix, now);
            return v == null ? name : T.s(:now) + " " + Units.height(v) + " " + Units.name();
        }
        var next = coming();
        for (var k = 0; k < next.size(); k++) {
            if (next[k][2] == (i == 0)) {
                return dayName(next[k][0]) + " " + Tide.clock(_d, next[k][0]) + "  " + Units.height(next[k][1]);
            }
        }
        return name;
    }

    private function dayName(t) as String {
        return T.day(Gregorian.utcInfo(new Time.Moment(t + _d["off"]), Time.FORMAT_SHORT).day_of_week - 1);
    }

    function onShow() as Void {
        locate();   // also when the language changed in the settings
        if (!_started) {
            _started = true;
            var limit = Time.now().value() - FRESH;
            var old = _d == null || _d["at"] <= limit;
            if (old && lat != null) { fetch(); }
            // a recent GPS fix is good enough; the phone's location is worth improving
            if (!isFavorite && (old || !_byGps || Place.get()["at"] <= limit)) { seek(); }
        }
    }

    // Names the current position after its area. Until that is known it says "My location".
    private function locate() as Void {
        if (isFavorite) { return; }
        setName();
        if (lat != null) { AreaLookup.start(lat, lon, method(:onArea)); }
    }

    function onArea(code as Number, data as Dictionary or String or Null, asked) as Void {
        AreaLookup.store(code, data, asked as Dictionary);
        if (!isFavorite) { setName(); }
        WatchUi.requestUpdate();
    }

    private function setName() as Void {
        var area = lat == null ? null : Area.find(lat, lon);
        _named = area != null;
        name = _named ? area : T.s(:here);
    }

    function load() as Void {
        locate();
        if (!isFavorite) { seek(); }
        if (lat != null) { fetch(); }
        WatchUi.requestUpdate();
    }

    private function seek() as Void {
        if (_seeking) { return; }
        _seeking = true;
        if (lat == null) { _msg = null; }
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
        _timer.start(method(:giveUp), GPS_WAIT, false);
    }

    private function stopSeeking() as Void {
        if (!_seeking) { return; }
        _seeking = false;
        _timer.stop();
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    function giveUp() as Void {
        stopSeeking();
        if (lat == null) { _msg = T.s(:noGps); }
        WatchUi.requestUpdate();
    }

    function onPosition(info as Position.Info) as Void {
        if (!_seeking || info.position == null || info.accuracy == null || info.accuracy < Position.QUALITY_POOR) { return; }
        stopSeeking();
        var deg = info.position.toDegrees();
        var moved = lat == null || (deg[0] - lat).abs() > 0.02 || (deg[1] - lon).abs() > 0.02;
        lat = deg[0].toFloat();
        lon = deg[1].toFloat();
        _byGps = true;
        Place.save(lat, lon, Time.now().value(), true);
        locate();
        if (moved) { fetch(); }
        WatchUi.requestUpdate();
    }

    function spot() as Dictionary {
        return {"name" => name, "lat" => lat, "lon" => lon, "gps" => !isFavorite};
    }

    private function fetch() as Void {
        _msg = T.s(:loading);
        _spotNo++;
        Tide.request(spot(), method(:onData), _spotNo);
    }

    function onData(code as Number, data as Dictionary or String or Null, spotNo) as Void {
        if (spotNo != _spotNo) { return; }
        if (code == 200 && data instanceof Dictionary && data["hourly"] != null) {
            use(Tide.pack(data, spot()));
            _msg = null;
            Application.Storage.setValue(Tide.key(spot()), _d);
        } else if (code == 400) {
            _msg = T.s(:noSea);
        } else {
            _msg = Net.errorText(code);
        }
        WatchUi.requestUpdate();
    }

    // Events still to come
    private function coming() as Array {
        var i = Tide.after(_ev, Time.now().value());
        return i < 0 ? [] : _ev.slice(i, null);
    }

    private function pageCount() as Number {
        return skyPage() + SKY_PAGES;
    }

    // The first sun and moon page
    private function skyPage() as Number {
        var n = (coming().size() + ROWS - 1) / ROWS;
        return 2 + (n > 2 ? 2 : n);
    }

    function turn(delta as Number) as Void {
        if (_ev.size() == 0) { return; }
        var p = _page + delta;
        if (p >= 0 && p < pageCount()) {
            _page = p;
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        dc.setAntiAlias(true);
        var now = Time.now().value();
        var level = _d == null || _d["h"] == null ? null : Tide.at(_d, _ev, _fix, now);
        if (level == null) {
            header(dc, 118);
            if (_named) { text(dc, 227, 100, Graphics.FONT_XTINY, "(" + T.s(:here) + ")", Colors.ON_RED); }
            text(dc, 227, _named ? 62 : 74, Graphics.FONT_SMALL, Draw.fit(dc, name, Graphics.FONT_SMALL, 290), Graphics.COLOR_WHITE);
            var none = _d != null && _d["h"] == null && _msg == null;
            text(dc, 227, 235, Graphics.FONT_TINY, _msg != null ? _msg : T.s(none ? :noSea : _seeking ? :gps : :expired), Colors.DIM);
            return;
        }
        if (_page >= pageCount()) { _page = pageCount() - 1; }
        if (_page == 0) { drawCurve(dc, now, level); }
        else if (_page == 1) { drawNow(dc, now, level); }
        else if (_page < skyPage()) { drawList(dc, (_page - 2) * ROWS); }
        else { drawSky(dc, now, (_page - skyPage()) * DAYS); }
        var n = pageCount();
        for (var i = 0; i < n; i++) {
            dc.setColor(i == _page ? Colors.HEADER : Colors.LINE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(227 + (i - (n - 1) / 2.0) * 16, 432, 4);
        }
    }

    private function drawNow(dc, now, level) as Void {
        var next = coming();
        header(dc, 122);
        var up = next.size() > 0 ? next[0][2] : null;
        title(dc, up == null ? "" : T.s(up ? :rising : :falling));

        // arrow and current height
        var str = Units.height(level) + " " + Units.name();
        var w = dc.getTextWidthInPixels(str, Graphics.FONT_LARGE);
        if (up != null) {
            var x = 227 - w / 2 - 14;
            var s = up ? -1 : 1;
            dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - 20, 176 - 17 * s], [x + 20, 176 - 17 * s], [x, 176 + 17 * s]]);
        }
        text(dc, 227 + 20, 176, Graphics.FONT_LARGE, str, Colors.INK);
        text(dc, 227, 220, Graphics.FONT_XTINY, T.s(_fix[2] == 0 ? :msl : :fixed), Colors.DIM);

        for (var i = 0; i < 3 && i < next.size(); i++) {
            row(dc, 266 + i * 42, next[i], Graphics.FONT_TINY, false);
        }
        status(dc);
    }

    // Spot name over a line of details. The current position gets "(My location)" in between.
    private function title(dc, sub as String) as Void {
        var by = _byGps ? "GPS" : T.s(:byPhone);
        if (_named) {
            var font = dc.getTextWidthInPixels(name, Graphics.FONT_SMALL) > 200 ? Graphics.FONT_XTINY : Graphics.FONT_SMALL;
            text(dc, 227, 40, font, Draw.fit(dc, name, font, 230), Graphics.COLOR_WHITE);
            text(dc, 227, 72, Graphics.FONT_XTINY, "(" + T.s(:here) + " · " + by + ")", Colors.ON_RED);
            text(dc, 227, 101, Graphics.FONT_XTINY, sub, Colors.ON_RED);
            return;
        }
        text(dc, 227, 58, Graphics.FONT_SMALL, Draw.fit(dc, name, Graphics.FONT_SMALL, 270), Graphics.COLOR_WHITE);
        text(dc, 227, 98, Graphics.FONT_XTINY, isFavorite ? sub : sub + "  ·  " + by, Colors.ON_RED);
    }

    // Message, or when the data was downloaded
    private function status(dc) as Void {
        var at = Gregorian.info(new Time.Moment(_d["at"]), Time.FORMAT_SHORT);
        text(dc, 227, 398, Graphics.FONT_XTINY, _msg != null ? _msg : _seeking ? T.s(:gps)
            : T.s(:updated) + " " + at.hour.format("%02d") + ":" + at.min.format("%02d"), Colors.DIM);
    }

    // "High  21:40  +0.85"
    private function row(dc, y, e, font, withDay as Boolean) as Void {
        dc.setColor(e[2] ? Colors.HEADER : Colors.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(withDay ? 108 : 70, y, font, T.s(e[2] ? :high : :low), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (withDay) {
            var i = Gregorian.utcInfo(new Time.Moment(e[0] + _d["off"]), Time.FORMAT_SHORT);
            text(dc, 70, y, font, T.day(i.day_of_week - 1), Colors.INK);
        }
        text(dc, 252, y, font, Tide.clock(_d, e[0]), Colors.INK);
        dc.drawText(withDay ? 392 : 408, y, font, Units.height(e[1]), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawCurve(dc, now, level) as Void {
        header(dc, 118);
        title(dc, T.s(:now) + " " + Units.height(level) + " " + Units.name());
        status(dc);

        var start = now - 3 * 3600;
        if (start < _d["t0"]) { start = _d["t0"]; }
        // data saved by an older version starts at midnight: a correction leaves its first hours empty
        for (var i = 0; i < 4 && Tide.at(_d, _ev, _fix, start) == null; i++) { start += 1800; }
        var n = 48;   // half-hour steps
        var v = [];
        var min = null;
        var max = null;
        var minAt = 0;
        var maxAt = 0;
        for (var i = 0; i <= n; i++) {
            var y = Tide.at(_d, _ev, _fix, start + i * 1800);
            if (y == null) { break; }
            v.add(y);
            if (min == null || y < min) { min = y; minAt = start + i * 1800; }
            if (max == null || y > max) { max = y; maxAt = start + i * 1800; }
        }
        if (v.size() < 2) { return; }
        // use the exact high and low water when they are in view
        for (var i = 0; i < _ev.size(); i++) {
            var e = _ev[i];
            if (e[0] < start || e[0] > start + (v.size() - 1) * 1800) { continue; }
            if (e[2] && e[1] >= max - 0.02) { max = e[1]; maxAt = e[0]; }
            if (!e[2] && e[1] <= min + 0.02) { min = e[1]; minAt = e[0]; }
        }
        var span = max - min < 0.2 ? 0.2 : max - min;
        var x0 = 57.0;
        var step = 340.0 / n;
        var base = 335;
        var top = 178;
        var low = 285;   // lowest point of the curve; its label sits below
        dc.setColor(0xCFE3F8, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i + 1 < v.size(); i++) {
            var x = x0 + i * step;
            dc.fillPolygon([[x, base], [x, low - (v[i] - min) / span * (low - top)],
                [x + step + 1, low - (v[i + 1] - min) / span * (low - top)], [x + step + 1, base]]);
        }
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(5);
        for (var i = 0; i + 1 < v.size(); i++) {
            dc.drawLine(x0 + i * step, low - (v[i] - min) / span * (low - top),
                x0 + (i + 1) * step, low - (v[i + 1] - min) / span * (low - top));
        }
        // now
        var nx = x0 + (now - start) / 1800.0 * step;
        var ny = low - (level - min) / span * (low - top);
        dc.setColor(0xD9480F, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(nx, ny, 9);
        // clock marks every 6 h, local to the spot
        var first = (start + _d["off"] + 21599) / 21600 * 21600 - _d["off"];
        for (var t = first; t <= start + n * 1800; t += 21600) {
            text(dc, x0 + (t - start) / 1800.0 * step, 356, Graphics.FONT_XTINY, Tide.clock(_d, t).substring(0, 2), Colors.DIM);
        }
        mark(dc, x0 + (maxAt - start) / 1800.0 * step, top, -27, maxAt, max);
        mark(dc, x0 + (minAt - start) / 1800.0 * step, low, 25, minAt, min);
    }

    // Dot on the curve with its time and height above or below it
    private function mark(dc, x, y, dy, at, height) as Void {
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 7);
        var str = Tide.clock(_d, at) + "  " + Units.height(height);
        var half = dc.getTextWidthInPixels(str, Graphics.FONT_XTINY) / 2;
        if (x < 48 + half) { x = 48 + half; }
        if (x > 406 - half) { x = 406 - half; }
        text(dc, x, y + dy, Graphics.FONT_XTINY, str, Colors.INK);
    }

    // One row per day: sunrise over sunset, the moon's shape at noon, moonrise over moonset.
    private function drawSky(dc, now, from as Number) as Void {
        header(dc, 96);
        text(dc, 227, 58, Graphics.FONT_TINY, T.s(:sky), Graphics.COLOR_WHITE);
        var midnight = (now + _d["off"]) / 86400 * 86400 - _d["off"] + from * 86400;
        var key = midnight + "," + lat + "," + lon;
        if (_sky == null || !_sky[0].equals(key)) {
            var rows = [];
            for (var i = 0; i < DAYS; i++) {
                var t = midnight + i * 86400;
                rows.add([t, Sky.riseSet(false, t, lat, lon), Sky.phase(t + 43200), Sky.riseSet(true, t, lat, lon)]);
            }
            _sky = [key, rows];
        }
        for (var i = 0; i < DAYS; i++) {
            var r = _sky[1][i];
            var y = 138 + i * 72;
            var day = Gregorian.utcInfo(new Time.Moment(r[0] + _d["off"]), Time.FORMAT_SHORT);
            text(dc, 86, y - 14, Graphics.FONT_XTINY, T.day(day.day_of_week - 1), Colors.INK);
            text(dc, 86, y + 14, Graphics.FONT_XTINY, day.day.toString(), Colors.DIM);
            times(dc, 172, y, r[1]);
            drawMoon(dc, 256, y, 21, r[2]);
            times(dc, 344, y, r[3]);
            if (i < DAYS - 1) {
                dc.setColor(Colors.LINE, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(1);
                dc.drawLine(60, y + 36, 394, y + 36);
            }
        }
    }

    // Rise with an up arrow over set with a down arrow
    private function times(dc, x, y, rs as Array) as Void {
        for (var i = 0; i < 2; i++) {
            var cy = y - 14 + i * 28;
            var s = i == 0 ? 1 : -1;
            dc.setColor(i == 0 ? 0xD9480F : Colors.HEADER, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x - 48, cy + 5 * s], [x - 34, cy + 5 * s], [x - 41, cy - 6 * s]]);
            text(dc, x + 8, cy, Graphics.FONT_XTINY, rs[i] == null ? "--:--" : Tide.clock(_d, rs[i] + 30), Colors.INK);
        }
    }

    // White is the lit part; seen from the southern hemisphere the moon is upside down.
    private function drawMoon(dc, x, y, r, phase) as Void {
        dc.setColor(0x8C8C8C, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r);
        var side = (phase < 180) == (lat >= 0) ? 1 : -1;
        var edge = Sky.cos(phase);
        var pts = [];
        for (var a = -90; a <= 90; a += 15) { pts.add([x + side * r * Sky.cos(a), y + r * Sky.sin(a)]); }
        for (var a = 75; a >= -75; a -= 15) { pts.add([x + side * edge * r * Sky.cos(a), y + r * Sky.sin(a)]); }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(x, y, r);
    }

    private function drawList(dc, from as Number) as Void {
        var next = coming();
        header(dc, 96);
        text(dc, 227, 58, Graphics.FONT_TINY, T.s(:table), Graphics.COLOR_WHITE);
        for (var i = 0; i < ROWS && from + i < next.size(); i++) {
            row(dc, 128 + i * 42, next[from + i], Graphics.FONT_XTINY, true);
        }
    }

    private function text(dc, x, y, font, str, color) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, str, CENTER);
    }

    private function header(dc, height) as Void {
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, dc.getWidth(), height);
    }
}
