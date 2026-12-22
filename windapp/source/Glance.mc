import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// Everything here runs in the glance process too, which has only 64 KB of memory.

(:glance)
module Wind {
    const COMPASS = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                     "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"];

    function compass(deg) as String {
        return COMPASS[((deg + 11.25) / 22.5).toNumber() % 16];
    }

    // Colour for a wind speed in knots.
    function color(kn) as Number {
        if (kn == null || kn < 6) { return 0x8FA9C0; }
        if (kn < 11) { return 0x5AC8FA; }
        if (kn < 17) { return 0x4CD964; }
        if (kn < 22) { return 0xFFD60A; }
        if (kn < 28) { return 0xFF9F0A; }
        if (kn < 34) { return 0xFF453A; }
        return 0xD77BFF;
    }
}

// Card in the watch's glance list: spot name, then wind, direction and gusts for this hour.
(:glance)
class WindGlance extends WatchUi.GlanceView {
    private const MAX_AGE = 1800;   // seconds before the forecast is downloaded again

    private var _spot = null;
    private var _d = null;
    private var _asked as Boolean = false;
    private var _failed as Boolean = false;

    function initialize() {
        GlanceView.initialize();
        _spot = GlanceSpot.get();
        if (_spot == null) { return; }
        // newest of: what the app saved for this spot, and what the glance saved itself
        _d = Application.Storage.getValue("fc:" + _spot["name"]) as Dictionary or Null;
        var own = Application.Storage.getValue("gl") as Dictionary or Null;
        if (own != null && own["name"].equals(_spot["name"]) && own["lat"] == _spot["lat"] && own["lon"] == _spot["lon"]
                && (_d == null || own["at"] > _d["at"])) {
            _d = own;
        }
    }

    function onShow() as Void {
        if (_asked || _spot == null) { return; }
        if (_d != null && Time.now().value() - _d["at"] < MAX_AGE) { return; }
        _asked = true;
        Communications.makeWebRequest("https://api.open-meteo.com/v1/forecast", {
            "latitude" => _spot["lat"].format("%.4f"),
            "longitude" => _spot["lon"].format("%.4f"),
            "hourly" => "wind_speed_10m,wind_gusts_10m,wind_direction_10m",
            "wind_speed_unit" => "kn",
            "timeformat" => "unixtime",
            "forecast_hours" => "24"
        }, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, method(:onData));
    }

    function onData(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 && data instanceof Dictionary && data["hourly"] != null) {
            var h = data["hourly"] as Dictionary;
            _d = {"name" => _spot["name"], "lat" => _spot["lat"], "lon" => _spot["lon"],
                  "at" => Time.now().value(), "t0" => h["time"][0],
                  "ws" => h["wind_speed_10m"], "wg" => h["wind_gusts_10m"], "wd" => h["wind_direction_10m"]};
            Application.Storage.setValue("gl", _d);
        } else {
            _failed = true;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var h = dc.getHeight();
        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (_spot == null) {
            dc.drawText(0, h * 0.5, Graphics.FONT_GLANCE, T.s(:openApp), just);
            return;
        }
        dc.drawText(0, h * 0.2, Graphics.FONT_GLANCE, Draw.fit(dc, _spot["name"], Graphics.FONT_GLANCE, dc.getWidth() * 0.92), just);

        var i = -1;
        if (_d != null) {
            i = (Time.now().value() - _d["t0"]) / 3600;
            if (i < 0) { i = 0; }
        }
        if (i < 0 || i >= _d["ws"].size() || _d["ws"][i] == null) {
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, h * 0.5, Graphics.FONT_GLANCE, _failed ? T.s(:failed) : T.s(:loading), just);
            return;
        }
        var ws = _d["ws"][i];
        var wd = _d["wd"][i];
        var speed = Units.speed(ws) + " " + Units.name() + " ";
        dc.setColor(Wind.color(ws), Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h * 0.5, Graphics.FONT_GLANCE_NUMBER, speed, just);
        var x = dc.getTextWidthInPixels(speed, Graphics.FONT_GLANCE_NUMBER);
        dc.setColor(0xCCCCCC, Graphics.COLOR_TRANSPARENT);
        if (wd != null) {
            dc.drawText(x, h * 0.5, Graphics.FONT_GLANCE, Wind.compass(wd), just);
        }
        dc.drawText(0, h * 0.8, Graphics.FONT_GLANCE, T.s(:gusts) + " " + Units.speed(_d["wg"][i]) + " " + Units.name(), just);
    }
}
