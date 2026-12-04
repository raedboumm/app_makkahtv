import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../services/notification_service.dart';
import '../services/prayer_times.dart';
import '../services/settings_provider.dart';
import '../widgets/video_actions.dart';

/// Turns the adhan alerts on/off. Asks the system for permission first and
/// re-schedules the alerts. Shared by this screen and the settings page.
Future<void> setPrayerAlertsEnabled(BuildContext context, bool on) async {
  final settings = context.read<SettingsProvider>();
  if (on) {
    final allowed = await NotificationService.instance.requestPermission();
    if (!allowed) {
      if (context.mounted) {
        showAppToast(context, 'فعّل الإشعارات للتطبيق من إعدادات الهاتف لاستلام تنبيه الأذان',
            icon: Icons.notifications_off_rounded);
      }
      return;
    }
  }
  await settings.setPrayerAlerts(on);
  await reschedulePrayerAlerts(settings);
  if (context.mounted) {
    showAppToast(
      context,
      on ? 'تم تفعيل تنبيه الأذان بتوقيت مكة المكرمة' : 'تم إيقاف تنبيه الأذان',
      icon: on ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
    );
  }
}

Future<void> reschedulePrayerAlerts(SettingsProvider s) =>
    NotificationService.instance.schedulePrayerAlerts(
      enabled: s.prayerAlerts,
      leadMinutes: s.prayerLeadMinutes,
      disabledPrayers: s.disabledPrayers,
    );

/// مواقيت الصلاة في مكة المكرمة — today's times (Umm al-Qura), a countdown
/// to the next adhan and the adhan alert settings.
class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  Timer? _ticker;
  int _dayOffset = 0; // 0 = today, 1 = tomorrow

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _countdown(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final subColor = isDark ? Colors.white60 : AppColors.lightTextSub;
    final settings = context.watch<SettingsProvider>();

    final now = DateTime.now();
    final (next, nextAt) = PrayerTimes.nextPrayer(now);
    final date = PrayerTimes.makkahToday(now).add(Duration(days: _dayOffset));
    final day = PrayerTimes.forDate(date);
    final makkahNow = PrayerTimes.makkahClock(now);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_ios_rounded, size: 20),
          tooltip: 'رجوع',
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              // ── Next prayer + countdown ──
              Container(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0xFF3A2400), Color(0xFF141414)],
                  ),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
                ),
                child: Column(
                  children: [
                    Image.asset(
                      'assets/images/makkah-logo.png',
                      height: 48,
                      color: Colors.white,
                      colorBlendMode: BlendMode.srcIn,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.mosque_rounded, color: AppColors.gold, size: 40),
                    ),
                    const SizedBox(height: 10),
                    const Text('الصلاة القادمة في مكة المكرمة',
                        style: TextStyle(color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 6),
                    Text(next.arabic,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
                    Text(PrayerTimes.format(nextAt),
                        style: const TextStyle(
                            color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(_countdown(nextAt.difference(now.toUtc())),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                fontFeatures: [FontFeature.tabularFigures()])),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'الوقت الآن في مكة: ${PrayerTimes.format(now)}',
                      style: const TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ── Today / tomorrow ──
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('اليوم')),
                  ButtonSegment(value: 1, label: Text('غداً')),
                ],
                selected: {_dayOffset},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _dayOffset = v.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.gold,
                  selectedForegroundColor: Colors.black,
                  foregroundColor: textColor,
                  side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
                ),
              ),
              const SizedBox(height: 12),

              // ── Times table ──
              Container(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    for (final p in Prayer.values)
                      _PrayerRow(
                        prayer: p,
                        time: PrayerTimes.format(day[p]),
                        isNext: _dayOffset == 0 && p == next &&
                            PrayerTimes.makkahClock(nextAt).day == makkahNow.day,
                        isPast: _dayOffset == 0 && day[p].isBefore(now.toUtc()),
                        alertOn: settings.prayerAlerts &&
                            p.hasAdhan &&
                            settings.isPrayerEnabled(p.name),
                        onToggleAlert: (p.hasAdhan && settings.prayerAlerts)
                            ? () async {
                                final s = context.read<SettingsProvider>();
                                await s.setPrayerEnabled(p.name, !s.isPrayerEnabled(p.name));
                                await reschedulePrayerAlerts(s);
                              }
                            : null,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ── Alert settings ──
              Container(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      value: settings.prayerAlerts,
                      onChanged: (v) => setPrayerAlertsEnabled(context, v),
                      activeThumbColor: AppColors.gold,
                      secondary: const Icon(Icons.notifications_active_rounded, color: AppColors.gold),
                      title: Text('تنبيه الأذان',
                          style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                      subtitle: Text('إشعار عند موعد كل أذان بتوقيت مكة المكرمة',
                          style: TextStyle(color: subColor, fontSize: 12)),
                    ),
                    if (settings.prayerAlerts) ...[
                      Divider(height: 1, color: AppColors.gold.withValues(alpha: 0.2)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('موعد التنبيه',
                                style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final m in SettingsProvider.leadChoices)
                                  ChoiceChip(
                                    label: Text(m == 0
                                        ? 'عند الأذان'
                                        : (m > 10 ? 'قبل $m دقيقة' : 'قبل $m دقائق')),
                                    selected: settings.prayerLeadMinutes == m,
                                    showCheckmark: false,
                                    selectedColor: AppColors.gold,
                                    labelStyle: TextStyle(
                                      color: settings.prayerLeadMinutes == m ? Colors.black : textColor,
                                      fontSize: 12,
                                    ),
                                    side: BorderSide(color: AppColors.gold.withValues(alpha: 0.4)),
                                    onSelected: (_) async {
                                      final s = context.read<SettingsProvider>();
                                      await s.setPrayerLeadMinutes(m);
                                      await reschedulePrayerAlerts(s);
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text('اضغط على الجرس بجانب أي صلاة لإيقاف تنبيهها فقط.',
                                style: TextStyle(color: subColor, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'تُحسب المواقيت على الجهاز وفق تقويم أم القرى المعتمد في المملكة العربية السعودية، '
                'وتُعرض بتوقيت مكة المكرمة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: subColor, fontSize: 11, height: 1.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  final Prayer prayer;
  final String time;
  final bool isNext;
  final bool isPast;
  final bool alertOn;
  final VoidCallback? onToggleAlert;
  const _PrayerRow({
    required this.prayer,
    required this.time,
    required this.isNext,
    required this.isPast,
    required this.alertOn,
    this.onToggleAlert,
  });

  IconData get _icon => switch (prayer) {
        Prayer.fajr => Icons.dark_mode_outlined,
        Prayer.sunrise => Icons.wb_sunny_outlined,
        Prayer.dhuhr => Icons.wb_sunny_rounded,
        Prayer.asr => Icons.light_mode_rounded,
        Prayer.maghrib => Icons.nightlight_round,
        Prayer.isha => Icons.bedtime_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final dim = isPast && !isNext;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isNext ? AppColors.gold.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isNext ? AppColors.gold : Colors.transparent),
      ),
      child: Row(
        children: [
          Icon(_icon, color: AppColors.gold.withValues(alpha: dim ? 0.5 : 1), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(prayer.arabic,
                style: TextStyle(
                  color: textColor.withValues(alpha: dim ? 0.55 : 1),
                  fontSize: 16,
                  fontWeight: isNext ? FontWeight.bold : FontWeight.w600,
                )),
          ),
          Text(time,
              style: TextStyle(
                color: isNext ? AppColors.gold : textColor.withValues(alpha: dim ? 0.55 : 1),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              )),
          SizedBox(
            width: 44,
            child: prayer.hasAdhan
                ? IconButton(
                    tooltip: alertOn ? 'إيقاف تنبيه هذه الصلاة' : 'تشغيل تنبيه هذه الصلاة',
                    onPressed: onToggleAlert,
                    icon: Icon(
                      alertOn ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
                      size: 20,
                      color: alertOn ? AppColors.gold : textColor.withValues(alpha: 0.35),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
