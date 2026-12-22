import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// "Pasang Surut": tide forecast for saved spots. Data: Open-Meteo.com marine model (CC BY 4.0).
// A model on an 8 km grid, not an official tide table.
class TideApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        Favorites.mergeBundled();
        var view = new ForecastView(StartSpot.get());
        return [view, new ForecastDelegate(view)];
    }

    (:glance)
    function getGlanceView() {
        return [new TideGlance()];
    }
}

// Height units. Data is always in metres.
(:glance)
module Units {
    const NAMES = ["m", "ft"];

    function index() as Number {
        var v = Application.Storage.getValue("unit");
        return v instanceof Number ? v : 0;
    }

    function next() as Void {
        Application.Storage.setValue("unit", (index() + 1) % NAMES.size());
    }

    function name() as String {
        return NAMES[index()];
    }

    // Signed height, for example "+0.85"
    function height(m) as String {
        if (m == null) { return "--"; }
        var v = index() == 1 ? m * 3.28084 : m;
        return (v >= 0 ? "+" : "") + (index() == 1 ? v.format("%.1f") : v.format("%.2f"));
    }
}

// Hourly sea level as {"t0", "off", "at", "h"}; "h" is null where there is no sea.
(:glance)
module Tide {
    // `context` comes back as the third argument of the callback; null leaves it out.
    function request(spot, cb, context) as Void {
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        if (context != null) { options.put(:context, context); }
        Communications.makeWebRequest("https://marine-api.open-meteo.com/v1/marine", {
            "latitude" => spot["lat"].format("%.4f"),
            "longitude" => spot["lon"].format("%.4f"),
            "hourly" => "sea_level_height_msl",
            "timeformat" => "unixtime",
            "timezone" => "auto",
            "forecast_days" => "4",
            "past_days" => "1"   // a correction may need the hours before midnight
        }, options, cb);
    }

    function key(spot) as String {
        return spot["gps"] == true ? "fc:@gps" : "fc:" + spot["name"];
    }

    // Saved data for the spot; for the current position only while it is still about the same place.
    function saved(spot) {
        var d = Application.Storage.getValue(key(spot)) as Dictionary or Null;
        if (d != null && spot["gps"] == true && (d["lat"] == null
                || (d["lat"] - spot["lat"]).abs() > 0.05 || (d["lon"] - spot["lon"]).abs() > 0.05)) { return null; }
        return d;
    }

    function pack(data as Dictionary, spot) as Dictionary {
        var h = data["hourly"] as Dictionary;
        var v = h["sea_level_height_msl"];
        return {"t0" => h["time"][0], "off" => data["utc_offset_seconds"], "at" => Time.now().value(),
                "lat" => spot["lat"], "lon" => spot["lon"],
                "h" => v == null || v[0] == null ? null : v};
    }

    // High and low waters with the user's correction: [time, height, isHigh, time in the data].
    function events(d, fix as Array) as Array {
        var ev = extremes(d);
        for (var i = 0; i < ev.size(); i++) {
            var e = ev[i];
            e.add(e[0]);
            e[0] += fix[e[2] ? 0 : 1] * 60;
            e[1] += fix[2] / 100.0;
            if (i > 0 && e[0] < ev[i - 1][0] + 600) { e[0] = ev[i - 1][0] + 600; }   // keep the order
        }
        return ev;
    }

    // Height at a moment, null outside the data. `ev` comes from events(); between two of them
    // the correction of the time changes gradually.
    function at(d, ev as Array, fix as Array, t) {
        var n = ev.size();
        if (n > 0) {
            var i = after(ev, t);
            if (i == 0 || i < 0) {
                var e = ev[i < 0 ? n - 1 : 0];
                t -= e[0] - e[3];
            } else {
                var a = ev[i - 1];
                var b = ev[i];
                t = a[3] + (t - a[0]).toFloat() / (b[0] - a[0]) * (b[3] - a[3]);
            }
        }
        var v = level(d, t);
        return v == null ? null : v + fix[2] / 100.0;
    }

    function level(d, t) {
        var x = (t - d["t0"]) / 3600.0;
        var i = x.toNumber();
        var h = d["h"];
        if (x < 0 || i + 1 >= h.size() || h[i] == null || h[i + 1] == null) { return null; }
        return h[i] + (h[i + 1] - h[i]) * (x - i);
    }

    // High and low waters as [time, height, isHigh], placed between the hours with a parabola.
    function extremes(d) as Array {
        var h = d["h"];
        var out = [];
        for (var i = 1; i + 1 < h.size(); i++) {
            var a = h[i - 1];
            var b = h[i];
            var c = h[i + 1];
            if (a == null || b == null || c == null) { break; }
            var high = b >= a && b > c;
            if (!high && !(b <= a && b < c)) { continue; }
            var bend = a - 2 * b + c;
            var shift = bend == 0 ? 0.0 : 0.5 * (a - c) / bend;
            var e = [d["t0"] + ((i + shift) * 3600).toNumber(), b - 0.25 * (a - c) * shift, high];
            // drop ripples of under 3 cm
            var n = out.size();
            if (n > 0 && (e[1] - out[n - 1][1]).abs() < 0.03) {
                out.remove(out[n - 1]);
                continue;
            }
            out.add(e);
        }
        return out;
    }

    // Index of the first event after t, or -1.
    function after(ev as Array, t) as Number {
        for (var i = 0; i < ev.size(); i++) {
            if (ev[i][0] > t) { return i; }
        }
        return -1;
    }

    // Local time at the spot, "21:40"
    function clock(d, t) as String {
        var i = Gregorian.utcInfo(new Time.Moment(t + d["off"]), Time.FORMAT_SHORT);
        return i.hour.format("%02d") + ":" + i.min.format("%02d");
    }
}

// Glance card: spot, whether the water rises or falls, and the next high or low.
(:glance)
class TideGlance extends WatchUi.GlanceView {
    private const MAX_AGE = 21600;

    private var _spot = null;
    private var _d = null;
    private var _asked as Boolean = false;
    private var _failed as Boolean = false;

    function initialize() {
        GlanceView.initialize();
        Place.fromPhone();
        _spot = GlanceSpot.get();
        if (_spot != null) { _d = Tide.saved(_spot); }
    }

    function onShow() as Void {
        if (_asked || _spot == null || (_d != null && Time.now().value() - _d["at"] < MAX_AGE)) { return; }
        _asked = true;
        Tide.request(_spot, method(:onData), null);
    }

    function onData(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 && data instanceof Dictionary && data["hourly"] != null) {
            _d = Tide.pack(data, _spot);
            Application.Storage.setValue(Tide.key(_spot), _d);
        } else {
            _failed = true;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var h = dc.getHeight();
        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        var font = Graphics.FONT_GLANCE;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (_spot == null) {
            dc.drawText(0, h * 0.5, font, T.s(:openApp), just);
            return;
        }
        dc.drawText(0, h * 0.2, font, Draw.fit(dc, _spot["name"], font, dc.getWidth() * 0.92), just);
        var now = Time.now().value();
        var fix = Fix.get(_spot);
        var ev = _d == null || _d["h"] == null ? [] : Tide.events(_d, fix);
        var level = ev.size() == 0 ? null : Tide.at(_d, ev, fix, now);
        var i = Tide.after(ev, now);
        if (i < 0 || level == null) {
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            var none = _d != null && _d["h"] == null;
            dc.drawText(0, h * 0.5, font, T.s(none ? :noSea : (_failed ? :failed : :loading)), just);
            return;
        }
        var e = ev[i];
        dc.setColor(0x5AC8FA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h * 0.5, font, T.s(e[2] ? :rising : :falling) + " " + Units.height(level) + " " + Units.name(), just);
        dc.setColor(0xCCCCCC, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h * 0.8, font, T.s(e[2] ? :high : :low) + " " + Tide.clock(_d, e[0]), just);
    }
}
