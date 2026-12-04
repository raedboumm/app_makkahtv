import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'prayer_times.dart';

/// Local notifications (scheduled on the phone, no server): the prayer
/// alert before each prayer, at Makkah time.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  // Program reminders were removed; old ones (test builds) are cleared once.
  static const _kReminders = 'program_reminders_v1';

  /// Ids 1000–1099: prayer alerts for the coming days. (2000+ was used by
  /// the removed program reminders.)
  static const _prayerIdBase = 1000;
  static const _prayerIdEnd = 1099;
  static const _programIdBase = 2000;

  /// How many days of prayer alerts are kept scheduled (refreshed on every
  /// app launch). 7 × 5 = 35 alerts, under iOS's limit of 64 pending.
  static const _prayerDays = 7;

  static const _prayerChannel = AndroidNotificationDetails(
    'prayer_alerts',
    'تنبيهات الأذان',
    channelDescription: 'تنبيه بموعد الأذان في مكة المكرمة',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const _iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBanner: true,
    presentList: true,
    presentSound: true,
  );

  Future<void> init() async {
    if (_initialized) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Permission is asked only when the user turns an alert on.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      await _clearOldProgramReminders();
      _initialized = true;
    } catch (e) {
      debugPrint('Notifications init failed: $e');
    }
  }

  /// Asks the system for permission (iOS / Android 13+). Returns true when
  /// notifications are allowed.
  Future<bool> requestPermission() async {
    await init();
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        return await ios?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return await android?.requestNotificationsPermission() ?? true;
      }
    } catch (e) {
      debugPrint('Notification permission failed: $e');
    }
    return false;
  }

  NotificationDetails _details(AndroidNotificationDetails android) =>
      NotificationDetails(android: android, iOS: _iosDetails);

  tz.TZDateTime _at(DateTime instant) => tz.TZDateTime.from(instant.toUtc(), tz.UTC);

  // ── Prayer alerts ──────────────────────────────────────────────────────────

  /// Re-creates the prayer alerts for the next days. Call on app launch and
  /// whenever a prayer setting changes. [enabled] = false removes them all.
  Future<void> schedulePrayerAlerts({
    required bool enabled,
    required int leadMinutes,
    required Set<String> disabledPrayers,
  }) async {
    await init();
    if (!_initialized) return;
    try {
      await _cancelRange(_prayerIdBase, _prayerIdEnd);
      if (!enabled) return;

      final now = DateTime.now().toUtc();
      final today = PrayerTimes.makkahToday(now);
      for (var day = 0; day < _prayerDays; day++) {
        final times = PrayerTimes.forDate(today.add(Duration(days: day)));
        for (final p in Prayer.values) {
          if (!p.hasAdhan || disabledPrayers.contains(p.name)) continue;
          final fireAt = times[p].subtract(Duration(minutes: leadMinutes));
          if (!fireAt.isAfter(now)) continue;
          final title = leadMinutes == 0
              ? 'حان الآن موعد صلاة ${p.arabic}'
              : 'صلاة ${p.arabic} بعد $leadMinutes ${leadMinutes > 10 ? 'دقيقة' : 'دقائق'}';
          await _plugin.zonedSchedule(
            id: _prayerIdBase + day * 10 + p.index,
            title: title,
            body: 'حسب توقيت مكة المكرمة - المسجد الحرام',
            scheduledDate: _at(fireAt),
            notificationDetails: _details(_prayerChannel),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      }
    } catch (e) {
      debugPrint('Scheduling prayer alerts failed: $e');
    }
  }

  /// Cancels reminders left by earlier test builds (feature removed).
  Future<void> _clearOldProgramReminders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey(_kReminders)) return;
      await _cancelRange(_programIdBase, _programIdBase + 24 * 60);
      await prefs.remove(_kReminders);
    } catch (_) {}
  }

  Future<void> _cancelRange(int from, int to) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= from && p.id <= to) await _plugin.cancel(id: p.id);
    }
  }
}
