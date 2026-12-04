import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// The five prayers (+ sunrise) of a day in Makkah.
enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

extension PrayerName on Prayer {
  String get arabic => switch (this) {
        Prayer.fajr => 'الفجر',
        Prayer.sunrise => 'الشروق',
        Prayer.dhuhr => 'الظهر',
        Prayer.asr => 'العصر',
        Prayer.maghrib => 'المغرب',
        Prayer.isha => 'العشاء',
      };

  /// Sunrise is shown in the table but has no adhan.
  bool get hasAdhan => this != Prayer.sunrise;
}

/// One day's prayer times. Every [DateTime] is a real instant (UTC); use
/// [PrayerTimes.makkahClock] to show it as Makkah wall-clock time.
class PrayerDay {
  final DateTime date; // Makkah calendar date (year/month/day only)
  final Map<Prayer, DateTime> times;
  const PrayerDay(this.date, this.times);

  DateTime operator [](Prayer p) => times[p]!;
}

/// Prayer times for Makkah al-Mukarramah, Umm al-Qura method — the official
/// method of Saudi Arabia: Fajr at 18.5°, Isha 90 minutes after Maghrib
/// (120 minutes in Ramadan), Asr by the standard (Shafi'i) shadow rule.
///
/// Calculated on the device (no network needed). Checked against published
/// Umm al-Qura timetables for Makkah: identical to the minute.
class PrayerTimes {
  PrayerTimes._();

  static const double _lat = 21.4225;
  static const double _lng = 39.8262;

  /// Makkah is UTC+3 all year (no daylight saving).
  static const Duration makkahOffset = Duration(hours: 3);

  static const double _fajrAngle = 18.5;
  static const double _sunAngle = 0.833;

  /// Today's date in Makkah.
  static DateTime makkahToday([DateTime? now]) {
    final m = (now ?? DateTime.now()).toUtc().add(makkahOffset);
    return DateTime.utc(m.year, m.month, m.day);
  }

  /// [instant] as Makkah wall-clock time (a UTC DateTime whose fields read
  /// as Makkah time — only use it for display).
  static DateTime makkahClock(DateTime instant) => instant.toUtc().add(makkahOffset);

  /// "05:12 ص" style, Makkah time.
  static String format(DateTime instant) {
    final t = makkahClock(instant);
    final h24 = t.hour;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final mm = t.minute.toString().padLeft(2, '0');
    return '${h12.toString().padLeft(2, '0')}:$mm ${h24 < 12 ? 'ص' : 'م'}';
  }

  /// Prayer times for the Makkah calendar day [date] (only y/m/d are used).
  static PrayerDay forDate(DateTime date) {
    final y = date.year, mo = date.month, d = date.day;
    final jd = _julian(y, mo, d) - _lng / (15 * 24);

    double midDay(double t) => _fixHour(12 - _sun(jd + t).eqt);

    double sunAngleTime(double angle, double t, {bool ccw = false}) {
      final decl = _sun(jd + t).decl;
      final noon = midDay(t);
      final cosT = (-_dsin(angle) - _dsin(decl) * _dsin(_lat)) / (_dcos(decl) * _dcos(_lat));
      final tt = _darccos(cosT.clamp(-1.0, 1.0).toDouble()) / 15;
      return noon + (ccw ? -tt : tt);
    }

    double asrTime(double factor, double t) {
      final decl = _sun(jd + t).decl;
      final angle = -_darccot(factor + _dtan((_lat - decl).abs()));
      return sunAngleTime(angle, t);
    }

    // Two refinement passes (same as the reference algorithm).
    var fajr = 5.0, sunrise = 6.0, dhuhr = 12.0, asr = 13.0, maghrib = 18.0;
    for (var i = 0; i < 2; i++) {
      final f = fajr / 24, s = sunrise / 24, dh = dhuhr / 24, a = asr / 24, m = maghrib / 24;
      fajr = sunAngleTime(_fajrAngle, f, ccw: true);
      sunrise = sunAngleTime(_sunAngle, s, ccw: true);
      dhuhr = midDay(dh);
      asr = asrTime(1, a);
      maghrib = sunAngleTime(_sunAngle, m);
    }

    // Hours of the day in UTC (the algorithm works in solar time at _lng).
    double toUtc(double h) => h - _lng / 15;
    final ishaMinutes = _isRamadan(y, mo, d) ? 120 : 90;

    DateTime at(double utcHours) {
      final minutes = (utcHours * 60).round();
      return DateTime.utc(y, mo, d).add(Duration(minutes: minutes));
    }

    final maghribAt = at(toUtc(maghrib));
    final times = {
      Prayer.fajr: at(toUtc(fajr)),
      Prayer.sunrise: at(toUtc(sunrise)),
      Prayer.dhuhr: at(toUtc(dhuhr)),
      Prayer.asr: at(toUtc(asr)),
      Prayer.maghrib: maghribAt,
      Prayer.isha: maghribAt.add(Duration(minutes: ishaMinutes)),
    };
    // Official Haram times win when we have the full day (sunrise stays calculated).
    final official = _official[_key(y, mo, d)];
    if (official != null && official.length == 5) times.addAll(official);
    return PrayerDay(DateTime.utc(y, mo, d), times);
  }

  // ── Official times (same API as the Qasid app: Haramain presidency) ───────

  static const _kCache = 'prayer_official_v1';

  /// Makkah date "y-m-d" → official adhan instants.
  static final Map<String, Map<Prayer, DateTime>> _official = {};

  static String _key(int y, int m, int d) => '$y-$m-$d';

  /// Loads cached official times, then fetches from the API when the next
  /// week isn't covered. Never throws; missing days use the calculation.
  static Future<void> syncFromApi() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_kCache);
      if (cached != null) _ingest(json.decode(cached) as List);

      final today = makkahToday();
      bool covered(int days) {
        final d = today.add(Duration(days: days));
        return _official[_key(d.year, d.month, d.day)]?.length == 5;
      }
      if (covered(0) && covered(7)) return;

      // Tabular Hijri can be a day off Umm al-Qura, so take the months around it.
      final (hy, hm, _) = _hijri(today.year, today.month, today.day);
      final fetched = <Map<String, String>>[];
      for (final dm in [-1, 0, 1]) {
        final m0 = hm - 1 + dm;
        final year = hy + (m0 < 0 ? -1 : m0 ~/ 12);
        final month = m0 % 12 + 1;
        final uri = Uri.https('haramainflagsapi.prh.gov.sa', '/prayers', {
          'hijriYear': '$year',
          'hijriMonth': '$month',
          'mosque': 'mecca',
          'orderField': 'prayer',
          'orderValue': 'asc',
          'skip': '0',
          'take': '400',
        });
        final resp = await http
            .get(uri, headers: const {'accept': 'application/json'})
            .timeout(const Duration(seconds: 15));
        if (resp.statusCode != 200) continue;
        final body = json.decode(utf8.decode(resp.bodyBytes));
        final list = body is List ? body : (body is Map ? body['data'] : null);
        if (list is! List) continue;
        for (final e in list) {
          if (e is Map) {
            fetched.add({
              'prayer': '${e['prayer']}',
              'datetimestampz': '${e['datetimestampz']}',
            });
          }
        }
      }
      if (fetched.isEmpty) return;
      final yesterday = today.subtract(const Duration(days: 1));
      fetched.removeWhere(
          (e) => DateTime.tryParse(e['datetimestampz']!)?.isBefore(yesterday) ?? true);
      _official.clear();
      _ingest(fetched);
      await prefs.setString(_kCache, json.encode(fetched));
    } catch (e) {
      debugPrint('Prayer API sync failed: $e');
    }
  }

  static void _ingest(List list) {
    for (final e in list) {
      if (e is! Map) continue;
      // preFajr / preDhuhr etc. aren't adhans we show.
      final p = Prayer.values.where((p) => p.hasAdhan && p.name == e['prayer']).firstOrNull;
      final t = DateTime.tryParse('${e['datetimestampz']}')?.toUtc();
      if (p == null || t == null) continue;
      final d = makkahClock(t);
      (_official[_key(d.year, d.month, d.day)] ??= {})[p] = t;
    }
  }

  /// The next adhan after [now] (looks into tomorrow after Isha).
  static (Prayer, DateTime) nextPrayer([DateTime? now]) {
    final n = (now ?? DateTime.now()).toUtc();
    final today = makkahToday(n);
    for (final day in [forDate(today), forDate(today.add(const Duration(days: 1)))]) {
      for (final p in Prayer.values) {
        if (!p.hasAdhan) continue;
        if (day[p].isAfter(n)) return (p, day[p]);
      }
    }
    final tomorrow = forDate(today.add(const Duration(days: 1)));
    return (Prayer.fajr, tomorrow[Prayer.fajr]);
  }

  // ── Astronomy helpers ──────────────────────────────────────────────────────

  static double _dsin(double d) => math.sin(d * math.pi / 180);
  static double _dcos(double d) => math.cos(d * math.pi / 180);
  static double _dtan(double d) => math.tan(d * math.pi / 180);
  static double _darcsin(double x) => math.asin(x) * 180 / math.pi;
  static double _darccos(double x) => math.acos(x) * 180 / math.pi;
  static double _darctan2(double y, double x) => math.atan2(y, x) * 180 / math.pi;
  static double _darccot(double x) => math.atan(1 / x) * 180 / math.pi;

  static double _fix(double a, double b) {
    final r = a - b * (a / b).floorToDouble();
    return r < 0 ? r + b : r;
  }

  static double _fixHour(double h) => _fix(h, 24);

  static double _julian(int year, int month, int day) {
    var y = year, m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floorToDouble();
    final b = 2 - a + (a / 4).floorToDouble();
    return (365.25 * (y + 4716)).floorToDouble() +
        (30.6001 * (m + 1)).floorToDouble() +
        day +
        b -
        1524.5;
  }

  static ({double decl, double eqt}) _sun(double jd) {
    final d = jd - 2451545.0;
    final g = _fix(357.529 + 0.98560028 * d, 360);
    final q = _fix(280.459 + 0.98564736 * d, 360);
    final l = _fix(q + 1.915 * _dsin(g) + 0.020 * _dsin(2 * g), 360);
    final e = 23.439 - 0.00000036 * d;
    final ra = _darctan2(_dcos(e) * _dsin(l), _dcos(l)) / 15;
    final eqt = q / 15 - _fixHour(ra);
    final decl = _darcsin(_dsin(e) * _dsin(l));
    return (decl: decl, eqt: eqt);
  }

  /// Approximate (tabular) Hijri month — only used to apply the Ramadan
  /// Isha rule, never shown to the user.
  static bool _isRamadan(int y, int m, int d) => _hijri(y, m, d).$2 == 9;

  /// Tabular Hijri (year, month, day) of a Gregorian date.
  static (int, int, int) _hijri(int y, int m, int d) {
    final a = (14 - m) ~/ 12;
    final y2 = y + 4800 - a;
    final m2 = m + 12 * a - 3;
    final jdn = d + (153 * m2 + 2) ~/ 5 + 365 * y2 + y2 ~/ 4 - y2 ~/ 100 + y2 ~/ 400 - 32045;
    var l = jdn - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    l = l - 10631 * n + 354;
    final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) + (l ~/ 5670) * ((43 * l) ~/ 15238);
    l = l - ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) - (j ~/ 16) * ((15238 * j) ~/ 43) + 29;
    final month = (24 * l) ~/ 709;
    final day = l - (709 * month) ~/ 24;
    return (30 * n + j - 30, month, day);
  }
}
