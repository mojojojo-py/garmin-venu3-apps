import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Weather;

// The last known position, used indoors and until GPS answers. Kept in Storage as
// {"lat", "lon", "at", "gps"}; "gps" is false when it is the phone's location.
module Here {
    const RECENT = 1800;   // seconds a GPS fix goes before the phone's location

    function get() {
        return Application.Storage.getValue("here");
    }

    function save(lat, lon, at, gps as Boolean) as Void {
        Application.Storage.setValue("here", {"lat" => lat.toFloat(), "lon" => lon.toFloat(), "at" => at, "gps" => gps});
    }

    // About 2 km for 0.02 degrees.
    function near(a, lat, lon, deg) as Boolean {
        return (a["lat"] - lat).abs() <= deg && (a["lon"] - lon).abs() <= deg;
    }

    // Looks for a newer position without switching GPS on. The last fix (for example from a run)
    // counts while it is recent; otherwise the phone's location is used, which reaches the watch
    // with the weather data. This is what works indoors.
    function update() {
        var i = Position.getInfo();
        if (i.accuracy != null && i.accuracy > Position.QUALITY_NOT_AVAILABLE && i.when != null) {
            offer(i.position, i.when.value(), true);
        }
        var old = get();
        var c = Weather.getCurrentConditions();
        if (c != null && c.observationTime != null
                && (old == null || !old["gps"] || Time.now().value() - old["at"] > RECENT)) {
            offer(c.observationLocationPosition, c.observationTime.value(), false);
        }
        return get();
    }

    function offer(pos, at, gps as Boolean) as Void {
        if (pos == null || at == null) { return; }
        var p = pos.toDegrees();
        if (p[0].abs() > 89 || p[1].abs() > 179.9 || (p[0] == 0 && p[1] == 0)) { return; }
        var old = get();
        if (old == null || at > old["at"]) { save(p[0], p[1], at, gps); }
    }
}
