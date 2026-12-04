import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../models/youtube_video.dart';
import '../services/user_library.dart';
import '../services/youtube_service.dart';
import '../widgets/library_widgets.dart';
import '../widgets/menu_button.dart';
import '../widgets/video_actions.dart';
import '../widgets/video_card.dart';

/// "المفضلة" tab — the viewer's own lists, saved on the device:
/// المفضلة · المشاهدة لاحقاً · السجل.
class MyLibraryScreen extends StatelessWidget {
  final VoidCallback? onOpenMenu;

  /// Shown on empty lists ("browse the library").
  final VoidCallback? onBrowse;
  const MyLibraryScreen({super.key, this.onOpenMenu, this.onBrowse});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final subColor = isDark ? Colors.white54 : AppColors.lightTextSub;
    final lib = context.watch<UserLibrary>();

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          SizedBox(height: MediaQuery.of(context).padding.top),
          Container(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 16, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    if (onOpenMenu != null)
                      MenuButton(onPressed: onOpenMenu!)
                    else
                      const SizedBox(width: 12),
                    const Icon(Icons.favorite_rounded, color: AppColors.gold, size: 22),
                    const SizedBox(width: 10),
                    Text('المفضلة',
                        style: TextStyle(
                            color: textColor, fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                TabBar(
                  indicatorColor: AppColors.gold,
                  indicatorWeight: 3,
                  labelColor: AppColors.gold,
                  unselectedLabelColor: subColor,
                  dividerColor: Colors.transparent,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  unselectedLabelStyle: const TextStyle(fontSize: 13),
                  tabs: [
                    Tab(text: 'المفضلة (${lib.favorites.length})'),
                    Tab(text: 'لاحقاً (${lib.watchLater.length})'),
                    Tab(text: 'السجل (${lib.history.length})'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _FavoritesTab(
                  favorites: lib.favorites,
                  empty: _EmptyState(
                    icon: Icons.favorite_border_rounded,
                    title: 'لا توجد حلقات في المفضلة بعد',
                    hint: 'اضغط على ♡ فوق أي حلقة لحفظها هنا والرجوع إليها في أي وقت.',
                    onBrowse: onBrowse,
                  ),
                ),
                _VideoGridTab(
                  videos: lib.watchLater,
                  queueTitle: 'المشاهدة لاحقاً',
                  empty: _EmptyState(
                    icon: Icons.watch_later_outlined,
                    title: 'قائمة المشاهدة لاحقاً فارغة',
                    hint: 'من زر ⋮ على أي حلقة اختر «حفظ للمشاهدة لاحقاً».',
                    onBrowse: onBrowse,
                  ),
                ),
                _HistoryTab(onBrowse: onBrowse),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoGridTab extends StatelessWidget {
  final List<YouTubeVideo> videos;
  final String queueTitle;
  final Widget empty;
  const _VideoGridTab({required this.videos, required this.queueTitle, required this.empty});

  @override
  Widget build(BuildContext context) {
    if (videos.isEmpty) return empty;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      gridDelegate: libraryGridDelegate(context),
      itemCount: videos.length,
      itemBuilder: (ctx, i) => VideoCard(
        video: videos[i],
        onTap: () => openYouTubeVideo(ctx, videos[i], queue: videos, title: queueTitle),
      ),
    );
  }
}

/// المفضلة split in two: not watched yet first, then already watched
/// (any video in the history counts as watched).
class _FavoritesTab extends StatelessWidget {
  final List<YouTubeVideo> favorites;
  final Widget empty;
  const _FavoritesTab({required this.favorites, required this.empty});

  @override
  Widget build(BuildContext context) {
    if (favorites.isEmpty) return empty;
    final lib = context.watch<UserLibrary>();
    final notWatched = [for (final v in favorites) if (lib.historyFor(v.id) == null) v];
    final watched = [for (final v in favorites) if (lib.historyFor(v.id) != null) v];

    List<Widget> section(String title, IconData icon, List<YouTubeVideo> videos) => [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Icon(icon, color: AppColors.gold, size: 18),
                  const SizedBox(width: 8),
                  Text('$title (${videos.length})',
                      style: const TextStyle(
                          color: AppColors.gold, fontSize: 14, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid.builder(
              gridDelegate: libraryGridDelegate(context),
              itemCount: videos.length,
              itemBuilder: (ctx, i) => VideoCard(
                video: videos[i],
                onTap: () => openYouTubeVideo(ctx, videos[i], queue: videos, title: title),
              ),
            ),
          ),
        ];

    return CustomScrollView(
      slivers: [
        if (notWatched.isNotEmpty)
          ...section('لم تُشاهد بعد', Icons.play_circle_outline_rounded, notWatched),
        if (watched.isNotEmpty)
          ...section('تمت مشاهدتها', Icons.check_circle_outline_rounded, watched),
        const SliverToBoxAdapter(child: SizedBox(height: 90)),
      ],
    );
  }
}

// ─── History (السجل) ──────────────────────────────────────────────────────────

class _HistoryTab extends StatelessWidget {
  final VoidCallback? onBrowse;
  const _HistoryTab({this.onBrowse});

  static String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }

  static String _time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${h.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('مسح السجل'),
          content: const Text('سيتم حذف كل الحلقات من السجل ومن «أكمل المشاهدة».'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.gold, foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('مسح'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await UserLibrary.instance.clearHistory();
      if (context.mounted) showAppToast(context, 'تم مسح السجل');
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<UserLibrary>().history;
    if (history.isEmpty) {
      return _EmptyState(
        icon: Icons.history_rounded,
        title: 'السجل فارغ',
        hint: 'الحلقات التي تشاهدها تظهر هنا مع تاريخ المشاهدة، ويمكنك متابعتها من حيث توقفت.',
        onBrowse: onBrowse,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? Colors.white54 : AppColors.lightTextSub;
    final queue = [for (final h in history) h.video];

    // Build rows with a date header whenever the day changes.
    final rows = <Widget>[];
    String? lastDay;
    for (var i = 0; i < history.length; i++) {
      final h = history[i];
      final label = _dayLabel(h.watchedAt);
      if (label != lastDay) {
        lastDay = label;
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Text(label,
              style: const TextStyle(
                  color: AppColors.gold, fontSize: 13, fontWeight: FontWeight.bold)),
        ));
      }
      rows.add(_HistoryRow(
        entry: h,
        timeText: 'شوهدت ${_time(h.watchedAt)}',
        onTap: () => openYouTubeVideo(context, h.video, queue: queue, title: 'السجل'),
      ));
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 100),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('اضغط مطولاً على أي حلقة لإزالتها من السجل.',
                        style: TextStyle(color: subColor, fontSize: 11)),
                  ),
                  TextButton.icon(
                    onPressed: () => _confirmClear(context),
                    style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                    icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: const Text('مسح السجل', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            ...rows,
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final HistoryEntry entry;
  final String timeText;
  final VoidCallback onTap;
  const _HistoryRow({required this.entry, required this.timeText, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final subColor = isDark ? Colors.white54 : AppColors.lightTextSub;
    final v = entry.video;
    final status = entry.isUnfinished
        ? 'توقفت عند ${YouTubeService.formatDuration(entry.positionSec)}'
        : (entry.progress >= 0.95 ? 'اكتملت المشاهدة' : null);

    return InkWell(
      onTap: onTap,
      onLongPress: () => showVideoActions(context, v, showRemoveFromHistory: true),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 128,
                height: 72,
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
                    if (entry.progress > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: WatchProgressBar(progress: entry.progress),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: textColor, fontSize: 13, fontWeight: FontWeight.bold, height: 1.35)),
                  const SizedBox(height: 4),
                  Text(timeText, style: TextStyle(color: subColor, fontSize: 11)),
                  if (status != null)
                    Text(status,
                        style: const TextStyle(color: AppColors.gold, fontSize: 11)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'المزيد',
              icon: Icon(Icons.more_vert_rounded, color: subColor),
              onPressed: () => showVideoActions(context, v, showRemoveFromHistory: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback? onBrowse;
  const _EmptyState({required this.icon, required this.title, required this.hint, this.onBrowse});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final subColor = isDark ? Colors.white54 : AppColors.lightTextSub;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 100),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.gold.withValues(alpha: 0.12),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
              ),
              child: Icon(icon, color: AppColors.gold, size: 38),
            ),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(hint,
                textAlign: TextAlign.center,
                style: TextStyle(color: subColor, fontSize: 13, height: 1.6)),
            if (onBrowse != null) ...[
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: onBrowse,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  side: const BorderSide(color: AppColors.gold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                ),
                icon: const Icon(Icons.video_library_rounded, size: 18),
                label: const Text('تصفّح مكتبة البرامج'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
