import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

module Icon {
    const NOW = 0xD9480F;   // orange: the water now, and rising of the sun and the moon

    // Triangle pointing up or down
    function arrow(dc, x, y, r, up as Boolean, color) as Void {
        var s = up ? 1 : -1;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x - r, y + r * 0.7 * s], [x + r, y + r * 0.7 * s], [x, y - r * 0.8 * s]]);
    }

    // White is the lit part; seen from the southern hemisphere the moon is upside down.
    function moon(dc, x, y, r, phase, north as Boolean) as Void {
        dc.setColor(0x8C8C8C, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r);
        var side = (phase < 180) == north ? 1 : -1;
        var edge = Sky.cos(phase);
        var pts = [];
        for (var a = -90; a <= 90; a += 15) { pts.add([x + side * r * Sky.cos(a), y + r * Sky.sin(a)]); }
        for (var a = 75; a >= -75; a -= 15) { pts.add([x + side * edge * r * Sky.cos(a), y + r * Sky.sin(a)]); }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(x, y, r);
    }
}

// How to read the pages, then the data sources.
class AboutView extends WatchUi.View {
    private const ROWS = 3;
    private const PAGES = 3;
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const EN = [["High", "Highest water,", "then it falls"],
                        ["Low", "Lowest water,", "then it rises"],
                        ["Orange dot", "Where the water", "is now"],
                        ["Height", "Above (+) or below (-)", "mean sea level"],
                        ["Full or new moon", "Tides are usually", "larger"],
                        ["Half moon", "Tides are usually", "smaller"]];
    private const ID = [["Pasang", "Air paling tinggi,", "lalu turun"],
                        ["Surut", "Air paling rendah,", "lalu naik"],
                        ["Titik oranye", "Posisi air", "sekarang"],
                        ["Tinggi", "+ di atas, - di bawah", "muka laut rata-rata"],
                        ["Purnama/bulan baru", "Pasang surut", "biasanya lebih besar"],
                        ["Bulan separuh", "Pasang surut", "biasanya lebih kecil"]];

    private var _page as Number = 0;

    function initialize() {
        View.initialize();
    }

    function turn(delta as Number) as Void {
        var p = _page + delta;
        if (p >= 0 && p < PAGES) {
            _page = p;
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        dc.setAntiAlias(true);
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, dc.getWidth(), 98);
        text(dc, 60, Graphics.FONT_TINY, T.s(:about), Graphics.COLOR_WHITE);
        if (_page == PAGES - 1) { drawInfo(dc); }
        else { for (var i = 0; i < ROWS; i++) { drawRow(dc, _page * ROWS + i, 152 + i * 94); } }
        for (var i = 0; i < PAGES; i++) {
            dc.setColor(i == _page ? Colors.HEADER : Colors.LINE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(227 + (i - (PAGES - 1) / 2.0) * 16, 432, 4);
        }
    }

    private function text(dc, y, font, str, color) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(227, y, font, str, CENTER);
    }

    private function drawRow(dc, i as Number, y) as Void {
        var x = 94;
        if (i == 0) { Icon.arrow(dc, x, y, 24, true, Colors.HEADER); }
        else if (i == 1) { Icon.arrow(dc, x, y, 24, false, Colors.HEADER); }
        else if (i == 2) {
            dc.setColor(Icon.NOW, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, 14);
        } else if (i == 3) {
            dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, Graphics.FONT_SMALL, "+/-", CENTER);
        } else if (i == 4) { Icon.moon(dc, x, y, 26, 180, true); }
        else { Icon.moon(dc, x, y, 26, 90, true); }
        var d = (T.isIndonesian() ? ID : EN)[i];
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(138, y - 28, Graphics.FONT_XTINY, d[0], LEFT);
        dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(138, y, Graphics.FONT_XTINY, d[1], LEFT);
        dc.drawText(138, y + 28, Graphics.FONT_XTINY, d[2], LEFT);
    }

    private function drawInfo(dc) as Void {
        // the arrows of the sun and moon page
        var rise = T.s(:rise);
        var set = T.s(:sets);
        var w = dc.getTextWidthInPixels(rise, Graphics.FONT_XTINY);
        var x = 227 - (w + dc.getTextWidthInPixels(set, Graphics.FONT_XTINY) + 76) / 2;
        Icon.arrow(dc, x + 8, 124, 8, true, Icon.NOW);
        Icon.arrow(dc, x + w + 58, 124, 8, false, Colors.HEADER);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + 24, 124, Graphics.FONT_XTINY, rise, LEFT);
        dc.drawText(x + w + 74, 124, Graphics.FONT_XTINY, set, LEFT);
        dc.setColor(Colors.LINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(80, 150, 374, 150);
        dc.drawLine(80, 326, 374, 326);
        text(dc, 174, Graphics.FONT_XTINY, T.s(:dataFrom), Colors.DIM);
        text(dc, 201, Graphics.FONT_XTINY, "Open-Meteo.com", Colors.INK);
        text(dc, 234, Graphics.FONT_XTINY, T.s(:placesFrom), Colors.DIM);
        text(dc, 261, Graphics.FONT_XTINY, "BigDataCloud", Colors.INK);
        text(dc, 300, Graphics.FONT_XTINY, T.s(:notNav), Icon.NOW);
        text(dc, 356, Graphics.FONT_TINY, "App by ARJ", Colors.INK);
        text(dc, 391, Graphics.FONT_XTINY, "arjapps.com", Colors.DIM);
    }
}

class AboutDelegate extends WatchUi.BehaviorDelegate {
    private var _view as AboutView;

    function initialize(view as AboutView) {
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
}
