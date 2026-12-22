import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// The spot the app opens with: the last one viewed, else the one in the glance.
// null stands for the current position.
module StartSpot {
    function get() {
        var last = Application.Storage.getValue("last");
        if (last != null && last.equals("")) { return null; }
        var favs = Favorites.all();
        var i = last == null ? -1 : Favorites.indexOf(favs, last);
        if (i >= 0) { return favs[i]; }
        // without a chosen spot the current position comes first, even before it is known
        i = Favorites.indexOf(favs, Application.Storage.getValue("glance"));
        return i >= 0 ? favs[i] : null;
    }

    function set(spot) as Void {
        Application.Storage.setValue("last", spot == null ? "" : spot["name"]);
    }
}

// Saved spots, kept in Storage as [{"name", "lat", "lon"}, ...].
module Favorites {

    function all() as Array {
        var v = Application.Storage.getValue("favs");
        return v instanceof Array ? v : [];
    }

    // Applies favorites.json once per file version:
    // its spots come first and in its order, names listed in "removed" are dropped, and
    // spots added on the watch are kept at the end.
    function mergeBundled() as Void {
        var res = WatchUi.loadResource(Rez.JsonData.Favorites) as Dictionary;
        var version = res["version"];
        if (version.equals(Application.Storage.getValue("favVersion"))) {
            return;
        }
        var list = [];
        var spots = res["spots"] as Array;
        for (var i = 0; i < spots.size(); i++) {
            var s = spots[i];
            list.add({"name" => s["name"], "lat" => s["lat"].toFloat(), "lon" => s["lon"].toFloat()});
        }
        var removed = res["removed"] as Array;
        var old = all();
        for (var i = 0; i < old.size(); i++) {
            var name = old[i]["name"];
            if (removed.indexOf(name) >= 0) {
                Application.Storage.deleteValue("fc:" + name);
            } else if (indexOf(list, name) < 0) {
                list.add(old[i]);
            }
        }
        Application.Storage.setValue("favs", list);
        Application.Storage.setValue("favVersion", version);
    }

    // Makes the online list the source: its spots first and in its order. Spots that came from
    // an earlier list and are gone now are dropped; spots added on the watch stay at the end.
    function applyList(spots as Array) as Void {
        var old = all();
        var synced = Application.Storage.getValue("synced") == true;
        var shipped = synced ? [] : (WatchUi.loadResource(Rez.JsonData.Favorites) as Dictionary)["spots"] as Array;
        var list = [];
        for (var i = 0; i < spots.size(); i++) {
            var s = spots[i];
            var spot = {"name" => s["name"], "lat" => s["lat"].toFloat(), "lon" => s["lon"].toFloat(), "src" => "list"};
            var o = indexOf(old, spot["name"]);
            if (o >= 0 && (old[o]["lat"] != spot["lat"] || old[o]["lon"] != spot["lon"])) {
                Application.Storage.deleteValue("fc:" + spot["name"]);
            }
            list.add(spot);
        }
        for (var i = 0; i < old.size(); i++) {
            var name = old[i]["name"];
            if (indexOf(list, name) >= 0) { continue; }
            if (old[i]["src"] != null || indexOf(shipped, name) >= 0) {
                Application.Storage.deleteValue("fc:" + name);
            } else {
                list.add(old[i]);
            }
        }
        Application.Storage.setValue("favs", list);
        Application.Storage.setValue("synced", true);
    }

    function indexOf(list as Array, name) as Number {
        for (var i = 0; i < list.size(); i++) {
            if (list[i]["name"].equals(name)) { return i; }
        }
        return -1;
    }

    // Returns the stored spot; a duplicate name gets a number appended.
    function add(name as String, lat, lon) as Dictionary {
        var list = all();
        var unique = name;
        var n = 2;
        while (indexOf(list, unique) >= 0) {
            unique = name + " " + n;
            n++;
        }
        var spot = {"name" => unique, "lat" => lat.toFloat(), "lon" => lon.toFloat()};
        list.add(spot);
        Application.Storage.setValue("favs", list);
        return spot;
    }

    function remove(name) as Void {
        var list = all();
        var i = indexOf(list, name);
        if (i >= 0) {
            list.remove(list[i]);
            Application.Storage.setValue("favs", list);
            Application.Storage.deleteValue("fc:" + name);
        }
    }
}
