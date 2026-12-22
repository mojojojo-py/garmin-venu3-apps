import Toybox.Lang;

// Islamic calendar from the Umm al-Qura month lengths, 1448-1475 AH (2026-2053).
// Each number is one year; bit n is set when month n+1 has 30 days.
(:background, :glance)
module Hijri {
    const FIRST_YEAR = 1448;
    const FIRST_DAY = 20620;   // 1 Muharram 1448 in days since 1970
    const YEARS = [2778, 1748, 1701, 1355, 2711, 1358, 2734, 1452, 2985, 3474, 2853, 1611, 3243, 1370, 2901, 1746, 3749, 3658, 2709, 1325, 2733, 876, 1881, 1746, 1685, 1325, 2651, 1210];

    // [day, month, year] for a day counted from 1970; null outside the table.
    function date(unixDay as Number) {
        var left = unixDay - FIRST_DAY;
        if (left < 0) { return null; }
        for (var y = 0; y < YEARS.size(); y++) {
            for (var m = 0; m < 12; m++) {
                var len = 29 + ((YEARS[y] >> m) & 1);
                if (left < len) { return [left + 1, m + 1, FIRST_YEAR + y]; }
                left -= len;
            }
        }
        return null;
    }
}
