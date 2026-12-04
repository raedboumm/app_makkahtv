import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../screens/prayer_times_screen.dart';
import '../services/prayer_times.dart';
import '../services/settings_provider.dart';
import '../services/user_library.dart';
import 'video_card.dart';

// New home sections: أكمل المشاهدة, مواقيت الصلاة.

/// Section title in the same style as the other home sections
/// (Makkah logo circle + bold title), with an optional action on the end.
class HomeSectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const HomeSectionTitle({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 16, 0),
      child: Row(
        children: [
          ColorFiltered(
            colorFilter: ColorFilter.mode(textColor, BlendMode.srcIn),
            child: Image.asset(
              'assets/images/makkah-logo cicle.png',
              height: 42,
              errorBuilder: (_, _, _) => Container(
                width: 4,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

// ─── أكمل المشاهدة ───────────────────────────────────────────────────────────

class ContinueWatchingSection extends StatelessWidget {
  const ContinueWatchingSection({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<UserLibrary>().continueWatching;
    if (items.isEmpty) return const SizedBox.shrink();

    final width = MediaQuery.sizeOf(context).width;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final cardW = (width * 0.62).clamp(220.0, 300.0).toDouble();
    final cardH = cardW * 9 / 16 + 62 * scale + 8;
    final queue = [for (final h in items) h.video];

    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const HomeSectionTitle(title: 'أكمل المشاهدة'),
          const SizedBox(height: 16),
          SizedBox(
            height: cardH,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (ctx, i) => SizedBox(
                width: cardW,
                child: _ContinueCard(
                  entry: items[i],
                  onTap: () => openYouTubeVideo(ctx, items[i].video,
                      queue: queue, title: 'أكمل المشاهدة'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  final HistoryEntry entry;
  final VoidCallback onTap;
  const _ContinueCard({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final subColor = isDark ? Colors.white54 : AppColors.lightTextSub;
    final v = entry.video;
    final left = entry.lengthSec - entry.positionSec;
    final leftText = left >= 60 ? 'متبقٍ ${(left / 60).ceil()} د' : 'متبقٍ أقل من دقيقة';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  v.thumbnail.isEmpty
                      ? const ColoredBox(color: AppColors.darkSurface2)
                      : CachedNetworkImage(
                          imageUrl: v.thumbnail,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) =>
                              const ColoredBox(color: AppColors.darkSurface2),
                        ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x99000000)],
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.5),
                        border: Border.all(color: AppColors.gold, width: 1.5),
                      ),
                      child: const Icon(Icons.play_arrow_rounded, color: AppColors.gold, size: 28),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: WatchProgressBar(progress: entry.progress, height: 4),
                  ),
                  // Small close badge: drops the video from أكمل المشاهدة.
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: Semantics(
                      button: true,
                      label: 'إزالة من أكمل المشاهدة',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => UserLibrary.instance.removeFromHistory(v.id),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              // Same look as the "العودة للبث المباشر" button.
                              color: Colors.black.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.livePulse),
                            ),
                            child: const Text('إغلاق',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(v.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: textColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              height: 1.35)),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.timelapse_rounded, size: 12, color: AppColors.gold),
                        const SizedBox(width: 4),
                        Text(leftText, style: TextStyle(color: subColor, fontSize: 10)),
                        const Spacer(),
                        Text('${(entry.progress * 100).round()}%',
                            style: const TextStyle(
                                color: AppColors.gold, fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── مواقيت الصلاة (next prayer card) ───────────────────────────────────────

class NextPrayerCard extends StatefulWidget {
  const NextPrayerCard({super.key});

  @override
  State<NextPrayerCard> createState() => _NextPrayerCardState();
}

class _NextPrayerCardState extends State<NextPrayerCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Refresh the countdown every 30 s.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final alertsOn = context.select<SettingsProvider, bool>((s) => s.prayerAlerts);
    final now = DateTime.now().toUtc();
    final (next, at) = PrayerTimes.nextPrayer(now);
    final todayDate = PrayerTimes.makkahToday(now);
    final today = PrayerTimes.forDate(todayDate);
    final yesterday = PrayerTimes.forDate(todayDate.subtract(const Duration(days: 1)));

    // Last adhan before now, for the progress bar (yesterday's Isha before Fajr).
    var prev = yesterday[Prayer.isha];
    for (final p in Prayer.values) {
      if (p.hasAdhan && !today[p].isAfter(now)) prev = today[p];
    }
    final span = at.difference(prev).inSeconds;
    final progress = span <= 0 ? 0.0 : (now.difference(prev).inSeconds / span).clamp(0.0, 1.0);

    final leftMin = (at.difference(now).inSeconds + 59) ~/ 60;
    final countdown =
        '${(leftMin ~/ 60).toString().padLeft(2, '0')}:${(leftMin % 60).toString().padLeft(2, '0')}';
    final nextIsToday = _sameDay(at, today);

    final subColor = isDark ? Colors.white60 : AppColors.lightTextSub;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final accent = isDark ? AppColors.goldLight : AppColors.goldDim;
    const tabular = [FontFeature.tabularFigures()];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PrayerTimesScreen()),
          ),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: isDark
                    ? const [Color(0xFF3A2700), Color(0xFF1E160A), Color(0xFF141414)]
                    : const [Color(0xFFFFEFC2), Color(0xFFFFF8E6), Color(0xFFFFFFFF)],
              ),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.gold.withValues(alpha: isDark ? 0.12 : 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  // Faint mosque watermark in the corner.
                  PositionedDirectional(
                    end: -18,
                    top: -10,
                    child: Icon(Icons.mosque_rounded,
                        size: 130, color: AppColors.gold.withValues(alpha: isDark ? 0.08 : 0.10)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header: location chip + alerts state.
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.location_on_rounded, size: 13, color: AppColors.gold),
                                  const SizedBox(width: 4),
                                  Text('مواقيت الصلاة · مكة المكرمة',
                                      style: TextStyle(
                                          color: accent, fontSize: 11, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              alertsOn
                                  ? Icons.notifications_active_rounded
                                  : Icons.notifications_off_outlined,
                              color: alertsOn ? AppColors.gold : subColor,
                              size: 18,
                              semanticLabel:
                                  alertsOn ? 'تنبيهات الأذان مفعّلة' : 'تنبيهات الأذان متوقفة',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        // Hero: next prayer + countdown.
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('الصلاة القادمة',
                                      style: TextStyle(color: subColor, fontSize: 12)),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(_prayerIcon(next), color: AppColors.gold, size: 24),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(next.arabic,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                color: textColor,
                                                fontSize: 26,
                                                fontWeight: FontWeight.w800,
                                                height: 1.2)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${nextIsToday ? 'الأذان' : 'غداً'} ${PrayerTimes.format(at)}',
                                    style: TextStyle(
                                        color: accent,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: tabular),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('متبقٍ', style: TextStyle(color: subColor, fontSize: 11)),
                                Text(countdown,
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                        color: AppColors.gold,
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800,
                                        height: 1.15,
                                        fontFeatures: tabular)),
                                Text('ساعة : دقيقة',
                                    style: TextStyle(color: subColor, fontSize: 9)),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            color: AppColors.gold,
                            backgroundColor: AppColors.gold.withValues(alpha: 0.15),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Today's five prayers.
                        Row(
                          children: [
                            for (final p in Prayer.values)
                              if (p.hasAdhan)
                                Expanded(
                                  child: _MiniTime(
                                    name: p.arabic,
                                    icon: _prayerIcon(p),
                                    time: PrayerTimes.format(today[p]),
                                    highlighted: p == next && nextIsToday,
                                    passed: !today[p].isAfter(now),
                                  ),
                                ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static IconData _prayerIcon(Prayer p) => switch (p) {
        Prayer.fajr => Icons.wb_twilight_rounded,
        Prayer.sunrise => Icons.wb_sunny_outlined,
        Prayer.dhuhr => Icons.light_mode_rounded,
        Prayer.asr => Icons.wb_sunny_outlined,
        Prayer.maghrib => Icons.nights_stay_outlined,
        Prayer.isha => Icons.dark_mode_rounded,
      };

  static bool _sameDay(DateTime instant, PrayerDay day) {
    final t = PrayerTimes.makkahClock(instant);
    return t.year == day.date.year && t.month == day.date.month && t.day == day.date.day;
  }
}

class _MiniTime extends StatelessWidget {
  final String name;
  final IconData icon;
  final String time;
  final bool highlighted;
  final bool passed;
  const _MiniTime({
    required this.name,
    required this.icon,
    required this.time,
    this.highlighted = false,
    this.passed = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? Colors.white : AppColors.lightText;
    final sub = isDark ? Colors.white60 : AppColors.lightTextSub;
    final dim = sub.withValues(alpha: 0.5);
    final parts = time.split(' ');

    final Color fg, labelColor, iconColor;
    if (highlighted) {
      fg = labelColor = iconColor = AppColors.lightText;
    } else if (passed) {
      fg = labelColor = iconColor = dim;
    } else {
      fg = base;
      labelColor = sub;
      iconColor = AppColors.gold;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2.5),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: highlighted
            ? AppColors.gold
            : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(12),
        border: highlighted ? null : Border.all(color: AppColors.gold.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(height: 4),
          Text(name,
              maxLines: 1,
              style: TextStyle(
                  color: labelColor,
                  fontSize: 11,
                  fontWeight: highlighted ? FontWeight.bold : FontWeight.w500)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(parts.first,
                style: TextStyle(
                    color: fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
          if (parts.length > 1)
            Text(parts[1], style: TextStyle(color: labelColor, fontSize: 9)),
        ],
      ),
    );
  }
}
