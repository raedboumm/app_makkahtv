import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'app_theme.dart';
import 'pip_state.dart';
import 'screens/prayer_times_screen.dart';
import 'screens/splash_screen.dart';
import 'services/notification_service.dart';
import 'services/prayer_times.dart';
import 'services/settings_provider.dart';
import 'services/user_library.dart';

/// Phones stay in portrait; tablets (iPad) may rotate freely.
bool _isTablet() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return false;
  final view = views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  return size.shortestSide >= 600;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  appDefaultOrientations = _isTablet()
      ? DeviceOrientation.values
      : const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown];
  SystemChrome.setPreferredOrientations(appDefaultOrientations);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );

  final settings = SettingsProvider();
  final library = UserLibrary.instance..load();
  _startServices(settings);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: library),
      ],
      child: const MakkahTvApp(),
    ),
  );
}

/// Notifications + refreshing the next days of adhan alerts (they are
/// scheduled a week ahead, so every launch tops them up).
Future<void> _startServices(SettingsProvider settings) async {
  final prayerSync = PrayerTimes.syncFromApi();
  await NotificationService.instance.init();
  await prayerSync;
  await settings.ready;
  if (settings.prayerAlerts) await reschedulePrayerAlerts(settings);
}

class MakkahTvApp extends StatelessWidget {
  const MakkahTvApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final textScale = context.select<SettingsProvider, double>((s) => s.textScale);
    return MaterialApp(
      title: 'قناة مكة',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'SA'),
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeProvider.themeMode,
      home: const SplashScreen(),
      builder: (context, child) {
        // Reading size from الإعدادات, on top of the phone's own text size
        // (kept within limits so layouts stay intact).
        final mq = MediaQuery.of(context);
        final system = mq.textScaler.scale(1).clamp(1.0, 1.15).toDouble();
        final scale = (system * textScale).clamp(1.0, 1.4).toDouble();
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        );
      },
    );
  }
}
