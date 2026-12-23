import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Menu rows on black under a green header.
class GreenMenu extends WatchUi.CustomMenu {
    function initialize(title as String) {
        CustomMenu.initialize(96, Colors.BG, {:title => new MenuTitle(title), :titleItemHeight => 110});
    }

    function addRow(label, sub, id) as Void { addItem(new MenuRow(label, sub, id)); }
}

class MenuTitle extends WatchUi.Drawable {
    var text as String;

    function initialize(t as String) {
        Drawable.initialize({});
        text = t;
    }

    function draw(dc as Graphics.Dc) as Void {
        dc.setColor(Colors.INK, Colors.PANEL);
        dc.clear();
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * 0.62, Graphics.FONT_SMALL, text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class MenuRow extends WatchUi.CustomMenuItem {
    var label;
    var sub;

    function initialize(l, s, id) {
        CustomMenuItem.initialize(id, {});
        label = l;
        sub = s;
    }

    function draw(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        if (Buttons.five()) {
            // the watch's own mark of the chosen row is dark or missing, so the row is painted here
            dc.setColor(isFocused() ? Colors.FOCUS : Colors.BG, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, 0, w, h);
        }
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, sub != null ? h * 0.34 : h * 0.5, Graphics.FONT_TINY, label, just);
        if (sub != null) {
            dc.setColor(Colors.NEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.74, Graphics.FONT_XTINY, sub, just);
        }
        dc.setColor(Colors.LINE, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(w * 0.15, h - 1, w * 0.85, h - 1);
    }
}

// Watches with UP and DOWN buttons move a mark through a menu; the others only have touch.
module Buttons {
    var _five = null;

    function five() as Boolean {
        if (_five == null) { _five = (System.getDeviceSettings().inputButtons & System.BUTTON_INPUT_DOWN) != 0; }
        return _five;
    }
}

class SettingsMenu extends GreenMenu {
    private const IDS = [:rem, :method, :asrRule, :adjust, :hijri, :location, :language];

    function initialize() {
        GreenMenu.initialize(T.s(:settings));
        for (var i = 0; i < IDS.size(); i++) { addRow(T.s(IDS[i]), value(IDS[i]), IDS[i]); }
    }

    function refresh() as Void {
        for (var i = 0; i < IDS.size(); i++) {
            var row = getItem(i) as MenuRow;
            row.label = T.s(IDS[i]);
            row.sub = value(IDS[i]);
        }
        WatchUi.requestUpdate();
    }

    static function methodName() as String {
        var loc = Place.get();
        var i = Prayer.method(loc["lat"], loc["lon"]);
        return (Prayer.get("method", 0) == 0 ? "Auto: " : "") + Prayer.METHODS[i][0];
    }

    private function value(id) {
        if (id == :rem) { return T.s([:rem0, :rem1, :rem2][Reminder.mode()]); }
        if (id == :method) { return methodName(); }
        if (id == :asrRule) { return T.s(Prayer.get("asr", 1) == 1 ? :asr1 : :asr2); }
        if (id == :hijri) {
            var h = Prayer.get("hij", 0);
            return T.hijri(Prayer.midnightOf(Time.now().value(), 0)) + (h == 0 ? "" : " (" + (h > 0 ? "+" : "") + h + ")");
        }
        if (id == :language) { return T.s(:langName); }
        if (id == :location) {
            var loc = Place.get();
            return loc["name"] != null ? loc["name"].toString() : loc["lat"].format("%.2f") + ", " + loc["lon"].format("%.2f");
        }
        return null;
    }
}

class SettingsDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu as SettingsMenu;
    private var _view as TimesView;

    function initialize(menu as SettingsMenu, view as TimesView) {
        Menu2InputDelegate.initialize();
        _menu = menu;
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :rem) {
            Application.Storage.setValue("rem", (Reminder.mode() + 1) % 3);
        } else if (id == :asrRule) {
            Application.Storage.setValue("asr", 3 - Prayer.get("asr", 1));
        } else if (id == :hijri) {
            WatchUi.pushView(new DateView(), new DateDelegate(_menu), WatchUi.SLIDE_LEFT);
            return;
        } else if (id == :language) {
            T.toggle();
        } else if (id == :location) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            _view.startGps();
            return;
        } else if (id == :method) {
            var m = new GreenMenu(T.s(:method));
            for (var i = 0; i < Prayer.METHODS.size(); i++) { m.addRow(Prayer.METHODS[i][0], null, i); }
            m.setFocus(Prayer.get("method", 0));
            WatchUi.pushView(m, new MethodDelegate(_menu), WatchUi.SLIDE_LEFT);
            return;
        } else if (id == :adjust) {
            var m = new GreenMenu(T.s(:adjust));
            for (var i = 0; i < 6; i++) { m.addRow(T.s(Prayer.KEYS[i]), Adjust.text(i), i); }
            WatchUi.pushView(m, new AdjustMenuDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        Reminder.schedule();
        _menu.refresh();
    }
}

class MethodDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu as SettingsMenu;

    function initialize(menu as SettingsMenu) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        Application.Storage.setValue("method", item.getId() as Number);
        Reminder.schedule();
        _menu.refresh();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// Minutes added to a calculated time, to match a mosque or another app.
module Adjust {
    function text(i as Number) as String {
        var v = Prayer.get("adj", [0, 0, 0, 0, 0, 0])[i];
        return (v > 0 ? "+" : "") + v + " min";
    }

    function change(i as Number, step as Number) as Void {
        var a = Prayer.get("adj", [0, 0, 0, 0, 0, 0]);
        var v = a[i] + step;
        if (v > 30 || v < -30) { return; }
        a[i] = v;
        Application.Storage.setValue("adj", a);
    }

    // + at the top and - at the bottom of the screen
    function drawSigns(dc) as Void {
        var w = dc.getWidth();
        dc.setColor(Colors.NEXT, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(w / 2 - 22, w * 0.16 - 3, 44, 6);
        dc.fillRectangle(w / 2 - 3, w * 0.16 - 22, 6, 44);
        dc.fillRectangle(w / 2 - 22, w * 0.84 - 3, 44, 6);
    }

    // 1 for a tap on the upper half of the screen, -1 for the lower half
    function direction(e as WatchUi.ClickEvent) as Number {
        return e.getCoordinates()[1] < System.getDeviceSettings().screenHeight / 2 ? 1 : -1;
    }
}

class AdjustMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var v = new AdjustView(item as MenuRow);
        WatchUi.pushView(v, new AdjustDelegate(item as MenuRow), WatchUi.SLIDE_LEFT);
    }
}

// Tap the upper half for +1 minute, the lower half for -1.
class AdjustView extends WatchUi.View {
    private var _row as MenuRow;

    function initialize(row as MenuRow) {
        View.initialize();
        _row = row;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var loc = Place.get();
        var i = _row.getId() as Number;
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        dc.drawText(w / 2, w * 0.38, Graphics.FONT_SMALL, _row.label + " " + T.clock(Prayer.day(Time.now().value(), 0, loc["lat"], loc["lon"])[i]), just);
        dc.setColor(Colors.NEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, w * 0.55, Graphics.FONT_MEDIUM, Adjust.text(i), just);
        Adjust.drawSigns(dc);
    }
}

class AdjustDelegate extends WatchUi.BehaviorDelegate {
    private var _row as MenuRow;

    function initialize(row as MenuRow) {
        BehaviorDelegate.initialize();
        _row = row;
    }

    function step(n as Number) as Boolean {
        Adjust.change(_row.getId() as Number, n);
        _row.sub = Adjust.text(_row.getId() as Number);
        Reminder.schedule();
        WatchUi.requestUpdate();
        return true;
    }

    function onTap(e as WatchUi.ClickEvent) as Boolean {
        return step(Adjust.direction(e));
    }

    // Watches with five buttons: UP and DOWN.
    function onKey(e as WatchUi.KeyEvent) as Boolean {
        if (e.getKey() == WatchUi.KEY_UP) { return step(1); }
        if (e.getKey() == WatchUi.KEY_DOWN) { return step(-1); }
        return false;
    }
}

// Moves the Hijri date by whole days, to follow the local announcement.
class DateView extends WatchUi.View {
    function initialize() { View.initialize(); }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var today = Prayer.midnightOf(Time.now().value(), 0);
        var h = Prayer.get("hij", 0);
        dc.setColor(Colors.DIM, Colors.BG);
        dc.clear();
        dc.drawText(w / 2, w * 0.32, Graphics.FONT_XTINY, T.gregorian(today, true), just);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, w * 0.45, Graphics.FONT_SMALL, T.hijri(today), just);
        dc.setColor(Colors.NEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, w * 0.61, Graphics.FONT_MEDIUM, (h > 0 ? "+" : "") + h + " " + T.s(:dayUnit), just);
        Adjust.drawSigns(dc);
    }
}

class DateDelegate extends WatchUi.BehaviorDelegate {
    private var _menu as SettingsMenu;

    function initialize(menu as SettingsMenu) {
        BehaviorDelegate.initialize();
        _menu = menu;
    }

    function step(n as Number) as Boolean {
        var h = Prayer.get("hij", 0) + n;
        if (h >= -3 && h <= 3) {
            Application.Storage.setValue("hij", h);
            Reminder.schedule();
            _menu.refresh();
        }
        return true;
    }

    function onTap(e as WatchUi.ClickEvent) as Boolean {
        return step(Adjust.direction(e));
    }

    // Watches with five buttons: UP and DOWN.
    function onKey(e as WatchUi.KeyEvent) as Boolean {
        if (e.getKey() == WatchUi.KEY_UP) { return step(1); }
        if (e.getKey() == WatchUi.KEY_DOWN) { return step(-1); }
        return false;
    }
}
