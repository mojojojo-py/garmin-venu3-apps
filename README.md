# Garmin Venu 3 apps

Three apps and a watch face for the Garmin Venu 3, written in Monkey C with the Connect IQ SDK. The apps are in English and Indonesian.

| Favorite Winds | Tide Forecast | Prayer Times | Atelier |
|:---:|:---:|:---:|:---:|
| <img src="windapp/screenshots/1-now.png" width="190" alt="Current wind, gusts and waves in Doha"> | <img src="tideapp/screenshots/1-24-hours.png" width="190" alt="24-hour tide curve with the highest and lowest point"> | <img src="prayerapp/screenshots/1-today.png" width="190" alt="Today's prayer times with the next one highlighted"> | <img src="watchface/screenshots/1-watch-face.png" width="190" alt="Watch face with time, date and health data"> |

## The apps

- **Favorite Winds** (`windapp/`): wind, gusts, waves, temperature and humidity for saved spots or the current position, with 24-hour charts and a multi-day table. It opens on the last spot you viewed; tap for the options, choose Settings to change the spot, or About for the Beaufort (Bft) scale. "My location" starts from the area the phone reports with the weather data, and switches to GPS when a fix comes in.
- **Tide Forecast** (`tideapp/`): a 24-hour curve, the current sea level, the coming high and low tides, and sunrise, sunset, moonrise, moonset and moon phase for eight days (calculated on the watch). It opens on the last spot you viewed, or on the current position (the area the phone reports, then GPS when a fix comes in); Settings is near the end of the options, followed by About, which explains how to read the tides. Correction shifts the high and low water times and the height per spot, to match a local tide table. The glance follows the last known position.
- **Prayer Times** (`prayerapp/`): times calculated on the watch, so it needs no connection. It has several calculation methods, reminders, a qibla compass, and Gregorian and Hijri dates.
- **Atelier** (`watchface/`): a watch face with heart rate, Body Battery, stress, temperature and steps. It has an always-on mode and a choice of accent colors.

Each folder builds on its own. More screens are in each app's `screenshots/` folder.

## Supported watches

The three apps build for watches with a round 454 x 454 touch screen: Venu 3, Venu 4 45mm, Forerunner 965, 970 and 570 47mm, fēnix 8 and 9 47/51mm, fēnix 8 Pro and 9 Pro 47mm, epix Pro (Gen 2) 51mm, MARQ (Gen 3), D2 Mach 2 and 2 Pro, Approach S70 and S72 47mm, and Descent Mk3i 51mm. **Only the Venu 3 has been tested on a real watch**; the others have been tried in the simulator or only built. The watch face is for the Venu 3. The build script below targets the Venu 3; for another watch, change `-d venu3` in it to that device id from the app's `manifest.xml`.

## Battery use

The wind and tide apps download only when you look at them, and only when the saved data is old enough:

| | Glance | Opening a spot |
|---|---|---|
| Favorite Winds | 30 minutes | 30 minutes |
| Tide Forecast | 6 hours | 30 minutes |

## Build

You need the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) with the `venu3` device, and a developer key saved as `developer_key.der` in the repository root. Keep the key private; `.gitignore` excludes it.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_app.ps1 windapp FavoriteWinds
```

With the watch connected over USB:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install_to_watch.ps1 windapp\bin\FavoriteWinds.prg
```

## Your own spots

Edit `resources/favorites.json` in `windapp/` and `tideapp/`. To change spots without rebuilding, put a text file like [`examples/spots.txt`](examples/spots.txt) online, set its HTTPS address as `ListUrl` in each app's `resources/resources.xml`, and build once. The apps' menu then loads the list from there.

## Data and accuracy

- Weather and sea data come from [Open-Meteo](https://open-meteo.com/). Its free API is for non-commercial use.
- For "My location", the area name comes from [BigDataCloud](https://www.bigdatacloud.com/), which gets the position rounded to about 1 km. A saved spot within about 3 km is used first, and then nothing is sent there.
- Tides come from an ocean model, not from official tide tables. **Do not use them for navigation.**
- Prayer times can differ from your local timetable by a few minutes. Each one can be adjusted in the settings.

## Credits

The watch face uses Barlow Condensed, under the [SIL Open Font License](fonts/OFL.txt).

This is an independent project, not affiliated with or endorsed by Garmin. Garmin, Venu and Connect IQ are trademarks of Garmin Ltd. or its subsidiaries.
