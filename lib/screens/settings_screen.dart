import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../services/settings_provider.dart';
import '../services/user_library.dart';
import '../services/youtube_service.dart';
import '../widgets/video_actions.dart';
import 'prayer_times_screen.dart';

/// الإعدادات — theme, reading size, alerts and stored data.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<bool> _confirm(BuildContext context, String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.gold, foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  Future<void> _clearCache(BuildContext context) async {
    final ok = await _confirm(
      context,
      'مسح الذاكرة المؤقتة',
      'سيتم حذف الصور والبيانات المحفوظة مؤقتاً لتسريع التطبيق، وستُحمّل من جديد عند الحاجة. '
          'لن تتأثر المفضلة أو السجل.',
    );
    if (!ok) return;
    try {
      await DefaultCacheManager().emptyCache();
    } catch (_) {}
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    await YouTubeService.clearCache();
    if (context.mounted) showAppToast(context, 'تم مسح الذاكرة المؤقتة');
  }

  Future<void> _clearHistory(BuildContext context) async {
    final ok = await _confirm(context, 'مسح سجل المشاهدة',
        'سيتم حذف كل الحلقات من السجل ومن «أكمل المشاهدة».');
    if (!ok) return;
    await UserLibrary.instance.clearHistory();
    if (context.mounted) showAppToast(context, 'تم مسح سجل المشاهدة');
  }

  Future<void> _clearSearches(BuildContext context) async {
    UserLibrary.instance.clearSearches();
    showAppToast(context, 'تم مسح سجل البحث');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final subColor = isDark ? Colors.white60 : AppColors.lightTextSub;
    final theme = context.watch<ThemeProvider>();
    final settings = context.watch<SettingsProvider>();
    final lib = context.watch<UserLibrary>();

    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6, bottom: 8),
                child: Text(title,
                    style: const TextStyle(
                        color: AppColors.gold, fontSize: 13, fontWeight: FontWeight.bold)),
              ),
              Container(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.25)),
                ),
                child: Column(children: children),
              ),
            ],
          ),
        );

    Widget divider() => Divider(height: 1, indent: 56, color: AppColors.gold.withValues(alpha: 0.15));

    Widget tile({
      required IconData icon,
      required String title,
      String? subtitle,
      Widget? trailing,
      VoidCallback? onTap,
      Color? iconColor,
    }) =>
        ListTile(
          leading: Icon(icon, color: iconColor ?? AppColors.gold),
          title: Text(title, style: TextStyle(color: textColor, fontSize: 15)),
          subtitle: subtitle == null
              ? null
              : Text(subtitle, style: TextStyle(color: subColor, fontSize: 12)),
          trailing: trailing ??
              (onTap == null
                  ? null
                  : Icon(Icons.chevron_left_rounded, color: subColor)),
          onTap: onTap,
        );

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        title: const Text('الإعدادات'),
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
              // ── Appearance ──
              section('المظهر', [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.palette_outlined, color: AppColors.gold),
                          const SizedBox(width: 16),
                          Text('الوضع الافتراضي', style: TextStyle(color: textColor, fontSize: 15)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_rounded),
                                label: Text('نهاري')),
                            ButtonSegment(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_rounded),
                                label: Text('ليلي')),
                            ButtonSegment(
                                value: ThemeMode.system,
                                icon: Icon(Icons.phone_iphone_rounded),
                                label: Text('تلقائي')),
                          ],
                          selected: {theme.themeMode},
                          showSelectedIcon: false,
                          onSelectionChanged: (v) => theme.setMode(v.first),
                          style: SegmentedButton.styleFrom(
                            selectedBackgroundColor: AppColors.gold,
                            selectedForegroundColor: Colors.black,
                            foregroundColor: textColor,
                            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('«تلقائي» يتبع إعداد الوضع الليلي في هاتفك.',
                          style: TextStyle(color: subColor, fontSize: 11)),
                    ],
                  ),
                ),
              ]),

              // ── Reading size ──
              section('حجم الخط', [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.text_fields_rounded, color: AppColors.gold),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text('حجم النصوص في التطبيق',
                                style: TextStyle(color: textColor, fontSize: 15)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<TextSize>(
                          segments: [
                            for (final t in TextSize.values)
                              ButtonSegment(value: t, label: Text(t.label)),
                          ],
                          selected: {settings.textSize},
                          showSelectedIcon: false,
                          onSelectionChanged: (v) => settings.setTextSize(v.first),
                          style: SegmentedButton.styleFrom(
                            selectedBackgroundColor: AppColors.gold,
                            selectedForegroundColor: Colors.black,
                            foregroundColor: textColor,
                            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Live preview
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface2 : AppColors.lightSurface2,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('معاينة: آية وتفسير | قناة مكة',
                                style: TextStyle(
                                    color: textColor, fontSize: 14, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            Text('هكذا ستظهر عناوين الحلقات ووصفها في التطبيق.',
                                style: TextStyle(color: subColor, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ]),

              // ── Notifications ──
              section('التنبيهات', [
                SwitchListTile(
                  value: settings.prayerAlerts,
                  onChanged: (v) => setPrayerAlertsEnabled(context, v),
                  activeThumbColor: AppColors.gold,
                  secondary: const Icon(Icons.mosque_rounded, color: AppColors.gold),
                  title: Text('تنبيه الأذان', style: TextStyle(color: textColor, fontSize: 15)),
                  subtitle: Text('بتوقيت مكة المكرمة',
                      style: TextStyle(color: subColor, fontSize: 12)),
                ),
                divider(),
                tile(
                  icon: Icons.access_time_rounded,
                  title: 'مواقيت الصلاة',
                  subtitle: 'المواقيت وموعد التنبيه لكل صلاة',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrayerTimesScreen()),
                  ),
                ),
              ]),

              // ── Data ──
              section('البيانات', [
                tile(
                  icon: Icons.history_rounded,
                  title: 'مسح سجل المشاهدة',
                  subtitle: '${lib.history.length} حلقة في السجل',
                  onTap: lib.history.isEmpty ? null : () => _clearHistory(context),
                ),
                divider(),
                tile(
                  icon: Icons.manage_search_rounded,
                  title: 'مسح سجل البحث',
                  onTap: lib.recentSearches.isEmpty ? null : () => _clearSearches(context),
                ),
                divider(),
                tile(
                  icon: Icons.cleaning_services_outlined,
                  title: 'مسح الذاكرة المؤقتة',
                  subtitle: 'الصور وقوائم الفيديو المحفوظة مؤقتاً',
                  onTap: () => _clearCache(context),
                ),
              ]),

              // ── About ──
              section('حول التطبيق', [
                tile(
                  icon: Icons.info_outline_rounded,
                  title: 'قناة مكة الفضائية',
                  subtitle: 'البث المباشر من المسجد الحرام ومكتبة برامج القناة.\n'
                      'المفضلة والسجل محفوظة على جهازك فقط.',
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
