import Toybox.Lang;
import Toybox.Math;

// Rise and set of the sun and the moon, and the moon's phase, calculated on the watch.
// Low-precision series of the Astronomical Almanac: within about a minute or two.
module Sky {
    const RAD = Math.PI / 180.0d;

    function sin(x) { return Math.sin(x * RAD); }
    function cos(x) { return Math.cos(x * RAD); }

    // Julian centuries since 2000
    function century(t) {
        return (t / 86400.0d - 10957.5d) / 36525.0d;
    }

    // Ecliptic longitude and latitude, and the altitude of the centre at rise or set (degrees)
    function sun(c) as Array {
        var g = 357.528d + 35999.05d * c;
        return [280.46d + 36000.77d * c + 1.915d * sin(g) + 0.02d * sin(2 * g), 0.0d, -0.833d];
    }

    function moon(c) as Array {
        var a = 135.0d + 477198.87d * c;
        var b = 259.3d - 413335.36d * c;
        var d = 235.7d + 890534.22d * c;
        var e = 269.9d + 954397.74d * c;
        var lon = 218.32d + 481267.881d * c + 6.29d * sin(a) - 1.27d * sin(b) + 0.66d * sin(d) + 0.21d * sin(e)
            - 0.19d * sin(357.5d + 35999.05d * c) - 0.11d * sin(186.5d + 966404.03d * c);
        var lat = 5.13d * sin(93.3d + 483202.02d * c) + 0.28d * sin(228.2d + 960400.89d * c)
            - 0.28d * sin(318.3d + 6003.15d * c) - 0.17d * sin(217.6d - 407332.21d * c);
        var parallax = 0.9508d + 0.0518d * cos(a) + 0.0095d * cos(b) + 0.0078d * cos(d) + 0.0028d * cos(e);
        return [lon, lat, 0.7275d * parallax - 0.5667d];
    }

    // Right ascension, declination and rise altitude
    function place(isMoon as Boolean, t) as Array {
        var p = isMoon ? moon(century(t)) : sun(century(t));
        var y = 0.917477d * cos(p[1]) * sin(p[0]) - 0.397777d * sin(p[1]);
        var z = 0.397777d * cos(p[1]) * sin(p[0]) + 0.917477d * sin(p[1]);
        return [Math.atan2(y, cos(p[1]) * cos(p[0])) / RAD, Math.asin(z) / RAD, p[2]];
    }

    // [rise, set] within the 24 hours from t0, null where there is none.
    function riseSet(isMoon as Boolean, t0 as Number, lat, lon) as Array {
        // the full series three times a day, a parabola in between
        var p = [place(isMoon, t0), place(isMoon, t0 + 43200), place(isMoon, t0 + 86400)];
        for (var i = 1; i < 3; i++) {
            while (p[i][0] < p[i - 1][0]) { p[i][0] += 360; }
        }
        var k = [];
        for (var i = 0; i < 3; i++) {
            var c = (p[2][i] - 2 * p[1][i] + p[0][i]) / 2;
            k.add([p[0][i], p[1][i] - p[0][i] - c, c]);
        }
        // sidereal time minus east longitude at t0
        var st = 280.46062d + 360.98564737d * (t0 / 86400.0d - 10957.5d) + lon;
        st = st - Math.floor(st / 360) * 360;
        var site = [sin(lat), cos(lat), st];
        var out = [null, null];
        var a = height(k, site, 0.0d);
        for (var i = 0; i < 24; i++) {
            var b = height(k, site, i + 1.0d);
            if ((a < 0) != (b < 0)) {
                var x = a / (a - b);
                var m = height(k, site, i + x);
                x = (m < 0) == (a < 0) ? x + (1 - x) * m / (m - b) : x * a / (a - m);
                out[a < 0 ? 0 : 1] = t0 + ((i + x) * 3600).toNumber();
            }
            a = b;
        }
        return out;
    }

    // Above (positive) or below the rise altitude, `h` hours after t0
    function height(k as Array, site as Array, h) {
        var u = h / 12;
        var ra = k[0][0] + u * (k[0][1] + u * k[0][2]);
        var de = k[1][0] + u * (k[1][1] + u * k[1][2]);
        var up = k[2][0] + u * (k[2][1] + u * k[2][2]);
        return site[0] * sin(de) + site[1] * cos(de) * cos(site[2] + 15.0410686d * h - ra) - sin(up);
    }

    // 0 = new, 90 = first quarter, 180 = full, 270 = last quarter
    function phase(t) {
        var c = century(t);
        var e = moon(c)[0] - sun(c)[0];
        return e - Math.floor(e / 360) * 360;
    }
}
