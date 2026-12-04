// Takes the App Store screenshots on an iPhone / iPad simulator.
// Run by .github/workflows/screenshots.yml (not part of the app).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:makkah_tv/app_theme.dart';
import 'package:makkah_tv/main.dart' as app;
import 'package:makkah_tv/services/user_library.dart';
import 'package:makkah_tv/widgets/home_extras.dart';
import 'package:makkah_tv/widgets/video_card.dart';
import 'package:provider/provider.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store screenshots', (tester) async {
    // Keep going even if a picture or a layout warning shows up.
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) => debugPrint('IGNORED: ${details.exceptionAsString()}');

    Future<void> wait(int ms) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name) async {
      await wait(600);
      try {
        await binding.takeScreenshot(name);
        debugPrint('SCREENSHOT $name');
      } catch (e) {
        debugPrint('SCREENSHOT FAILED $name: $e');
      }
    }

    Future<void> step(String what, Future<void> Function() body) async {
      try {
        await body();
      } catch (e) {
        debugPrint('STEP FAILED ($what): $e');
      }
    }

    Future<void> tapTab(String label) async {
      await tester.tap(find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text(label),
      ));
      await wait(1500);
    }

    void setTheme(ThemeMode mode) {
      final ctx = tester.element(find.byType(MaterialApp));
      Provider.of<ThemeProvider>(ctx, listen: false).setMode(mode);
    }

    app.main();
    await wait(9000); // splash + live stream + lists

    // ── Dark mode ──
    setTheme(ThemeMode.dark);
    await wait(1000);
    await shot('01_home_live');

    await step('library', () async {
      await tapTab('مكتبة البرامج');
      await wait(6000);
      await shot('02_library');

      // Real episodes for المفضلة / السجل / أكمل المشاهدة.
      final videos = tester
          .widgetList<VideoCard>(find.byType(VideoCard))
          .map((c) => c.video)
          .toList();
      final lib = UserLibrary.instance;
      for (final v in videos.take(4)) {
        if (!lib.isFavorite(v.id)) lib.toggleFavorite(v);
      }
      for (final v in videos.skip(2).take(2)) {
        if (!lib.isInWatchLater(v.id)) lib.toggleWatchLater(v);
      }
      var i = 0;
      for (final v in videos.take(4)) {
        lib.recordWatched(v, lengthSec: 900);
        lib.updateProgress(v.id, [540, 300, 720, 120][i++], 900, force: true);
      }
    });

    await step('series', () async {
      await tapTab('سلاسل البرامج');
      await wait(5000);
      await shot('03_series');
    });

    await step('favorites', () async {
      await tapTab('المفضلة');
      await wait(2500);
      await shot('04_favorites');
      await tester.tap(find.textContaining('السجل ('));
      await wait(2000);
      await shot('05_history');
    });

    await step('home continue + prayer card', () async {
      await tapTab('الرئيسية');
      await wait(2000);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -420));
      await wait(2500);
      await shot('06_home_continue_watching');
    });

    await step('prayer times', () async {
      await tester.tap(find.byType(NextPrayerCard));
      await wait(2500);
      await shot('07_prayer_times');
      await tester.tap(find.byTooltip('رجوع'));
      await wait(1500);
    });

    await step('settings', () async {
      await tester.tap(find.byTooltip('القائمة').first);
      await wait(1500);
      await shot('08_menu');
      await tester.tap(find.text('الإعدادات'));
      await wait(2500);
      await shot('09_settings');
      await tester.tap(find.byTooltip('رجوع'));
      await wait(1500);
    });

    // ── Light mode ──
    await step('light mode', () async {
      setTheme(ThemeMode.light);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 2000));
      await wait(2500);
      await shot('10_home_light');
      await tapTab('مكتبة البرامج');
      await wait(2000);
      await shot('11_library_light');
      await tapTab('المفضلة');
      await wait(2000);
      await shot('12_favorites_light');
    });

    FlutterError.onError = originalOnError;
  });
}
