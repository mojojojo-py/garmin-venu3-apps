import Toybox.Application;
import Toybox.Lang;
import Toybox.System;

// UI text in English and Indonesian. Follows the watch language until the user picks one in the app.
(:glance)
module T {
    const EN = {
        :locations => "Locations", :here => "My location", :add => "Add location", :addSub => "Search city or beach",
        :sync => "Update list", :syncSub => "From online list", :spots => "spots",
        :listDone => "List updated", :listEmpty => "List is empty", :listKept => "Your list is unchanged",
        :language => "Language", :langName => "English",
        :searching => "Searching...", :notFound => "Not found", :pick => "Choose",
        :options => "Options", :reload => "Reload", :unit => "Units", :widget => "Show in glance", :active => "Active", :openApp => "Open the app", :save => "Save favorite", :delete => "Delete favorite",
        :gps => "Finding GPS...", :noGps => "No GPS signal", :loading => "Loading...", :expired => "Data expired",
        :noPhone => "Phone not connected", :failed => "Load failed",
        :rising => "Rising", :falling => "Falling", :high => "High", :low => "Low", :noSea => "No tide data here", :now => "now", :updated => "Updated", :next24 => "24 hours",
        :msl => "from mean sea level", :table => "High and low",
        :days => ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    };
    const ID = {
        :locations => "Lokasi", :here => "Lokasi saya", :add => "Tambah lokasi", :addSub => "Cari kota atau pantai",
        :sync => "Perbarui daftar", :syncSub => "Dari daftar online", :spots => "spot",
        :listDone => "Daftar diperbarui", :listEmpty => "Daftar kosong", :listKept => "Daftarmu tidak berubah",
        :language => "Bahasa", :langName => "Indonesia",
        :searching => "Mencari...", :notFound => "Tidak ditemukan", :pick => "Pilih",
        :options => "Opsi", :reload => "Muat ulang", :unit => "Satuan", :widget => "Tampilkan di widget", :active => "Aktif", :openApp => "Buka aplikasi", :save => "Simpan favorit", :delete => "Hapus favorit",
        :gps => "Mencari GPS...", :noGps => "GPS tidak ada sinyal", :loading => "Memuat...", :expired => "Data kedaluwarsa",
        :noPhone => "HP tidak terhubung", :failed => "Gagal memuat",
        :rising => "Naik", :falling => "Turun", :high => "Pasang", :low => "Surut", :noSea => "Tidak ada data laut", :now => "kini", :updated => "Data", :next24 => "24 jam",
        :msl => "dari muka laut rata-rata", :table => "Pasang dan surut",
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
