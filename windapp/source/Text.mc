import Toybox.Application;
import Toybox.Lang;
import Toybox.System;

// UI text in English and Indonesian. Follows the watch language until the user picks one in the app.
(:glance)
module T {
    const EN = {
        :settings => "Settings", :here => "My location", :add => "Add location", :addSub => "Search city or beach",
        :sync => "Update list", :syncSub => "From online list", :spots => "spots",
        :listDone => "List updated", :listEmpty => "List is empty", :listKept => "Your list is unchanged",
        :language => "Language", :langName => "English",
        :searching => "Searching...", :notFound => "Not found", :pick => "Choose",
        :options => "Options", :reload => "Reload", :unit => "Units", :widget => "Show in glance", :active => "Active", :openApp => "Open the app first", :save => "Save favorite", :delete => "Delete favorite",
        :hereSub => "GPS or phone location", :byPhone => "phone", :gps => "Finding GPS...", :noGps => "No GPS signal", :loading => "Loading...", :expired => "Data expired",
        :noPhone => "Phone not connected", :failed => "Load failed",
        :gusts => "Gusts", :waves => "Waves", :updated => "Updated", :next24 => "24 hours",
        :maxGust => "Max gust", :legend => "Gray = gusts", :humidity => "Humidity", :now => "Now", :gustCol => "gust",
        :about => "About", :aboutSub => "Bft scale", :waveHeight => "Wave height", :dataFrom => "Forecast data", :placesFrom => "Area names",
        :days => ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    };
    const ID = {
        :settings => "Pengaturan", :here => "Lokasi saya", :add => "Tambah lokasi", :addSub => "Cari kota atau pantai",
        :sync => "Perbarui daftar", :syncSub => "Dari daftar online", :spots => "spot",
        :listDone => "Daftar diperbarui", :listEmpty => "Daftar kosong", :listKept => "Daftarmu tidak berubah",
        :language => "Bahasa", :langName => "Indonesia",
        :searching => "Mencari...", :notFound => "Tidak ditemukan", :pick => "Pilih",
        :options => "Opsi", :reload => "Muat ulang", :unit => "Satuan", :widget => "Tampilkan di widget", :active => "Aktif", :openApp => "Buka aplikasinya dulu", :save => "Simpan favorit", :delete => "Hapus favorit",
        :hereSub => "GPS atau lokasi HP", :byPhone => "HP", :gps => "Mencari GPS...", :noGps => "GPS tidak ada sinyal", :loading => "Memuat...", :expired => "Data kedaluwarsa",
        :noPhone => "HP tidak terhubung", :failed => "Gagal memuat",
        :gusts => "Hembusan", :waves => "Ombak", :updated => "Data", :next24 => "24 jam",
        :maxGust => "Hembusan maks", :legend => "Abu-abu = hembusan", :humidity => "Kelembapan", :now => "Sekarang", :gustCol => "maks",
        :about => "Tentang", :aboutSub => "Skala Bft", :waveHeight => "Tinggi ombak", :dataFrom => "Data prakiraan", :placesFrom => "Nama daerah",
        :days => ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
    };

    function isIndonesian() as Boolean {
        var v = Application.Storage.getValue("lang");
        if (v != null) { return v.equals("id"); }
        return System.getDeviceSettings().systemLanguage == System.LANGUAGE_IND;
    }

    function toggle() as Void {
        Application.Storage.setValue("lang", isIndonesian() ? "en" : "id");
    }

    function s(key as Symbol) as String {
        return (isIndonesian() ? ID : EN)[key] as String;
    }

    function day(i as Number) as String {
        return ((isIndonesian() ? ID : EN)[:days] as Array)[i] as String;
    }
}
