import Toybox.Application;
import Toybox.Lang;

// The spot shown in the glance: the chosen one, or the first favorite.
(:glance)
module GlanceSpot {
    function get() {
        var favs = Application.Storage.getValue("favs") as Array<Dictionary> or Null;
        if (favs == null || favs.size() == 0) { return null; }
        var name = Application.Storage.getValue("glance");
        for (var i = 0; i < favs.size(); i++) {
            if (favs[i]["name"].equals(name)) { return favs[i]; }
        }
        return favs[0];
    }
}
