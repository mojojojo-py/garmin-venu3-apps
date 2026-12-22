import Toybox.Application;
import Toybox.Lang;

// The spot shown in the glance: the chosen favorite, otherwise the last known position,
// and the first favorite as long as no position is known.
(:glance)
module GlanceSpot {
    function get() {
        var favs = Application.Storage.getValue("favs") as Array<Dictionary> or Null;
        var name = Application.Storage.getValue("glance");
        if (favs != null && name != null) {
            for (var i = 0; i < favs.size(); i++) {
                if (favs[i]["name"].equals(name)) { return favs[i]; }
            }
        }
        var here = position();
        if (here != null) { return here; }
        return favs == null || favs.size() == 0 ? null : favs[0];
    }

    function position() {
        var p = Place.get();
        if (p == null) { return null; }
        var area = Area.find(p["lat"], p["lon"]);
        return {"name" => area == null ? T.s(:here) : area, "lat" => p["lat"], "lon" => p["lon"], "gps" => true};
    }
}
