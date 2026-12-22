import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// Settings, opened from the end of the options: current position, the saved spots, "add",
// "update list" and "language".
class SpotMenu extends RedMenu {

    function initialize() {
        RedMenu.initialize(T.s(:settings));
        fill();
    }

    // Reloads every row from storage.
    function rebuild() as Void {
        while (getItem(0) != null) { deleteItem(0); }
        fill();
    }

    private function fill() as Void {
        addRow(T.s(:here), T.s(:hereSub), :gps);
        var favs = Favorites.all();
        for (var i = 0; i < favs.size(); i++) {
            addRow(favs[i]["name"], null, favs[i]["name"]);
        }
        addFooter();
    }

    // "Add", "update list" and "language" always stay below the spots.
    private function addFooter() as Void {
        addRow(T.s(:add), T.s(:addSub), :add);
        addRow(T.s(:sync), T.s(:syncSub), :sync);
        addRow(T.s(:language), T.s(:langName), :lang);
    }

    function relabel() as Void {
        setTitle(new MenuTitle(T.s(:settings)));
        (getItem(findItemById(:gps)) as RedItem).setTexts(T.s(:here), T.s(:hereSub));
        (getItem(findItemById(:add)) as RedItem).setTexts(T.s(:add), T.s(:addSub));
        (getItem(findItemById(:sync)) as RedItem).setTexts(T.s(:sync), T.s(:syncSub));
        (getItem(findItemById(:lang)) as RedItem).setTexts(T.s(:language), T.s(:langName));
        WatchUi.requestUpdate();
    }

    function addSpot(spot as Dictionary) as Void {
        deleteItem(findItemById(:lang));
        deleteItem(findItemById(:sync));
        deleteItem(findItemById(:add));
        addRow(spot["name"], null, spot["name"]);
        addFooter();
    }
}

class SpotMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu;
    private var _view;

    function initialize(menu, view) {
        Menu2InputDelegate.initialize();
        _menu = menu;
        _view = view;
    }

    function onSelect(item) as Void {
        var id = item.getId();
        if (id == :add) {
            var entry = new EntryView(_menu, null, null);
            WatchUi.pushView(entry, new WatchUi.BehaviorDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        if (id == :sync) {
            WatchUi.pushView(new SyncView(_menu), new WatchUi.BehaviorDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        if (id == :lang) {
            T.toggle();
            _menu.relabel();
            return;
        }
        var spot = null;
        if (id != :gps) {
            var favs = Favorites.all();
            var i = Favorites.indexOf(favs, id);
            if (i < 0) { return; }
            spot = favs[i];
        }
        StartSpot.set(spot);
        _view.open(spot);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// Hosts the text picker. The picker closes itself after input, so this view sits
// underneath, waits for the text, then either searches for the place or, when it was
// given coordinates, saves them under the entered name.
class EntryView extends WatchUi.View {
    private var _menu;
    private var _lat;
    private var _lon;
    private var _asked as Boolean = false;
    private var _text = null;
    private var _msg as String = "";
    private var _timer;

    function initialize(menu, lat, lon) {
        View.initialize();
        _menu = menu;
        _lat = lat;
        _lon = lon;
        _timer = new Timer.Timer();
    }

    function setText(t as String) as Void {
        _text = t;
    }

    function onShow() as Void {
        // changing the view stack from inside onShow is unsafe, so defer it
        _timer.start(method(:step), 100, false);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function step() as Void {
        if (!_asked) {
            _asked = true;
            WatchUi.pushView(new WatchUi.TextPicker(""), new EntryDelegate(self), WatchUi.SLIDE_UP);
        } else if (_text == null || _text.length() == 0) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        } else if (_lat != null) {
            Favorites.add(_text, _lat, _lon);
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        } else {
            _msg = T.s(:searching);
            WatchUi.requestUpdate();
            Communications.makeWebRequest("https://geocoding-api.open-meteo.com/v1/search",
                {"name" => _text, "count" => "8", "language" => "en", "format" => "json"},
                {:method => Communications.HTTP_REQUEST_METHOD_GET,
                 :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
                method(:onPlaces));
        }
    }

    function onPlaces(code as Number, data as Dictionary or String or Null) as Void {
        if (code != 200) {
            _msg = Net.errorText(code);
        } else if (!(data instanceof Dictionary) || data["results"] == null) {
            _msg = T.s(:notFound);
        } else {
            var results = data["results"] as Array;
            var m = new RedMenu(T.s(:pick));
            for (var i = 0; i < results.size(); i++) {
                var r = results[i];
                var sub = r["admin1"] != null ? r["admin1"] : "";
                if (r["country_code"] != null) {
                    sub += (sub.length() > 0 ? ", " : "") + r["country_code"];
                }
                m.addRow(r["name"], sub, i);
            }
            WatchUi.switchToView(m, new PlaceDelegate(_menu, results), WatchUi.SLIDE_LEFT);
            return;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_SMALL, _msg,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class EntryDelegate extends WatchUi.TextPickerDelegate {
    private var _host;

    function initialize(host) {
        TextPickerDelegate.initialize();
        _host = host;
    }

    function onTextEntered(text as String, changed as Boolean) as Boolean {
        _host.setText(text);
        return true;
    }
}

class PlaceDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu;
    private var _results as Array;

    function initialize(menu, results as Array) {
        Menu2InputDelegate.initialize();
        _menu = menu;
        _results = results;
    }

    function onSelect(item) as Void {
        var r = _results[item.getId() as Number];
        _menu.addSpot(Favorites.add(r["name"], r["latitude"], r["longitude"]));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// Options for the open forecast: reload, units, save or delete, and the settings at the end.
class OptionsDelegate extends WatchUi.Menu2InputDelegate {
    private var _view;

    function initialize(view) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    function onSelect(item) as Void {
        var id = item.getId();
        if (id == :unit) {
            Units.next();
            (item as RedItem).setTexts(T.s(:unit), Units.name());
            WatchUi.requestUpdate();
        } else if (id == :widget) {
            Application.Storage.setValue("glance", _view.isFavorite ? _view.name : "@gps");
            (item as RedItem).setTexts(T.s(:widget), T.s(:active));
            WatchUi.requestUpdate();
        } else if (id == :reload) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.load();
        } else if (id == :save) {
            WatchUi.switchToView(new EntryView(null, _view.lat, _view.lon), new WatchUi.BehaviorDelegate(), WatchUi.SLIDE_LEFT);
        } else if (id == :delete) {
            Favorites.remove(_view.name);
            FixEdit.remove(_view.name);
            _view.open(StartSpot.get());
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :fix) {
            FixEdit.menu(_view);
        } else if (id == :about) {
            var about = new AboutView();
            WatchUi.pushView(about, new AboutDelegate(about), WatchUi.SLIDE_LEFT);
        } else if (id == :settings) {
            var menu = new SpotMenu();
            WatchUi.switchToView(menu, new SpotMenuDelegate(menu, _view), WatchUi.SLIDE_LEFT);
        }
    }
}

module Net {
    function errorText(code as Number) as String {
        if (code == Communications.BLE_CONNECTION_UNAVAILABLE) {
            return T.s(:noPhone);
        }
        return T.s(:failed) + " (" + code + ")";
    }
}

class ForecastDelegate extends WatchUi.BehaviorDelegate {
    private var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.turn(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.turn(-1);
        return true;
    }

    function onSelect() as Boolean {
        return onMenu();
    }

    function onMenu() as Boolean {
        var m = new RedMenu(T.s(:options));
        m.addRow(T.s(:reload), null, :reload);
        m.addRow(T.s(:unit), Units.name(), :unit);
        if (_view.isFavorite || _view.lat != null) {
            var shown = GlanceSpot.get();
            m.addRow(T.s(:widget), shown != null && (shown["gps"] == true) == !_view.isFavorite && shown["name"].equals(_view.name) ? T.s(:active) : null, :widget);
        }
        if (_view.lat != null) { m.addRow(T.s(:fix), T.s(:fixSub), :fix); }
        if (_view.isFavorite) {
            m.addRow(T.s(:delete), null, :delete);
        } else if (_view.lat != null) {
            m.addRow(T.s(:save), null, :save);
        }
        m.addRow(T.s(:settings), null, :settings);
        m.addRow(T.s(:about), T.s(:aboutSub), :about);
        WatchUi.pushView(m, new OptionsDelegate(_view), WatchUi.SLIDE_UP);
        return true;
    }
}
