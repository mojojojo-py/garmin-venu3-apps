import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// Pages: 0 = this hour, 1 = 24 h wind, 2 = 24 h humidity, 3.. = table with one row per 3 h.
class ForecastView extends WatchUi.View {

    private const HOURS = 72;
    private const ROWS = 6;
    // Saves battery: data this new is not downloaded again on opening; "Reload" always downloads.
    private const FRESH = 1800;
    // Indoors GPS never answers, so stop looking after this many milliseconds.
    private const GPS_WAIT = 60000;
    private const C_DIM = Colors.DIM;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    public var name as String = T.s(:here);
    public var lat = null;
    public var lon = null;
    public var isFavorite as Boolean = false;

    private var _page as Number = 0;
    private var _d = null;       // {"t0","off","ws","wg","wd","tc","rh","wh","at","lat","lon"}
    private var _msg = null;     // status or error
    private var _s as Float = 1.0;
    private var _started as Boolean = false;
    private var _spotNo as Number = 0;   // goes up with every spot and download, so late answers are dropped
    private var _seeking as Boolean = false;   // GPS is on
    private var _named as Boolean = false;     // `name` is the area around the current position
    private var _byGps as Boolean = false;     // the current position is a GPS fix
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
        var at = isFavorite ? spot : Here.update();
        lat = at == null ? null : at["lat"];
        lon = at == null ? null : at["lon"];
        _byGps = !isFavorite && at != null && at["gps"];
        if (!isFavorite) { setName(); }
        _d = Application.Storage.getValue(key());
        if (!isFavorite && _d != null && (at == null || !Here.near(_d, lat, lon, 0.05))) { _d = null; }
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _s = dc.getWidth() / 454.0;
    }

    function onShow() as Void {
        locate();   // also when the language changed in the settings
        if (!_started) {
            _started = true;
            var limit = Time.now().value() - FRESH;
            var old = _d == null || _d["at"] <= limit || _d["rh"] == null;   // "rh" is missing in data of older versions
            if (old && lat != null) { fetch(); }
            // a recent GPS fix is good enough; the phone's location is worth improving
            if (!isFavorite && (old || !_byGps || Here.get()["at"] <= limit)) { seek(); }
        }
    }

    private function key() as String {
        return isFavorite ? "fc:" + name : "fc:@gps";
    }

    // ---------------------------------------------------------------- loading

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

    // The watch cannot tell indoors from outdoors: the phone's location is used at once,
    // and GPS replaces it when a fix comes in.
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
        var moved = lat == null || !Here.near({"lat" => lat, "lon" => lon}, deg[0], deg[1], 0.02);
        lat = deg[0].toFloat();
        lon = deg[1].toFloat();
        _byGps = true;
        Here.save(lat, lon, Time.now().value(), true);
        locate();
        if (moved) { fetch(); }
        WatchUi.requestUpdate();
    }

    private function fetch() as Void {
        _spotNo++;
        _msg = T.s(:loading);
        request("https://api.open-meteo.com/v1/forecast", {
            "latitude" => lat.format("%.4f"),
            "longitude" => lon.format("%.4f"),
            "hourly" => "wind_speed_10m,wind_gusts_10m,wind_direction_10m,temperature_2m,relative_humidity_2m",
            "wind_speed_unit" => "kn",
            "timeformat" => "unixtime",
            "timezone" => "auto",
            "forecast_hours" => HOURS.toString()
        }, method(:onForecast));
    }

    private function request(url as String, params as Dictionary, cb) as Void {
        Communications.makeWebRequest(url, params, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            :context => _spotNo
        }, cb);
    }

    function onForecast(code as Number, data as Dictionary or String or Null, spotNo) as Void {
        if (spotNo != _spotNo) { return; }
        if (code == 200 && data instanceof Dictionary && data["hourly"] != null) {
            var h = data["hourly"] as Dictionary;
            _d = {
                "t0" => h["time"][0], "off" => data["utc_offset_seconds"], "at" => Time.now().value(),
                "ws" => h["wind_speed_10m"], "wg" => h["wind_gusts_10m"],
                "wd" => h["wind_direction_10m"], "tc" => h["temperature_2m"], "rh" => h["relative_humidity_2m"], "wh" => null,
                "lat" => lat, "lon" => lon
            };
            _msg = null;
            save();
            // wave height is a separate service and only exists near the sea
            request("https://marine-api.open-meteo.com/v1/marine", {
                "latitude" => lat.format("%.4f"),
                "longitude" => lon.format("%.4f"),
                "hourly" => "wave_height",
                "timeformat" => "unixtime",
                "forecast_hours" => HOURS.toString()
            }, method(:onMarine));
        } else {
            _msg = Net.errorText(code);
        }
        WatchUi.requestUpdate();
    }

    function onMarine(code as Number, data as Dictionary or String or Null, spotNo) as Void {
        if (spotNo != _spotNo) { return; }
        if (code == 200 && data instanceof Dictionary && data["hourly"] != null && _d != null) {
            var h = data["hourly"] as Dictionary;
            // only use it when both series start at the same hour
            if (h["wave_height"] != null && h["wave_height"][0] != null && h["time"][0] == _d["t0"]) {
                _d["wh"] = h["wave_height"];
                save();
                WatchUi.requestUpdate();
            }
        }
    }

    private function save() as Void {
        Application.Storage.setValue(key(), _d);
    }

    // ---------------------------------------------------------------- paging

    private function pageCount() as Number {
        return 3 + HOURS / 3 / ROWS;
    }

    function turn(delta as Number) as Void {
        if (_d == null) { return; }
        var p = _page + delta;
        if (p >= 0 && p < pageCount()) {
            _page = p;
            WatchUi.requestUpdate();
        }
    }

    // ---------------------------------------------------------------- drawing

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
        var cx = dc.getWidth() / 2;

        // cached data: skip the hours that have already passed
        var first = 0;
        if (_d != null) {
            first = (Time.now().value() - _d["t0"]) / 3600;
            if (first < 0) { first = 0; }
        }
        if (_d == null || first >= _d["ws"].size()) {
            header(dc, 118);
            if (_named) { text(dc, cx, 100, Graphics.FONT_XTINY, "(" + T.s(:here) + ")", Colors.ON_RED); }
            text(dc, cx, _named ? 62 : 74, Graphics.FONT_SMALL, Draw.fit(dc, name, Graphics.FONT_SMALL, 290 * _s), Graphics.COLOR_WHITE);
            text(dc, cx, 235, Graphics.FONT_TINY, _msg != null ? _msg : T.s(_seeking ? :gps : :expired), C_DIM);
            return;
        }

        if (_page == 0) {
            drawNow(dc, cx, first);
        } else if (_page == 1) {
            drawChart(dc, cx, first);
        } else if (_page == 2) {
            drawHumidity(dc, cx, first);
        } else {
            drawTable(dc, cx, first + (_page - 3) * ROWS * 3);
        }
        drawDots(dc);
    }

    // Spot name over a line of details. The current position gets "(My location)" in between.
    private function title(dc, cx, sub as String) as Void {
        var by = _byGps ? "GPS" : T.s(:byPhone);
        if (_named) {
            var font = dc.getTextWidthInPixels(name, Graphics.FONT_SMALL) > 200 * _s ? Graphics.FONT_XTINY : Graphics.FONT_SMALL;
            text(dc, cx, 40, font, Draw.fit(dc, name, font, 230 * _s), Graphics.COLOR_WHITE);
            text(dc, cx, 72, Graphics.FONT_XTINY, "(" + T.s(:here) + " · " + by + ")", Colors.ON_RED);
            text(dc, cx, 101, Graphics.FONT_XTINY, sub, Colors.ON_RED);
            return;
        }
        text(dc, cx, 58, Graphics.FONT_SMALL, Draw.fit(dc, name, Graphics.FONT_SMALL, 270 * _s), Graphics.COLOR_WHITE);
        text(dc, cx, 98, Graphics.FONT_XTINY, isFavorite ? sub : sub + "  ·  " + by, Colors.ON_RED);
    }

    private function drawNow(dc, cx, i as Number) as Void {
        var ws = _d["ws"][i];
        var wd = _d["wd"][i];
        header(dc, 122);
        title(dc, cx, dayHour(i) + ".00");

        // direction dial on the left, speed on the right
        var ax = 118 * _s;
        var ay = 194 * _s;
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(ax, ay, 56 * _s);
        drawArrow(dc, ax, ay, 40 * _s, wd, Graphics.COLOR_WHITE);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        var num = Units.speed(ws);
        var nf = Graphics.FONT_NUMBER_HOT;
        dc.drawText(200 * _s, ay, nf, num, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(208 * _s + dc.getTextWidthInPixels(num, nf), ay + 18 * _s, Graphics.FONT_TINY, Units.name(),
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var dir = wd == null ? "--" : Wind.compass(wd) + " " + wd.format("%d") + "°";
        chip(dc, cx, 278, Graphics.FONT_TINY, T.s(:gusts) + " " + Units.speed(_d["wg"][i]) + " " + Units.name(), Wind.color(_d["wg"][i]));
        text(dc, cx, 322, Graphics.FONT_TINY, dir + "  ·  Bft " + beaufort(ws), Colors.INK);

        // temperature, humidity and wave height, the last two behind an icon
        var parts = [];
        if (_d["tc"][i] != null) { parts.add([null, _d["tc"][i].format("%.0f") + "°C"]); }
        if (_d["rh"] != null && i < _d["rh"].size() && _d["rh"][i] != null) { parts.add([:drop, _d["rh"][i].format("%d") + "%"]); }
        if (_d["wh"] != null && i < _d["wh"].size() && _d["wh"][i] != null) { parts.add([:wave, _d["wh"][i].format("%.1f") + " m"]); }
        drawParts(dc, cx, 358, parts);

        var at = Gregorian.info(new Time.Moment(_d["at"]), Time.FORMAT_SHORT);
        var status = _msg != null ? _msg : T.s(:updated) + " " + at.hour.format("%02d") + "." + at.min.format("%02d");
        if (_msg == null && _seeking) { status = T.s(:gps); }
        text(dc, cx, 400, Graphics.FONT_XTINY, status, C_DIM);
    }

    // A centred row of [icon or null, text]
    private function drawParts(dc, cx, y, parts as Array) as Void {
        var font = Graphics.FONT_TINY;
        var gap = 22 * _s;
        var w = partsWidth(dc, parts, font, gap);
        if (w > 350 * _s) {
            font = Graphics.FONT_XTINY;
            gap = 14 * _s;
            w = partsWidth(dc, parts, font, gap);
        }
        var x = cx - w / 2;
        for (var i = 0; i < parts.size(); i++) {
            var icon = parts[i][0];
            if (icon == :drop) { drawDrop(dc, x + 9 * _s, y * _s); }
            else if (icon == :wave) { drawWave(dc, x, y * _s); }
            x += iconWidth(icon);
            dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y * _s, font, parts[i][1], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            x += dc.getTextWidthInPixels(parts[i][1], font) + gap;
        }
    }

    private function partsWidth(dc, parts as Array, font, gap) {
        var w = -gap;
        for (var i = 0; i < parts.size(); i++) {
            w += gap + iconWidth(parts[i][0]) + dc.getTextWidthInPixels(parts[i][1], font);
        }
        return w;
    }

    private function iconWidth(icon) {
        return icon == null ? 0 : (icon == :drop ? 24 : 36) * _s;
    }

    // Water drop: humidity
    private function drawDrop(dc, x, y) as Void {
        dc.setColor(Colors.WATER, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y + 4 * _s, 9 * _s);
        dc.fillPolygon([[x, y - 14 * _s], [x + 8.2 * _s, y + 0.5 * _s], [x - 8.2 * _s, y + 0.5 * _s]]);
    }

    // Two wavy lines: wave height
    private function drawWave(dc, x, y) as Void {
        dc.setColor(Colors.WATER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        for (var k = 0; k < 2; k++) {
            var cy = y + (k == 0 ? -4 : 6) * _s;
            var px = x;
            var py = cy;
            for (var a = 1; a <= 14; a++) {
                var nx = x + a * 2 * _s;
                var ny = cy - 3.5 * _s * Math.sin(a * Math.PI / 3.5);
                dc.drawLine(px, py, nx, ny);
                px = nx;
                py = ny;
            }
        }
        dc.setPenWidth(1);
    }

    private function drawChart(dc, cx, first as Number) as Void {
        var n = _d["ws"].size() - first;
        if (n > 24) { n = 24; }
        var top = 15.0;
        var peak = 0.0;
        for (var i = 0; i < n; i++) {
            var g = _d["wg"][first + i];
            if (g != null && g > peak) { peak = g; }
        }
        if (peak > top) { top = peak; }
        header(dc, 118);
        text(dc, cx, 58, Graphics.FONT_SMALL, T.s(:next24), Graphics.COLOR_WHITE);
        text(dc, cx, 98, Graphics.FONT_XTINY, T.s(:maxGust) + " " + Units.speed(peak) + " " + Units.name(), Colors.ON_RED);

        var x0 = 65 * _s;
        var step = 13.5 * _s;
        var base = 335 * _s;
        var height = 200 * _s;
        dc.setColor(0xF1F1F1, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x0 - 12 * _s, base - height - 10 * _s, 24 * step + 20 * _s, height + 14 * _s, 12 * _s);
        for (var i = 0; i < n; i++) {
            var ws = _d["ws"][first + i];
            var g = _d["wg"][first + i];
            var x = x0 + i * step;
            if (g != null) {
                dc.setColor(0xD6D6D6, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(x, base - g / top * height, 10 * _s, g / top * height);
            }
            if (ws != null) {
                dc.setColor(Wind.color(ws), Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(x, base - ws / top * height, 10 * _s, ws / top * height);
            }
            if (i % 6 == 0) {
                text(dc, x + 5 * _s, 356, Graphics.FONT_XTINY, hourOf(first + i).format("%02d"), C_DIM);
            }
        }
        text(dc, cx, 394, Graphics.FONT_XTINY, T.s(:legend), C_DIM);
    }

    // Relative humidity for the next 24 hours, on a fixed scale of 0 to 100 %.
    private function drawHumidity(dc, cx, first as Number) as Void {
        var rh = _d["rh"];
        header(dc, 118);
        text(dc, cx, 58, Graphics.FONT_SMALL, T.s(:humidity), Graphics.COLOR_WHITE);
        var now = rh == null ? null : rh[first];
        text(dc, cx, 98, Graphics.FONT_XTINY, T.s(:now) + " " + (now == null ? "--" : now.format("%d") + "%"), Colors.ON_RED);
        if (rh == null) {
            text(dc, cx, 235, Graphics.FONT_TINY, _msg != null ? _msg : "--", C_DIM);
            return;
        }
        var n = rh.size() - first;
        if (n > 24) { n = 24; }
        var x0 = 65 * _s;
        var step = 13.5 * _s;
        var base = 335 * _s;
        var height = 200 * _s;
        dc.setColor(0xF1F1F1, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x0 - 12 * _s, base - height - 10 * _s, 24 * step + 20 * _s, height + 14 * _s, 12 * _s);
        var low = null;
        var high = null;
        for (var i = 0; i < n; i++) {
            var v = rh[first + i];
            var x = x0 + i * step;
            if (v != null) {
                if (low == null || v < low) { low = v; }
                if (high == null || v > high) { high = v; }
                dc.setColor(0x2F8FD0, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(x, base - v / 100.0 * height, 10 * _s, v / 100.0 * height);
            }
            if (i % 6 == 0) {
                text(dc, x + 5 * _s, 356, Graphics.FONT_XTINY, hourOf(first + i).format("%02d"), C_DIM);
            }
        }
        if (low != null) {
            text(dc, cx, 394, Graphics.FONT_XTINY, "Min " + low.format("%d") + "%  ·  Max " + high.format("%d") + "%", C_DIM);
        }
    }

    private function drawTable(dc, cx, start as Number) as Void {
        header(dc, 68);
        text(dc, cx, 44, Graphics.FONT_XTINY, Draw.fit(dc, name, Graphics.FONT_XTINY, 230 * _s), Graphics.COLOR_WHITE);
        text(dc, 232, 86, Graphics.FONT_XTINY, Units.name(), C_DIM);
        text(dc, 306, 86, Graphics.FONT_XTINY, T.s(:gustCol), C_DIM);
        if (_d["wh"] != null) {
            text(dc, 376, 86, Graphics.FONT_XTINY, "m", C_DIM);
        }
        for (var r = 0; r < ROWS; r++) {
            var i = start + r * 3;
            if (i >= _d["ws"].size()) { break; }
            var y = 122 + r * 44;
            var ws = _d["ws"][i];
            text(dc, 96, y, Graphics.FONT_XTINY, dayHour(i), Colors.INK);
            drawArrow(dc, 174 * _s, y * _s, 15 * _s, _d["wd"][i], Colors.HEADER);
            chip(dc, 232, y, Graphics.FONT_TINY, Units.speed(ws), Wind.color(ws));
            chip(dc, 306, y, Graphics.FONT_TINY, Units.speed(_d["wg"][i]), Wind.color(_d["wg"][i]));
            if (_d["wh"] != null && i < _d["wh"].size() && _d["wh"][i] != null) {
                text(dc, 376, y, Graphics.FONT_XTINY, _d["wh"][i].format("%.1f"), C_DIM);
            }
        }
    }

    private function drawDots(dc) as Void {
        var n = pageCount();
        for (var i = 0; i < n; i++) {
            dc.setColor(i == _page ? Colors.HEADER : Colors.LINE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle((227 + (i - (n - 1) / 2.0) * 16) * _s, 432 * _s, 4 * _s);
        }
    }

    // Arrow pointing where the wind blows to; `from` is the meteorological direction in degrees.
    private function drawArrow(dc, x, y, r, from, color) as Void {
        if (from == null) { return; }
        var a = Math.toRadians(from + 180);
        var c = Math.cos(a);
        var s = Math.sin(a);
        var shape = [[0, -1.0], [0.62, 0.8], [0, 0.42], [-0.62, 0.8]];
        var pts = [];
        for (var i = 0; i < shape.size(); i++) {
            var px = shape[i][0] * r;
            var py = shape[i][1] * r;
            pts.add([x + px * c - py * s, y + px * s + py * c]);
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
    }

    // y (and x) are given for a 454 px screen; callers passing cx pass the real centre, which is the same there
    private function text(dc, x, y, font, str, color) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y * _s, font, str, CENTER);
    }

    private function header(dc, height) as Void {
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, dc.getWidth(), height * _s);
    }

    // Dark text on a box in the wind-strength colour, readable on white.
    private function chip(dc, x, y, font, str as String, color) as Void {
        var w = dc.getTextWidthInPixels(str, font) + 20 * _s;
        if (w < 58 * _s) { w = 58 * _s; }
        var h = 38 * _s;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x - w / 2, y * _s - h / 2, w, h, 10 * _s);
        text(dc, x, y, font, str, Graphics.COLOR_BLACK);
    }

    // ---------------------------------------------------------------- helpers

    // time at the spot, not on the watch
    private function infoAt(i as Number) {
        return Gregorian.utcInfo(new Time.Moment(_d["t0"] + i * 3600 + _d["off"]), Time.FORMAT_SHORT);
    }

    private function hourOf(i as Number) as Number {
        return infoAt(i).hour;
    }

    private function dayHour(i as Number) as String {
        var t = infoAt(i);
        return T.day(t.day_of_week - 1) + " " + t.hour.format("%02d");
    }

    private function beaufort(kn) as String {
        if (kn == null) { return "--"; }
        var limits = [1, 4, 7, 11, 17, 22, 28, 34, 41, 48, 56, 64];
        var v = (kn + 0.5).toNumber();
        for (var i = 0; i < limits.size(); i++) {
            if (v < limits[i]) { return i.toString(); }
        }
        return "12";
    }
}
