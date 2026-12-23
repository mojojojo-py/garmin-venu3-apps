import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The user's own corrections per place, to match a local tide table. Kept in Storage as
// {name or "@gps": [minutes for high water, minutes for low water, centimetres, lat, lon]}.
(:glance)
module Fix {
    function get(spot) as Array {
        var all = Application.Storage.getValue("fix") as Dictionary or Null;
        if (all != null && spot != null && spot["lat"] != null) {
            var gps = spot["gps"] == true;
            var own = all[gps ? "@gps" : spot["name"]] as Array or Null;
            if (own != null && (!gps || near(own, spot, 0.2))) { return own; }
            // the current position borrows from a corrected spot in the same area,
            // a spot from one at the same place
            var keys = all.keys();
            for (var i = 0; i < keys.size(); i++) {
                var f = all[keys[i]] as Array;
                if (near(f, spot, gps ? 0.2 : 0.02)) { return f; }
            }
        }
        return [0, 0, 0];
    }

    function near(f as Array, spot, deg) as Boolean {
        return (f[3] - spot["lat"]).abs() <= deg && (f[4] - spot["lon"]).abs() <= deg;
    }
}

// Changing the corrections. App only.
module FixEdit {
    const STEP = [5, 5, 5];
    const MAX = [90, 90, 300];
    const LABELS = [:high, :low, :height];

    function change(spot, i as Number, dir as Number) as Void {
        var old = Fix.get(spot);
        var f = [old[0], old[1], old[2], spot["lat"], spot["lon"]];
        var v = f[i] + dir * STEP[i];
        if (v.abs() <= MAX[i]) { f[i] = v; }
        var all = Application.Storage.getValue("fix") as Dictionary or Null;
        if (all == null) { all = {}; }
        all.put(spot["gps"] == true ? "@gps" : spot["name"], f);
        Application.Storage.setValue("fix", all);
    }

    function remove(name) as Void {
        var all = Application.Storage.getValue("fix") as Dictionary or Null;
        if (all != null && all.hasKey(name)) {
            all.remove(name);
            Application.Storage.setValue("fix", all);
        }
    }

    // "+25 min" or "+0.70 m"
    function text(f as Array, i as Number) as String {
        if (i == 2) { return Units.height(f[2] / 100.0) + " " + Units.name(); }
        return (f[i] > 0 ? "+" : "") + f[i] + " min";
    }

    function menu(view) as Void {
        var f = Fix.get(view.spot());
        var m = new RedMenu(T.s(:fix));
        for (var i = 0; i < 3; i++) { m.addRow(T.s(LABELS[i]), text(f, i), i); }
        WatchUi.pushView(m, new FixMenuDelegate(view), WatchUi.SLIDE_LEFT);
    }
}

class FixMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _view;

    function initialize(view) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    function onSelect(item) as Void {
        WatchUi.pushView(new FixView(_view, item.getId() as Number), new FixDelegate(_view, item), WatchUi.SLIDE_LEFT);
    }
}

// Tap the upper half for more, the lower half for less. Shows the next high or low as it becomes.
class FixView extends WatchUi.View {
    private var _view;
    private var _i as Number;

    function initialize(view, i as Number) {
        View.initialize();
        _view = view;
        _i = i;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Colors.DIM, Colors.BG);
        dc.clear();
        dc.drawText(w / 2, w * 0.31, Graphics.FONT_XTINY, _view.preview(_i), just);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, w * 0.42, Graphics.FONT_SMALL, T.s(FixEdit.LABELS[_i]), just);
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, w * 0.56, Graphics.FONT_MEDIUM, FixEdit.text(Fix.get(_view.spot()), _i), just);
        dc.setPenWidth(6);
        dc.drawLine(w / 2 - 18, w * 0.15, w / 2 + 18, w * 0.15);
        dc.drawLine(w / 2, w * 0.15 - 18, w / 2, w * 0.15 + 18);
        dc.drawLine(w / 2 - 18, w * 0.85, w / 2 + 18, w * 0.85);
    }
}

class FixDelegate extends WatchUi.BehaviorDelegate {
    private var _view;
    private var _item;

    function initialize(view, item) {
        BehaviorDelegate.initialize();
        _view = view;
        _item = item;
    }

    function step(dir as Number) as Boolean {
        var i = _item.getId() as Number;
        FixEdit.change(_view.spot(), i, dir);
        _view.refix();
        (_item as RedItem).setTexts(T.s(FixEdit.LABELS[i]), FixEdit.text(Fix.get(_view.spot()), i));
        WatchUi.requestUpdate();
        return true;
    }

    function onTap(e as WatchUi.ClickEvent) as Boolean {
        return step(e.getCoordinates()[1] < 227 ? 1 : -1);
    }

    // Watches with five buttons: UP and DOWN.
    function onKey(e as WatchUi.KeyEvent) as Boolean {
        if (e.getKey() == WatchUi.KEY_UP) { return step(1); }
        if (e.getKey() == WatchUi.KEY_DOWN) { return step(-1); }
        return false;
    }
}
