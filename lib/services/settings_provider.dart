import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reading size for the whole app (titles, descriptions, lists…).
enum TextSize { normal, large, extraLarge }

extension TextSizeInfo on TextSize {
  String get label => switch (this) {
        TextSize.normal => 'عادي',
        TextSize.large => 'كبير',
        TextSize.extraLarge => 'كبير جداً',
      };

  double get scale => switch (this) {
        TextSize.normal => 1.0,
        TextSize.large => 1.15,
        TextSize.extraLarge => 1.3,
      };
}

/// App settings saved on the device: reading size and prayer alerts.
/// (Theme lives in ThemeProvider; saved videos in UserLibrary.)
class SettingsProvider extends ChangeNotifier {
  static const _kTextSize = 'settings_text_size';
  static const _kPrayerAlerts = 'settings_prayer_alerts';
  static const _kPrayerLead = 'settings_prayer_lead_minutes';
  static const _kDisabledPrayers = 'settings_prayer_disabled';

  /// Minutes-before choices offered for the adhan alert.
  static const leadChoices = [0, 5, 10, 15];

  TextSize _textSize = TextSize.normal;
  bool _prayerAlerts = false;
  int _prayerLeadMinutes = 0;
  Set<String> _disabledPrayers = {};
  bool _loaded = false;

  TextSize get textSize => _textSize;
  double get textScale => _textSize.scale;
  bool get prayerAlerts => _prayerAlerts;
  int get prayerLeadMinutes => _prayerLeadMinutes;
  bool get loaded => _loaded;

  /// Per-prayer switch (names from the Prayer enum, e.g. 'fajr').
  bool isPrayerEnabled(String prayerName) => !_disabledPrayers.contains(prayerName);
  Set<String> get disabledPrayers => Set.unmodifiable(_disabledPrayers);

  /// Completes once the saved settings are read.
  late final Future<void> ready;

  SettingsProvider() {
    ready = _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final size = prefs.getString(_kTextSize);
    _textSize = TextSize.values.firstWhere(
      (t) => t.name == size,
      orElse: () => TextSize.normal,
    );
    _prayerAlerts = prefs.getBool(_kPrayerAlerts) ?? false;
    final lead = prefs.getInt(_kPrayerLead) ?? 0;
    _prayerLeadMinutes = leadChoices.contains(lead) ? lead : 0;
    _disabledPrayers = (prefs.getStringList(_kDisabledPrayers) ?? const []).toSet();
    _loaded = true;
    notifyListeners();
  }

  Future<void> setTextSize(TextSize size) async {
    if (size == _textSize) return;
    _textSize = size;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTextSize, size.name);
  }

  Future<void> setPrayerAlerts(bool on) async {
    _prayerAlerts = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPrayerAlerts, on);
  }

  Future<void> setPrayerLeadMinutes(int minutes) async {
    _prayerLeadMinutes = minutes;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kPrayerLead, minutes);
  }

  Future<void> setPrayerEnabled(String prayerName, bool enabled) async {
    if (enabled) {
      _disabledPrayers.remove(prayerName);
    } else {
      _disabledPrayers.add(prayerName);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kDisabledPrayers, _disabledPrayers.toList());
  }
}
