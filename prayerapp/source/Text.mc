import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// UI text in English and Indonesian. Follows the watch language until the user picks one in the app.
(:background, :glance)
module T {
    const EN = {
        :fajr => "Fajr", :sunrise => "Sunrise", :dhuhr => "Dhuhr", :asr => "Asr", :maghrib => "Maghrib", :isha => "Isha",
        :left => "in", :timeFor => "Prayer time", :soon => "In 10 minutes,", :tomorrow => "Tomorrow", :qibla => "Qibla",
        :noLoc => "Location needed", :tapGps => "Tap to use GPS", :openApp => "Open the app",
        :gps => "Finding GPS...", :gpsHint => "Go outdoors", :noCompass => "Move your wrist in a figure 8",
        :settings => "Settings", :rem => "Reminder", :rem0 => "Off", :rem1 => "At prayer time", :rem2 => "+ 10 min before",
        :method => "Method", :asrRule => "Asr", :asr1 => "Standard", :asr2 => "Hanafi",
        :hijri => "Adjust Hijri date", :dayUnit => "days", :days => ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"],
        :months => ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
        :hijriMonths => ["Muharram", "Safar", "Rabi I", "Rabi II", "Jumada I", "Jumada II", "Rajab", "Sha'ban", "Ramadan", "Shawwal", "Dhul Qa'dah", "Dhul Hijjah"],
        :adjust => "Adjust times", :location => "Update location", :language => "Language", :langName => "English"
    };
    const ID = {
        :fajr => "Subuh", :sunrise => "Terbit", :dhuhr => "Zuhur", :asr => "Asar", :maghrib => "Magrib", :isha => "Isya",
        :left => "dalam", :timeFor => "Waktu salat", :soon => "10 menit lagi,", :tomorrow => "Besok", :qibla => "Kiblat",
        :noLoc => "Butuh lokasi", :tapGps => "Ketuk untuk pakai GPS", :openApp => "Buka aplikasi",
        :gps => "Mencari GPS...", :gpsHint => "Coba di luar ruangan", :noCompass => "Gerakkan jam seperti angka 8",
        :settings => "Pengaturan", :rem => "Pengingat", :rem0 => "Mati", :rem1 => "Tepat waktu", :rem2 => "+ 10 menit sebelum",
        :method => "Metode", :asrRule => "Asar", :asr1 => "Standar (Syafi'i)", :asr2 => "Hanafi",
        :hijri => "Koreksi tgl Hijriah", :dayUnit => "hari", :days => ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"],
        :months => ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"],
        :hijriMonths => ["Muharram", "Safar", "Rabiulawal", "Rabiulakhir", "Jumadilawal", "Jumadilakhir", "Rajab", "Syakban", "Ramadan", "Syawal", "Zulkaidah", "Zulhijah"],
        :adjust => "Koreksi menit", :location => "Perbarui lokasi", :language => "Bahasa", :langName => "Indonesia"
    };

    function isIndonesian() as Boolean {
        var v = Application.Storage.getValue("lang");
        if (v != null) { return v.equals("id"); }
        return System.getDeviceSettings().systemLanguage == System.LANGUAGE_IND;
    }

    function s(key as Symbol) {
        return (isIndonesian() ? ID : EN)[key];
    }

    function toggle() as Void {
        Application.Storage.setValue("lang", isIndonesian() ? "en" : "id");
    }

    function clock(at) as String {
        if (at == null) { return "--:--"; }
        var i = Gregorian.info(new Time.Moment(at), Time.FORMAT_SHORT);
        if (System.getDeviceSettings().is24Hour) { return i.hour.format("%02d") + ":" + i.min.format("%02d"); }
        var h = i.hour % 12;
        return (h == 0 ? 12 : h) + ":" + i.min.format("%02d") + (i.hour < 12 ? " AM" : " PM");
    }

    // ["17", "40"], or ["5", "40"] on a 12-hour watch
    function hourMinute(at) as Array<String> {
        var i = Gregorian.info(new Time.Moment(at), Time.FORMAT_SHORT);
        var h = i.hour % 12;
        return [System.getDeviceSettings().is24Hour ? i.hour.format("%02d") : (h == 0 ? 12 : h).toString(), i.min.format("%02d")];
    }

    // "Tue 22 Dec 2026"; `midnight` is a UTC midnight
    function gregorian(midnight, withYear as Boolean) as String {
        var i = Gregorian.utcInfo(new Time.Moment(midnight), Time.FORMAT_SHORT);
        return s(:days)[i.day_of_week - 1] + " " + i.day + " " + s(:months)[i.month - 1] + (withYear ? " " + i.year : "");
    }

    // "13 Rajab 1448"
    function hijri(midnight) as String {
        var h = Prayer.hijri(midnight / 86400);
        return h == null ? "" : h[0] + " " + s(:hijriMonths)[h[1] - 1] + " " + h[2];
    }

    // "1h 20m" / "1 j 20 m", rounded up to whole minutes
    function span(seconds) as String {
        var m = (seconds + 59) / 60;
        var h = m / 60;
        var hu = isIndonesian() ? " j " : "h ";
        var mu = isIndonesian() ? " m" : "m";
        return (h > 0 ? h + hu : "") + (m % 60) + mu;
    }
}
