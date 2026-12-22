import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// "Angin Favorit": wind forecast for saved spots. Forecast data: Open-Meteo.com (CC BY 4.0).
class WindApp extends Application.AppBase {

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
        return [new WindGlance()];
    }
}

// Wind speed units. Data is always requested in knots.
(:glance)
module Units {
    const NAMES = ["kn", "km/h", "m/s"];
    const FACTORS = [1.0, 1.852, 0.514444];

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

    function speed(kn) as String {
        return kn == null ? "--" : (kn * FACTORS[index()] + 0.5).toNumber().format("%d");
    }
}
