import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Menu2 look-alike with a red header on white.
class RedMenu extends WatchUi.CustomMenu {

    function initialize(title as String) {
        CustomMenu.initialize(96, Colors.BG, {:title => new MenuTitle(title), :titleItemHeight => 110});
    }

    function addRow(label as String, sub, id) as Void {
        addItem(new RedItem(label, sub, id));
    }
}

class MenuTitle extends WatchUi.Drawable {
    private var _text as String;

    function initialize(text as String) {
        Drawable.initialize({});
        _text = text;
    }

    function draw(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Colors.HEADER);
        dc.clear();
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * 0.64, Graphics.FONT_SMALL, _text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class RedItem extends WatchUi.CustomMenuItem {
    private var _label as String;
    private var _sub;

    function initialize(label as String, sub, id) {
        CustomMenuItem.initialize(id, {});
        _label = label;
        _sub = sub;
    }

    function setTexts(label as String, sub) as Void {
        _label = label;
        _sub = sub;
    }

    function draw(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var hasSub = _sub != null && _sub.length() > 0;
        if (Buttons.five()) {
            // the watch's own mark of the chosen row is dark or missing, so the row is painted here
            dc.setColor(isFocused() ? Colors.FOCUS : Colors.BG, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(0, 0, w, h);
        }
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, hasSub ? h * 0.36 : h * 0.5, Graphics.FONT_SMALL, Draw.fit(dc, _label, Graphics.FONT_SMALL, w * 0.84), just);
        if (hasSub) {
            dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.75, Graphics.FONT_XTINY, Draw.fit(dc, _sub, Graphics.FONT_XTINY, w * 0.8), just);
        }
        dc.setColor(Colors.LINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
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

(:glance)
module Draw {
    // Shortens the text until it fits the given pixel width.
    function fit(dc, str as String, font, width) as String {
        if (dc.getTextWidthInPixels(str, font) <= width) { return str; }
        var n = str.length();
        while (n > 1 && dc.getTextWidthInPixels(str.substring(0, n) + "..", font) > width) { n--; }
        return str.substring(0, n) + "..";
    }
}
