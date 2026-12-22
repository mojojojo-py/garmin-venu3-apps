import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Notifications;
import Toybox.System;
import Toybox.Time;

// Wakes the app in the background at each prayer time and shows a notification.
(:background, :glance)
module Reminder {
    const EARLY = 600;

    // 0: off, 1: at the prayer time, 2: also 10 minutes before
    function mode() as Number { return Prayer.get("rem", 1); }

    // Coming alerts for today and tomorrow as [moment, prayer index, prayer time]
    function events(now as Number, loc) as Array {
        var out = [];
        for (var o = 0; o <= 1; o++) {
            var t = Prayer.day(now, o, loc["lat"], loc["lon"]);
            for (var i = 0; i < 6; i++) {
                if (i == Prayer.SUNRISE || t[i] == null) { continue; }
                if (mode() == 2) { out.add([t[i] - EARLY, i, t[i]]); }
                out.add([t[i], i, t[i]]);
            }
        }
        return out;
    }

    function schedule() as Void {
        var loc = Place.get();
        if (mode() == 0 || loc == null) {
            Background.deleteTemporalEvent();
            return;
        }
        var now = Time.now().value();
        var done = Prayer.get("notified", 0);
        var list = events(now, loc);
        var best = null;
        for (var i = 0; i < list.size(); i++) {
            var at = list[i][0];
            if (at > now && at != done && (best == null || at < best)) { best = at; }
        }
        if (best == null) { best = now + 21600; }
        // the system allows one background event per 5 minutes
        var last = Background.getLastTemporalEventTime();
        if (last != null && best < last.value() + 300) { best = last.value() + 300; }
        Background.registerForTemporalEvent(new Time.Moment(best));
    }

    function notifyDue() as Void {
        var loc = Place.get();
        if (mode() == 0 || loc == null) { return; }
        var now = Time.now().value();
        var list = events(now, loc);
        for (var i = 0; i < list.size(); i++) {
            var e = list[i];
            var late = now - e[0];
            if (late < -30 || late > (e[0] == e[2] ? 420 : 180) || e[0] == Prayer.get("notified", 0)) { continue; }
            Application.Storage.setValue("notified", e[0]);
            var name = T.s(Prayer.KEYS[e[1]]);
            Notifications.showNotification(name,
                e[0] == e[2] ? T.s(:timeFor) + " " + T.clock(e[2]) : T.s(:soon) + " " + T.clock(e[2]), {:dismissPrevious => true});
            return;
        }
    }
}

(:background)
class ReminderService extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        Reminder.notifyDue();
        Place.fromWeather();
        Reminder.schedule();
        Background.exit(null);
    }
}
