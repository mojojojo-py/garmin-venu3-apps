import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;

// The name of the area around the current position: a saved spot within about 3 km, else the
// last name looked up, kept in Storage as "area" {"name", "lat", "lon", "lang"}.
(:glance)
module Area {
    // null when it is not known yet
    function find(lat, lon) {
        var favs = Application.Storage.getValue("favs") as Array<Dictionary> or Null;
        if (favs != null) {
            for (var i = 0; i < favs.size(); i++) {
                if (near(favs[i], lat, lon, 0.03)) { return favs[i]["name"]; }
            }
        }
        var a = Application.Storage.getValue("area") as Dictionary or Null;
        return a != null && near(a, lat, lon, 0.02) ? a["name"] : null;
    }

    function near(a, lat, lon, deg) as Boolean {
        return (a["lat"] - lat).abs() <= deg && (a["lon"] - lon).abs() <= deg;
    }
}

// Looking the name up. App only.
module AreaLookup {
    // Asks when the name is missing or in the other language. The position is sent rounded
    // to about 1 km.
    function start(lat, lon, cb) as Void {
        var a = Application.Storage.getValue("area") as Dictionary or Null;
        var lang = language();
        if (Area.find(lat, lon) != null && (a == null || !Area.near(a, lat, lon, 0.02) || lang.equals(a["lang"]))) { return; }
        Communications.makeWebRequest("https://api-bdc.io/data/reverse-geocode-client", {
            "latitude" => lat.format("%.2f"),
            "longitude" => lon.format("%.2f"),
            "localityLanguage" => lang
        }, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            :context => {"lat" => lat, "lon" => lon, "lang" => lang}
        }, cb);
    }

    function language() as String {
        return T.isIndonesian() ? "id" : "en";
    }

    function store(code as Number, data, asked as Dictionary) as Void {
        if (code != 200 || !(data instanceof Dictionary)) { return; }
        var name = data["locality"];
        if (!(name instanceof String) || name.length() == 0) { name = data["city"]; }
        if (!(name instanceof String) || name.length() == 0) { return; }
        if (name.find("Kecamatan ") == 0) { name = name.substring(10, name.length()); }
        asked.put("name", name);
        Application.Storage.setValue("area", asked);
    }
}
