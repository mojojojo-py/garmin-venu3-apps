import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Prayer times calculated on the watch from the sun's position; no network needed.
// Times are UTC seconds, in the order of KEYS.
(:background, :glance)
module Prayer {
    const KEYS = [:fajr, :sunrise, :dhuhr, :asr, :maghrib, :isha];
    const SUNRISE = 1;

    // name, Fajr angle, Isha angle (null: fixed minutes after Maghrib), those minutes
    const METHODS = [
        ["Auto", 0, 0, 0],
        ["Qatar", 18.0d, null, 90],
        ["Kemenag RI", 20.0d, 18.0d, 0],
        ["Umm al-Qura", 18.5d, null, 90],
        ["Muslim World League", 18.0d, 17.0d, 0],
        ["Egypt", 19.5d, 17.5d, 0],
        ["Karachi", 18.0d, 18.0d, 0],
        ["ISNA", 15.0d, 15.0d, 0],
        ["Dubai", 18.2d, 18.2d, 0],
        ["Kuwait", 18.0d, 17.5d, 0],
        ["Singapore", 20.0d, 18.0d, 0]
    ];

    const KEMENAG_MARGIN = [2, -3, 3, 2, 3, 2];

    function get(key as String, fallback) {
        var v = Application.Storage.getValue(key);
        return v == null ? fallback : v;
    }

    function inBox(lat, lon, s, n, w, e) as Boolean {
        return lat >= s && lat <= n && lon >= w && lon <= e;
    }

    // The method in use: the chosen one, or for Auto the usual one for the country (rough boxes).
    function method(lat, lon) as Number {
        var m = get("method", 0);
        if (m != 0) { return m; }
        if (inBox(lat, lon, 24.4, 26.3, 50.72, 51.75)) { return 1; }
        if (inBox(lat, lon, 1.15, 1.48, 103.6, 104.05)) { return 10; }
        if (inBox(lat, lon, -11.1, 6.1, 95.0, 141.0)) { return 2; }
        if (inBox(lat, lon, 22.6, 26.2, 51.5, 56.5)) { return 8; }
        if (inBox(lat, lon, 28.5, 30.1, 46.5, 48.5)) { return 9; }
        if (inBox(lat, lon, 16.3, 32.2, 34.6, 55.7)) { return 3; }
        if (inBox(lat, lon, 22.0, 31.7, 25.0, 34.6)) { return 5; }
        if (inBox(lat, lon, 5.0, 37.0, 60.8, 92.7)) { return 6; }
        if (inBox(lat, lon, 15.0, 75.0, -170.0, -50.0)) { return 7; }
        return 4;
    }

    function dsin(d) { return Math.sin(d * Math.PI / 180.0d); }
    function dcos(d) { return Math.cos(d * Math.PI / 180.0d); }
    function mod(a, b) { return a - b * Math.floor(a / b); }

    // [declination in degrees, equation of time in hours]
    function sun(days) {
        var g = 357.529d + 0.98560028d * days;
        var q = mod(280.459d + 0.98564736d * days, 360.0d);
        var l = q + 1.915d * dsin(g) + 0.020d * dsin(2 * g);
        var e = 23.439d - 0.00000036d * days;
        var ra = mod(Math.atan2(dcos(e) * dsin(l), dcos(l)) * 180.0d / Math.PI / 15.0d, 24.0d);
        var eqt = q / 15.0d - ra;
        if (eqt > 12) { eqt -= 24; }
        if (eqt < -12) { eqt += 24; }
        return [Math.asin(dsin(e) * dsin(l)) * 180.0d / Math.PI, eqt];
    }

    // Hours between solar noon and the sun standing at this altitude; null if it never does.
    function hourAngle(alt, lat, dec) {
        var c = (dsin(alt) - dsin(lat) * dsin(dec)) / (dcos(lat) * dcos(dec));
        if (c > 1 || c < -1) { return null; }
        return Math.acos(c) * 180.0d / Math.PI / 15.0d;
    }

    // UTC hour at which the sun is at the altitude, before (-1) or after (1) noon. `guess` is a UTC hour.
    function at(days, guess, alt, lat, lon, side) {
        for (var i = 0; i < 2; i++) {
            var s = sun(days + guess / 24.0d);
            var h = hourAngle(alt, lat, s[0]);
            if (h == null) { return null; }
            guess = 12.0d - s[1] - lon / 15.0d + side * h;
        }
        return guess;
    }

    // The user's Hijri date for a day counted from 1970, with their correction applied.
    function hijri(unixDay as Number) {
        return Hijri.date(unixDay + get("hij", 0));
    }

    // Midnight UTC of the local calendar date, `offset` days from the moment `now`.
    function midnightOf(now as Number, offset as Number) as Number {
        var d = Gregorian.info(new Time.Moment(now), Time.FORMAT_SHORT);
        return Gregorian.moment({:year => d.year, :month => d.month, :day => d.day,
            :hour => 0, :minute => 0, :second => 0}).value() + offset * 86400;
    }

    function isRamadan(unixDay as Number) as Boolean {
        var h = hijri(unixDay);
        return h != null && h[1] == 9;
    }

    // Six times for the local calendar day that is `offset` days from the moment `now`.
    function day(now as Number, offset as Number, latitude, longitude) as Array {
        var lat = latitude.toDouble();
        var lon = longitude.toDouble();
        var midnight = midnightOf(now, offset);
        var days = midnight / 86400.0d - 10957.5d;   // since J2000
        var mi = method(lat, lon);
        var m = METHODS[mi];
        var shift = lon / 15.0d;

        var noonGuess = 12.0d - shift;
        var noon = noonGuess - sun(days + noonGuess / 24.0d)[1];
        var rise = at(days, 6.0d - shift, -0.833d, lat, lon, -1);
        var set = at(days, 18.0d - shift, -0.833d, lat, lon, 1);
        var fajr = at(days, 5.0d - shift, -m[1], lat, lon, -1);
        var isha = m[2] == null ? (set == null ? null : set + (mi == 3 && isRamadan(midnight / 86400) ? 120 : m[3]) / 60.0d)
            : at(days, 19.0d - shift, -m[2], lat, lon, 1);

        // Asr: shadow equals the object's length (or twice it, Hanafi) plus the noon shadow
        var s = sun(days + (15.0d - shift) / 24.0d);
        var gap = lat - s[0];
        if (gap < 0) { gap = -gap; }
        var alt = Math.atan2(1.0d, get("asr", 1) + Math.tan(gap * Math.PI / 180.0d)) * 180.0d / Math.PI;
        var asr = at(days, 15.0d - shift, alt, lat, lon, 1);

        // High latitudes in summer: limit Fajr and Isha to a share of the night
        if (rise != null && set != null) {
            var night = 24.0d - (set - rise);
            if (fajr == null || rise - fajr > night * m[1] / 60.0d) { fajr = rise - night * m[1] / 60.0d; }
            if (m[2] != null && (isha == null || isha - set > night * m[2] / 60.0d)) { isha = set + night * m[2] / 60.0d; }
        }

        var hours = [fajr, rise, noon, asr, set, isha];
        var adj = get("adj", [0, 0, 0, 0, 0, 0]);
        var out = [];
        for (var i = 0; i < 6; i++) {
            if (hours[i] == null) { out.add(null); continue; }
            var min = hours[i] * 60.0d;
            // Kemenag publishes times rounded to the safe side plus a margin
            min = mi == 2 ? (i == SUNRISE ? Math.floor(min) : Math.ceil(min)) + KEMENAG_MARGIN[i] : Math.floor(min + 0.5d);
            out.add(midnight + (min.toNumber() + adj[i]) * 60);
        }
        return out;
    }

    // The next prayer after `now`: [index, time, time of the prayer before it]; null without times.
    function next(now as Number, lat, lon) {
        var prev = null;
        for (var o = -1; o <= 1; o++) {
            var t = day(now, o, lat, lon);
            for (var i = 0; i < 6; i++) {
                if (i == SUNRISE || t[i] == null) { continue; }
                if (t[i] > now) { return [i, t[i], prev == null ? now : prev]; }
                prev = t[i];
            }
        }
        return null;
    }
}
