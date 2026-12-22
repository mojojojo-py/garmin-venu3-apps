import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Weather;

// The last known position, kept in Storage as {"lat", "lon", "at", "gps"}; "gps" is false
// when it is the phone's location.
(:glance)
module Place {
    const RECENT = 1800;   // seconds a GPS fix goes before the phone's location

    function get() {
        return Application.Storage.getValue("loc");
    }

    function save(lat, lon, at, gps as Boolean) as Void {
        Application.Storage.setValue("loc", {"lat" => lat.toFloat(), "lon" => lon.toFloat(), "at" => at, "gps" => gps});
    }

    // Takes a position when it is newer than the stored one.
    function offer(pos, at, gps as Boolean) as Void {
        if (pos == null || at == null) { return; }
        var p = pos.toDegrees();
        if (p[0].abs() > 89 || p[1].abs() > 179.9 || (p[0] == 0 && p[1] == 0)) { return; }
        var old = get();
        if (old == null || at > old["at"]) { save(p[0], p[1], at, gps); }
    }

    // The phone's location, which reaches the watch with the weather data. It works indoors
    // and is used unless there is a recent GPS fix.
    function fromPhone() as Void {
        var old = get();
        if (old != null && old["gps"] == true && Time.now().value() - old["at"] <= RECENT) { return; }
        var c = Weather.getCurrentConditions();
        if (c != null && c.observationTime != null) {
            offer(c.observationLocationPosition, c.observationTime.value(), false);
        }
    }
}

// Last position known to the watch, for example from a recent run. App only.
module LastFix {
    function use() as Void {
        var i = Position.getInfo();
        if (i.accuracy != null && i.accuracy > Position.QUALITY_NOT_AVAILABLE && i.when != null) {
            Place.offer(i.position, i.when.value(), true);
        }
    }
}
