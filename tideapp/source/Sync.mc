import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Reads the online spot list. One spot per line:
//   Name                 -> coordinates looked up by name
//   Name | lat, lon      -> coordinates taken as written
// Empty lines and lines starting with # are skipped.
module SpotList {

    function trim(s as String) as String {
        var chars = s.toCharArray();
        var a = 0;
        var b = chars.size();
        while (a < b && isBlank(chars[a])) { a++; }
        while (b > a && isBlank(chars[b - 1])) { b--; }
        return s.substring(a, b) as String;
    }

    function isBlank(c as Char) as Boolean {
        var n = c.toNumber();
        return n <= 32 || n == 160 || n == 0xFEFF;
    }

    // Returns [{"name", "lat", "lon"}]; lat is null when the name has to be looked up,
    // and "bad" is set when coordinates were given but cannot be used.
    function parse(text as String) as Array {
        var out = [];
        var rest = text;
        while (rest.length() > 0) {
            var nl = rest.find("\n");
            var line = nl == null ? rest : rest.substring(0, nl);
            rest = nl == null ? "" : rest.substring(nl + 1, rest.length());
            line = trim(line);
            if (line.length() == 0 || line.substring(0, 1).equals("#")) { continue; }
            var spot = {"name" => line, "lat" => null, "lon" => null};
            var bar = line.find("|");
            if (bar != null) {
                spot["name"] = trim(line.substring(0, bar));
                var pos = line.substring(bar + 1, line.length());
                var comma = pos.find(",");
                var lat = comma == null ? null : trim(pos.substring(0, comma)).toFloat();
                var lon = comma == null ? null : trim(pos.substring(comma + 1, pos.length())).toFloat();
                if (lat == null || lon == null || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
                    spot["bad"] = true;
                } else {
                    spot["lat"] = lat;
                    spot["lon"] = lon;
                }
            }
            if (spot["name"].length() > 0 && Favorites.indexOf(out, spot["name"]) < 0) {
                out.add(spot);
            }
        }
        return out;
    }
}

// Downloads the list, looks up missing coordinates one by one, then saves everything at once,
// so a lost connection never leaves a half-updated list.
class SyncView extends WatchUi.View {
    private var _menu;
    private var _spots as Array = [];
    private var _next as Number = 0;
    private var _old as Array;
    private var _failed as Array = [];
    private var _title as String;
    private var _detail as String = "";
    private var _started as Boolean = false;

    function initialize(menu) {
        View.initialize();
        _menu = menu;
        _old = Favorites.all();
        _title = T.s(:loading);
    }

    function onShow() as Void {
        if (_started) { return; }
        _started = true;
        Communications.makeWebRequest(WatchUi.loadResource(Rez.Strings.ListUrl) as String, null, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN
        }, method(:onList));
    }

    function onList(code as Number, data as Dictionary or String or Null) as Void {
        if (code != 200 || !(data instanceof String)) {
            show(Net.errorText(code), T.s(:listKept));
            return;
        }
        _spots = SpotList.parse(data);
        if (_spots.size() == 0) {
            show(T.s(:listEmpty), T.s(:listKept));
            return;
        }
        resolve();
    }

    private function resolve() as Void {
        while (_next < _spots.size()) {
            var s = _spots[_next];
            if (s["bad"] == null && s["lat"] == null) {
                var i = Favorites.indexOf(_old, s["name"]);
                if (i < 0) {
                    show(T.s(:searching), s["name"]);
                    Communications.makeWebRequest("https://geocoding-api.open-meteo.com/v1/search",
                        {"name" => s["name"], "count" => "1", "language" => "en", "format" => "json"},
                        {:method => Communications.HTTP_REQUEST_METHOD_GET,
                         :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
                        method(:onPlace));
                    return;
                }
                s["lat"] = _old[i]["lat"];
                s["lon"] = _old[i]["lon"];
            }
            _next++;
        }
        finish();
    }

    function onPlace(code as Number, data as Dictionary or String or Null) as Void {
        if (code != 200) {
            show(Net.errorText(code), T.s(:listKept));
            return;
        }
        if (data instanceof Dictionary && data["results"] != null) {
            var r = (data["results"] as Array)[0];
            _spots[_next]["lat"] = r["latitude"];
            _spots[_next]["lon"] = r["longitude"];
        }
        _next++;
        resolve();
    }

    private function finish() as Void {
        var good = [];
        for (var i = 0; i < _spots.size(); i++) {
            var s = _spots[i];
            if (s["lat"] != null) {
                good.add(s);
            } else {
                _failed.add(s["name"]);
                // keep a spot that is already on the watch when its line has a typo
                var o = Favorites.indexOf(_old, s["name"]);
                if (o >= 0) { good.add(_old[o]); }
            }
        }
        if (good.size() == 0) {
            show(T.s(:listEmpty), T.s(:listKept));
            return;
        }
        Favorites.applyList(good);
        _menu.rebuild();
        var detail = "";
        for (var i = 0; i < _failed.size() && i < 3; i++) {
            detail += (i == 0 ? T.s(:notFound) + ":\n" : "\n") + _failed[i];
        }
        show(Favorites.all().size() + " " + T.s(:spots), detail.length() > 0 ? detail : T.s(:listDone));
    }

    private function show(title as String, detail as String) as Void {
        _title = title;
        _detail = detail;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var cx = dc.getWidth() / 2;
        var h = dc.getHeight();
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, dc.getWidth(), h * 0.26);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.16, Graphics.FONT_TINY, T.s(:sync), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.42, Graphics.FONT_SMALL, _title, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.65, Graphics.FONT_XTINY, _detail, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
