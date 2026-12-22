import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// "Waktu Salat": prayer times, reminders and qibla direction.
(:background)
class PrayerApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        Place.fromWeather();
        LastFix.use();
        Reminder.schedule();
        var view = new TimesView();
        return [view, new TimesDelegate(view)];
    }

    (:glance)
    function getGlanceView() {
        return [new PrayerGlance()];
    }

    function getServiceDelegate() {
        return [new ReminderService()];
    }
}

// Card in the glance list: next prayer, its time and the time left.
(:glance)
class PrayerGlance extends WatchUi.GlanceView {
    private var _loc;
    private var _next = null;

    function initialize() {
        GlanceView.initialize();
        Place.fromWeather();
        _loc = Place.get();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (_loc == null) {
            dc.drawText(0, h / 2, Graphics.FONT_GLANCE, T.s(:openApp), just);
            return;
        }
        var now = Time.now().value();
        if (_next == null || _next[1] <= now) { _next = Prayer.next(now, _loc["lat"], _loc["lon"]); }
        if (_next == null) {
            dc.drawText(0, h / 2, Graphics.FONT_GLANCE, "--:--", just);
            return;
        }
        dc.drawText(0, h * 0.24, Graphics.FONT_GLANCE, T.s(Prayer.KEYS[_next[0]]) + " " + T.clock(_next[1]), just);
        dc.setColor(0x5FD39A, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h * 0.54, Graphics.FONT_GLANCE, T.s(:left) + " " + T.span(_next[1] - now), just);
        // progress from the previous prayer to the next one
        var len = w * 0.8;
        var part = (now - _next[2]).toFloat() / (_next[1] - _next[2]);
        dc.setColor(0x444444, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(0, h * 0.77, len, 8, 4);
        dc.setColor(0x2FA36B, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(0, h * 0.77, len * part < 8 ? 8 : len * part, 8, 4);
    }
}
