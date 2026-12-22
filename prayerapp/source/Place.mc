import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Weather;

// The location used for the times, kept in Storage as {"lat", "lon", "at", "name"}.
(:background, :glance)
module Place {
    function get() {
        return Application.Storage.getValue("loc");
    }

    function save(lat, lon, at, name) as Void {
        Application.Storage.setValue("loc", {"lat" => lat.toFloat(), "lon" => lon.toFloat(), "at" => at, "name" => name});
    }

    // Takes a newer position when it is more than `deg` degrees away from the stored one.
    function offer(pos, at, name, deg) as Boolean {
        if (pos == null || at == null) { return false; }
        var p = pos.toDegrees();
        if (p[0] > 89 || p[0] < -89 || p[1] > 179.9 || p[1] < -179.9 || (p[0] == 0 && p[1] == 0)) { return false; }
        var old = get();
        if (old != null) {
            if (at <= old["at"]) { return false; }
            var a = p[0] - old["lat"];
            var b = p[1] - old["lon"];
            if (a * a + b * b < deg * deg) { return false; }
        }
        save(p[0], p[1], at, name);
        return true;
    }

    // The watch's weather data carries the phone's location, so travel is noticed without GPS.
    function fromWeather() as Boolean {
        var c = Weather.getCurrentConditions();
        if (c == null || c.observationTime == null) { return false; }
        return offer(c.observationLocationPosition, c.observationTime.value(), c.observationLocationName, 0.3);
    }
}

// Last position known to the watch, for example from a recent run. App only.
module LastFix {
    function use() as Void {
        var i = Position.getInfo();
        if (i.accuracy != null && i.accuracy > Position.QUALITY_NOT_AVAILABLE && i.when != null) {
            Place.offer(i.position, i.when.value(), null, 0.02);
        }
    }
}
