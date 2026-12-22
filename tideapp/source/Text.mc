import Toybox.Application;
import Toybox.Lang;
import Toybox.System;

// UI text in English and Indonesian. Follows the watch language until the user picks one in the app.
(:glance)
module T {
    const EN = {
        :settings => "Settings", :here => "My location", :hereSub => "GPS or phone location", :byPhone => "phone", :add => "Add location", :addSub => "Search city or beach",
        :sync => "Update list", :syncSub => "From online list", :spots => "spots",
        :listDone => "List updated", :listEmpty => "List is empty", :listKept => "Your list is unchanged",
        :language => "Language", :langName => "English",
        :searching => "Searching...", :notFound => "Not found", :pick => "Choose",
        :options => "Options", :reload => "Reload", :unit => "Units", :widget => "Show in glance", :active => "Active", :openApp => "Open the app", :save => "Save favorite", :delete => "Delete favorite",
        :gps => "Finding GPS...", :noGps => "No GPS signal", :loading => "Loading...", :expired => "Data expired",
        :noPhone => "Phone not connected", :failed => "Load failed",
        :rising => "Rising", :falling => "Falling", :high => "High", :low => "Low", :noSea => "No tide data here", :now => "now", :updated => "Updated",
        :msl => "from mean sea level", :table => "High and low", :sky => "Sun and moon", :fix => "Correction", :fixSub => "Times and height", :height => "Height", :fixed => "corrected height",
        :about => "About", :aboutSub => "How to read the tides", :rise => "Rises", :sets => "Sets", :dataFrom => "Tide data", :placesFrom => "Area names", :notNav => "Not for navigation",
        :days => ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    };
    const ID = {
        :settings => "Pengaturan", :here => "Lokasi saya", :hereSub => "GPS atau lokasi HP", :byPhone => "HP", :add => "Tambah lokasi", :addSub => "Cari kota atau pantai",
        :sync => "Perbarui daftar", :syncSub => "Dari daftar online", :spots => "spot",
        :listDone => "Daftar diperbarui", :listEmpty => "Daftar kosong", :listKept => "Daftarmu tidak berubah",
        :language => "Bahasa", :langName => "Indonesia",
        :searching => "Mencari...", :notFound => "Tidak ditemukan", :pick => "Pilih",
        :options => "Opsi", :reload => "Muat ulang", :unit => "Satuan", :widget => "Tampilkan di widget", :active => "Aktif", :openApp => "Buka aplikasi", :save => "Simpan favorit", :delete => "Hapus favorit",
        :gps => "Mencari GPS...", :noGps => "GPS tidak ada sinyal", :loading => "Memuat...", :expired => "Data kedaluwarsa",
        :noPhone => "HP tidak terhubung", :failed => "Gagal memuat",
        :rising => "Naik", :falling => "Turun", :high => "Pasang", :low => "Surut", :noSea => "Tidak ada data laut", :now => "kini", :updated => "Data",
        :msl => "dari muka laut rata-rata", :table => "Pasang dan surut", :sky => "Matahari/bulan", :fix => "Koreksi", :fixSub => "Waktu dan tinggi", :height => "Tinggi", :fixed => "tinggi terkoreksi",
        :about => "Tentang", :aboutSub => "Cara membaca", :rise => "Terbit", :sets => "Terbenam", :dataFrom => "Data pasang surut", :placesFrom => "Nama daerah", :notNav => "Bukan untuk navigasi",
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
