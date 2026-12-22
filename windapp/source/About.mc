import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Small icons, `s` is the screen scale.
module Icon {
    // Water drop centred on x: humidity
    function drop(dc, x, y, s) as Void {
        dc.setColor(Colors.WATER, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y + 4 * s, 9 * s);
        dc.fillPolygon([[x, y - 14 * s], [x + 8.2 * s, y + 0.5 * s], [x - 8.2 * s, y + 0.5 * s]]);
    }

    // Two wavy lines starting at x: wave height
    function wave(dc, x, y, s) as Void {
        dc.setColor(Colors.WATER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        for (var k = 0; k < 2; k++) {
            var cy = y + (k == 0 ? -4 : 6) * s;
            var px = x;
            var py = cy;
            for (var a = 1; a <= 14; a++) {
                var nx = x + a * 2 * s;
                var ny = cy - 3.5 * s * Math.sin(a * Math.PI / 3.5);
                dc.drawLine(px, py, nx, ny);
                px = nx;
                py = ny;
            }
        }
        dc.setPenWidth(1);
    }
}

// The Beaufort scale with what it looks like at sea, then the icons and the data sources.
class AboutView extends WatchUi.View {
    private const ROWS = 3;
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    // [name, first knot, last knot]
    private const SCALE = [["0-1", 0, 3], ["2", 4, 6], ["3", 7, 10], ["4", 11, 16], ["5", 17, 21],
                           ["6", 22, 27], ["7", 28, 33], ["8", 34, 40], ["9+", 41, null]];
    private const EN = [["Calm,", "small ripples"], ["Very small waves", ""], ["Small waves,", "a few whitecaps"],
                        ["Whitecaps become", "frequent"], ["Moderate waves,", "many whitecaps"],
                        ["Large waves, hard", "for small boats"], ["Rough sea,", "foam in streaks"],
                        ["Gale, high waves", ""], ["Storm,", "very high waves"]];
    private const ID = [["Tenang,", "riak kecil"], ["Ombak sangat kecil", ""], ["Ombak kecil,", "sesekali buih putih"],
                        ["Buih putih", "mulai banyak"], ["Ombak sedang,", "banyak buih putih"],
                        ["Ombak besar, berat", "untuk perahu kecil"], ["Laut bergelora,", "buih memanjang"],
                        ["Angin ribut,", "ombak tinggi"], ["Badai, ombak", "sangat tinggi"]];

    private var _now as Number;      // row of the wind now, -1 when unknown
    private var _page as Number = 0;

    function initialize(bft) {
        View.initialize();
        _now = bft == null ? -1 : bft < 2 ? 0 : bft > 9 ? 8 : bft - 1;
        if (_now >= 0) { _page = _now / ROWS; }
    }

    function turn(delta as Number) as Void {
        var p = _page + delta;
        if (p >= 0 && p <= SCALE.size() / ROWS) {
            _page = p;
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = dc.getWidth() / 454.0;
        var cx = dc.getWidth() / 2;
        dc.setColor(Colors.INK, Colors.BG);
        dc.clear();
        dc.setAntiAlias(true);
        var info = _page == SCALE.size() / ROWS;
        dc.setColor(Colors.HEADER, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, dc.getWidth(), 98 * s);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 60 * s, Graphics.FONT_TINY, info ? T.s(:about) : "Bft = Beaufort", CENTER);
        if (info) { drawInfo(dc, cx, s); }
        else { for (var i = 0; i < ROWS; i++) { drawRow(dc, _page * ROWS + i, (152 + i * 94) * s, s); } }
        var n = SCALE.size() / ROWS + 1;
        for (var i = 0; i < n; i++) {
            dc.setColor(i == _page ? Colors.HEADER : Colors.LINE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx + (i - (n - 1) / 2.0) * 16 * s, 432 * s, 4 * s);
        }
    }

    private function drawRow(dc, i as Number, y, s) as Void {
        var r = SCALE[i];
        if (i == _now) {
            dc.setColor(0xFFE3E3, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(52 * s, y - 45 * s, 364 * s, 90 * s, 16 * s);
        }
        dc.setColor(Wind.color(r[1]), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(98 * s, y, 32 * s);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(98 * s, y, Graphics.FONT_TINY, r[0], CENTER);
        var range = Units.speed(r[1]) + (r[2] == null ? "+" : "-" + Units.speed(r[2])) + " " + Units.name();
        var d = (T.isIndonesian() ? ID : EN)[i];
        var top = y - (d[1].length() == 0 ? 14 : 28) * s;
        dc.drawText(142 * s, top, Graphics.FONT_XTINY, range + (i == _now ? "  ·  " + T.s(:now) : ""), LEFT);
        dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(142 * s, top + 28 * s, Graphics.FONT_XTINY, d[0], LEFT);
        dc.drawText(142 * s, top + 56 * s, Graphics.FONT_XTINY, d[1], LEFT);
    }

    private function drawInfo(dc, cx, s) as Void {
        Icon.drop(dc, 124 * s, 128 * s, s);
        Icon.wave(dc, 110 * s, 168 * s, s);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(156 * s, 128 * s, Graphics.FONT_TINY, T.s(:humidity), LEFT);
        dc.drawText(156 * s, 168 * s, Graphics.FONT_TINY, T.s(:waveHeight), LEFT);
        dc.setColor(Colors.LINE, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(80 * s, 196 * s, 374 * s, 196 * s);
        dc.drawLine(80 * s, 330 * s, 374 * s, 330 * s);
        dc.setColor(Colors.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 218 * s, Graphics.FONT_XTINY, T.s(:dataFrom), CENTER);
        dc.drawText(cx, 280 * s, Graphics.FONT_XTINY, T.s(:placesFrom), CENTER);
        dc.drawText(cx, 392 * s, Graphics.FONT_XTINY, "arjapps.com", CENTER);
        dc.setColor(Colors.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 245 * s, Graphics.FONT_XTINY, "Open-Meteo.com", CENTER);
        dc.drawText(cx, 307 * s, Graphics.FONT_XTINY, "BigDataCloud", CENTER);
        dc.drawText(cx, 358 * s, Graphics.FONT_TINY, "App by ARJ", CENTER);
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
