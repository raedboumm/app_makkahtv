import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app_theme.dart';
import '../models/youtube_video.dart';
import '../services/user_library.dart';

// Shared video actions: ❤️ favorite, 🕒 watch later, share as an image card.

/// Short confirmation at the bottom of the screen.
void showAppToast(BuildContext context, String text, {IconData? icon}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
        backgroundColor: const Color(0xFF2A2214),
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
        ),
        content: Row(
          children: [
            Icon(icon ?? Icons.check_circle_rounded, color: AppColors.gold, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
}

void toggleFavoriteWithToast(BuildContext context, YouTubeVideo v) {
  final added = UserLibrary.instance.toggleFavorite(v);
  showAppToast(
    context,
    added ? 'أضيفت إلى المفضلة' : 'أزيلت من المفضلة',
    icon: added ? Icons.favorite_rounded : Icons.heart_broken_rounded,
  );
}

void toggleWatchLaterWithToast(BuildContext context, YouTubeVideo v) {
  final added = UserLibrary.instance.toggleWatchLater(v);
  showAppToast(
    context,
    added ? 'أضيفت إلى المشاهدة لاحقاً' : 'أزيلت من المشاهدة لاحقاً',
    icon: added ? Icons.watch_later_rounded : Icons.watch_later_outlined,
  );
}

/// Round ❤️ button drawn over a thumbnail.
class FavoriteHeartButton extends StatelessWidget {
  final YouTubeVideo video;
  final double size;
  const FavoriteHeartButton({super.key, required this.video, this.size = 30});

  @override
  Widget build(BuildContext context) {
    final fav = context.select<UserLibrary, bool>((l) => l.isFavorite(video.id));
    return Semantics(
      button: true,
      label: fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => toggleFavoriteWithToast(context, video),
        child: Padding(
          padding: const EdgeInsets.all(4), // bigger touch target
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: fav ? 0.7 : 0.45),
              border: Border.all(
                color: fav ? AppColors.gold : Colors.white24,
                width: 1,
              ),
            ),
            child: Icon(
              fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: fav ? AppColors.gold : Colors.white,
              size: size * 0.55,
            ),
          ),
        ),
      ),
    );
  }
}

/// Round "⋮" button over a thumbnail → [showVideoActions].
class MoreActionsButton extends StatelessWidget {
  final YouTubeVideo video;
  final double size;
  final bool showRemoveFromHistory;
  const MoreActionsButton({
    super.key,
    required this.video,
    this.size = 30,
    this.showRemoveFromHistory = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'المزيد من الخيارات',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showVideoActions(context, video,
            showRemoveFromHistory: showRemoveFromHistory),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.45),
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(Icons.more_vert_rounded, color: Colors.white, size: size * 0.6),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with every action for [video].
Future<void> showVideoActions(
  BuildContext context,
  YouTubeVideo video, {
  bool showRemoveFromHistory = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _VideoActionsSheet(
      video: video,
      showRemoveFromHistory: showRemoveFromHistory,
      hostContext: context,
    ),
  );
}

class _VideoActionsSheet extends StatelessWidget {
  final YouTubeVideo video;
  final bool showRemoveFromHistory;

  /// The screen that opened the sheet (toasts are shown there).
  final BuildContext hostContext;
  const _VideoActionsSheet({
    required this.video,
    required this.showRemoveFromHistory,
    required this.hostContext,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.lightText;
    final lib = context.watch<UserLibrary>();
    final fav = lib.isFavorite(video.id);
    final later = lib.isInWatchLater(video.id);

    Widget action(IconData icon, String label, VoidCallback onTap, {Color? color}) => ListTile(
          leading: Icon(icon, color: color ?? AppColors.gold),
          title: Text(label, style: TextStyle(color: textColor, fontSize: 15)),
          onTap: onTap,
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: AppColors.gold.withValues(alpha: 0.4))),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 96,
                        height: 54,
                        child: video.thumbnail.isEmpty
                            ? const ColoredBox(color: AppColors.darkSurface2)
                            : CachedNetworkImage(
                                imageUrl: video.thumbnail,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) =>
                                    const ColoredBox(color: AppColors.darkSurface2),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        video.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: textColor, fontSize: 14, fontWeight: FontWeight.bold, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: AppColors.gold.withValues(alpha: 0.2), height: 1),
              action(
                fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                () {
                  Navigator.pop(context);
                  toggleFavoriteWithToast(hostContext, video);
                },
              ),
              action(
                later ? Icons.watch_later_rounded : Icons.watch_later_outlined,
                later ? 'إزالة من المشاهدة لاحقاً' : 'حفظ للمشاهدة لاحقاً',
                () {
                  Navigator.pop(context);
                  toggleWatchLaterWithToast(hostContext, video);
                },
              ),
              action(Icons.ios_share_rounded, 'مشاركة الحلقة', () {
                Navigator.pop(context);
                showShareCard(hostContext, video);
              }),
              if (showRemoveFromHistory)
                action(Icons.delete_outline_rounded, 'إزالة من السجل', () {
                  Navigator.pop(context);
                  UserLibrary.instance.removeFromHistory(video.id);
                  showAppToast(hostContext, 'أزيلت من السجل', icon: Icons.delete_outline_rounded);
                }, color: Colors.redAccent),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Share as an image card ──────────────────────────────────────────────────

/// Shows a preview of the episode card, then shares it (image + link)
/// through the system share sheet.
Future<void> showShareCard(BuildContext context, YouTubeVideo video) async {
  // Make sure the thumbnail is ready, so the captured card isn't blank.
  if (video.thumbnail.isNotEmpty) {
    try {
      await precacheImage(CachedNetworkImageProvider(video.thumbnail), context);
    } catch (_) {}
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ShareCardSheet(video: video),
  );
}

class _ShareCardSheet extends StatefulWidget {
  final YouTubeVideo video;
  const _ShareCardSheet({required this.video});

  @override
  State<_ShareCardSheet> createState() => _ShareCardSheetState();
}

class _ShareCardSheetState extends State<_ShareCardSheet> {
  final _cardKey = GlobalKey();
  final _buttonKey = GlobalKey();
  bool _busy = false;

  String get _shareText =>
      '${widget.video.title}\n'
      'https://youtu.be/${widget.video.id}\n\n'
      'شاهد قناة مكة الفضائية على التطبيق';

  /// Where the share sheet points from — required on iPad, where the system
  /// share sheet is a popover (sharing without it crashes on iPad).
  Rect _origin() {
    final box = _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      return box.localToGlobal(Offset.zero) & box.size;
    }
    final size = MediaQuery.sizeOf(context);
    return Rect.fromCenter(center: size.center(Offset.zero), width: 1, height: 1);
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    final origin = _origin();
    try {
      final boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('card not ready');
      final image = await boundary.toImage(pixelRatio: 3.4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('no image data');
      final file = XFile.fromData(
        data.buffer.asUint8List(),
        mimeType: 'image/png',
        name: 'makkah_tv_${widget.video.id}.png',
      );
      await Share.shareXFiles(
        [file],
        text: _shareText,
        sharePositionOrigin: origin,
      );
    } catch (e) {
      debugPrint('Share card failed, sharing the link only: $e');
      try {
        await Share.share(_shareText, sharePositionOrigin: origin);
      } catch (_) {}
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                Text('مشاركة الحلقة',
                    style: TextStyle(
                        color: isDark ? Colors.white : AppColors.lightText,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: RepaintBoundary(
                      key: _cardKey,
                      // The card always uses its own fixed text size, so the
                      // shared image looks the same whatever the app setting.
                      child: MediaQuery(
                        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                        child: ShareCard(video: widget.video),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: _buttonKey,
                    onPressed: _busy ? null : _share,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.ios_share_rounded),
                    label: const Text('مشاركة',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The image that gets shared: logo, thumbnail, title, channel line.
class ShareCard extends StatelessWidget {
  final YouTubeVideo video;
  const ShareCard({super.key, required this.video});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2E1A00), Color(0xFF0D0D0D)],
          ),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: 1.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/makkah-logo.png',
              height: 54,
              color: Colors.white,
              colorBlendMode: BlendMode.srcIn,
              errorBuilder: (_, _, _) => const Text('قناة مكة',
                  style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (video.thumbnail.isNotEmpty)
                      Image(
                        image: CachedNetworkImageProvider(video.thumbnail),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.darkSurface2),
                      )
                    else
                      const ColoredBox(color: AppColors.darkSurface2),
                    Center(
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.55),
                          border: Border.all(color: AppColors.gold, width: 1.5),
                        ),
                        child: const Icon(Icons.play_arrow_rounded, color: AppColors.gold, size: 30),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              video.title,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Container(height: 1, color: AppColors.gold.withValues(alpha: 0.35)),
            const SizedBox(height: 10),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.live_tv_rounded, color: AppColors.gold, size: 16),
                SizedBox(width: 6),
                Text('قناة مكة الفضائية · شاهد على التطبيق',
                    style: TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
