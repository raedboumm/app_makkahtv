import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/youtube_video.dart';

/// One entry of the watch history (السجل).
class HistoryEntry {
  final YouTubeVideo video;
  final DateTime watchedAt;

  /// Where the viewer stopped, and the video length (seconds, 0 = unknown).
  final int positionSec;
  final int lengthSec;

  const HistoryEntry({
    required this.video,
    required this.watchedAt,
    this.positionSec = 0,
    this.lengthSec = 0,
  });

  /// 0..1, or 0 when the length is unknown.
  double get progress =>
      lengthSec <= 0 ? 0 : (positionSec / lengthSec).clamp(0.0, 1.0).toDouble();

  /// Started but not finished — shown in "أكمل المشاهدة".
  bool get isUnfinished => positionSec >= 15 && progress > 0 && progress < 0.95;

  HistoryEntry copyWith({DateTime? watchedAt, int? positionSec, int? lengthSec, YouTubeVideo? video}) =>
      HistoryEntry(
        video: video ?? this.video,
        watchedAt: watchedAt ?? this.watchedAt,
        positionSec: positionSec ?? this.positionSec,
        lengthSec: lengthSec ?? this.lengthSec,
      );

  Map<String, dynamic> toJson() => {
        'video': video.toJson(),
        'watchedAt': watchedAt.toIso8601String(),
        'pos': positionSec,
        'len': lengthSec,
      };

  static HistoryEntry? fromJson(Map<String, dynamic> json) {
    final v = json['video'];
    if (v is! Map) return null;
    final video = YouTubeVideo.fromJson(Map<String, dynamic>.from(v));
    if (video.id.isEmpty) return null;
    return HistoryEntry(
      video: video,
      watchedAt: DateTime.tryParse(json['watchedAt']?.toString() ?? '') ?? DateTime.now(),
      positionSec: (json['pos'] as num?)?.toInt() ?? 0,
      lengthSec: (json['len'] as num?)?.toInt() ?? 0,
    );
  }
}

/// The viewer's own lists, saved on the device only (no account, no server):
/// المفضلة, المشاهدة لاحقاً, السجل (with resume position) and recent searches.
class UserLibrary extends ChangeNotifier {
  UserLibrary._();
  static final UserLibrary instance = UserLibrary._();

  static const _kFavorites = 'lib_favorites_v1';
  static const _kWatchLater = 'lib_watch_later_v1';
  static const _kHistory = 'lib_history_v1';
  static const _kSearches = 'lib_recent_searches_v1';

  static const _maxHistory = 100;
  static const _maxSearches = 8;

  final List<YouTubeVideo> _favorites = [];
  final List<YouTubeVideo> _watchLater = [];
  final List<HistoryEntry> _history = [];
  final List<String> _searches = [];
  bool _loaded = false;
  Future<void>? _loading;

  List<YouTubeVideo> get favorites => List.unmodifiable(_favorites);
  List<YouTubeVideo> get watchLater => List.unmodifiable(_watchLater);

  /// Newest first.
  List<HistoryEntry> get history => List.unmodifiable(_history);
  List<String> get recentSearches => List.unmodifiable(_searches);
  bool get loaded => _loaded;

  /// Videos started but not finished, newest first.
  List<HistoryEntry> get continueWatching =>
      _history.where((h) => h.isUnfinished).take(10).toList();

  bool isFavorite(String id) => _favorites.any((v) => v.id == id);
  bool isInWatchLater(String id) => _watchLater.any((v) => v.id == id);

  HistoryEntry? historyFor(String id) {
    for (final h in _history) {
      if (h.video.id == id) return h;
    }
    return null;
  }

  /// Seconds to start [id] from (0 = from the beginning).
  int resumePositionFor(String id) {
    final h = historyFor(id);
    if (h == null || !h.isUnfinished) return 0;
    // Back up a few seconds so the viewer finds their place.
    final back = h.positionSec - 3;
    return back < 0 ? 0 : back;
  }

  // ── Loading / saving ───────────────────────────────────────────────────────

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _favorites
        ..clear()
        ..addAll(_readVideos(prefs.getString(_kFavorites)));
      _watchLater
        ..clear()
        ..addAll(_readVideos(prefs.getString(_kWatchLater)));
      _history.clear();
      final rawHistory = prefs.getString(_kHistory);
      if (rawHistory != null) {
        final list = json.decode(rawHistory);
        if (list is List) {
          for (final e in list) {
            if (e is Map) {
              final h = HistoryEntry.fromJson(Map<String, dynamic>.from(e));
              if (h != null) _history.add(h);
            }
          }
        }
      }
      _searches
        ..clear()
        ..addAll(prefs.getStringList(_kSearches) ?? const []);
    } catch (e) {
      debugPrint('UserLibrary load failed: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  static List<YouTubeVideo> _readVideos(String? raw) {
    if (raw == null) return const [];
    try {
      final list = json.decode(raw);
      if (list is! List) return const [];
      return [
        for (final e in list)
          if (e is Map) YouTubeVideo.fromJson(Map<String, dynamic>.from(e)),
      ].where((v) => v.id.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save(String key, Object value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, json.encode(value));
    } catch (e) {
      debugPrint('UserLibrary save failed: $e');
    }
  }

  void _saveFavorites() => _save(_kFavorites, [for (final v in _favorites) v.toJson()]);
  void _saveWatchLater() => _save(_kWatchLater, [for (final v in _watchLater) v.toJson()]);
  void _saveHistory() => _save(_kHistory, [for (final h in _history) h.toJson()]);

  Future<void> _saveSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kSearches, _searches);
    } catch (_) {}
  }

  // ── Favorites ──────────────────────────────────────────────────────────────

  /// Returns the new state (true = now a favorite).
  bool toggleFavorite(YouTubeVideo v) {
    final i = _favorites.indexWhere((e) => e.id == v.id);
    final added = i < 0;
    if (added) {
      _favorites.insert(0, v);
    } else {
      _favorites.removeAt(i);
    }
    notifyListeners();
    _saveFavorites();
    return added;
  }

  // ── Watch later ────────────────────────────────────────────────────────────

  bool toggleWatchLater(YouTubeVideo v) {
    final i = _watchLater.indexWhere((e) => e.id == v.id);
    final added = i < 0;
    if (added) {
      _watchLater.insert(0, v);
    } else {
      _watchLater.removeAt(i);
    }
    notifyListeners();
    _saveWatchLater();
    return added;
  }

  // ── History / progress ─────────────────────────────────────────────────────

  /// Called when a video starts playing: moves it to the top of the history.
  /// [video] may come with only an id + title (e.g. from the player's
  /// metadata); known details (thumbnail, date…) are kept.
  void recordWatched(YouTubeVideo video, {int? lengthSec}) {
    if (video.id.isEmpty) return;
    final i = _history.indexWhere((h) => h.video.id == video.id);
    final old = i >= 0 ? _history.removeAt(i) : null;
    final merged = _merge(old?.video, video);
    _history.insert(
      0,
      HistoryEntry(
        video: merged,
        watchedAt: DateTime.now(),
        positionSec: old?.positionSec ?? 0,
        lengthSec: (lengthSec != null && lengthSec > 0)
            ? lengthSec
            : (old?.lengthSec ?? merged.duration),
      ),
    );
    if (_history.length > _maxHistory) _history.removeRange(_maxHistory, _history.length);
    // Also adopt better details in the other lists.
    if (_refreshIn(_favorites, merged)) _saveFavorites();
    if (_refreshIn(_watchLater, merged)) _saveWatchLater();
    notifyListeners();
    _saveHistory();
  }

  /// Saves where the viewer is. Cheap to call often; written to disk only
  /// when the position moved by 5 s or more (or [force]).
  void updateProgress(String id, int positionSec, int lengthSec, {bool force = false}) {
    final i = _history.indexWhere((h) => h.video.id == id);
    if (i < 0) return;
    final h = _history[i];
    final len = lengthSec > 0 ? lengthSec : h.lengthSec;
    if (!force && (positionSec - h.positionSec).abs() < 5 && len == h.lengthSec) return;
    _history[i] = h.copyWith(positionSec: positionSec, lengthSec: len);
    notifyListeners();
    _saveHistory();
  }

  void removeFromHistory(String id) {
    _history.removeWhere((h) => h.video.id == id);
    notifyListeners();
    _saveHistory();
  }

  Future<void> clearHistory() async {
    _history.clear();
    notifyListeners();
    _saveHistory();
  }

  // ── Recent searches ────────────────────────────────────────────────────────

  void addSearch(String query) {
    final q = query.trim();
    if (q.length < 2) return;
    _searches.removeWhere((s) => s.toLowerCase() == q.toLowerCase());
    _searches.insert(0, q);
    if (_searches.length > _maxSearches) _searches.removeRange(_maxSearches, _searches.length);
    notifyListeners();
    _saveSearches();
  }

  void removeSearch(String query) {
    _searches.remove(query);
    notifyListeners();
    _saveSearches();
  }

  void clearSearches() {
    _searches.clear();
    notifyListeners();
    _saveSearches();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static YouTubeVideo _merge(YouTubeVideo? old, YouTubeVideo fresh) {
    if (old == null) return fresh;
    return YouTubeVideo(
      id: fresh.id,
      // Keep the catalog's (already cleaned) title when we have one.
      title: old.title.isNotEmpty ? old.title : fresh.title,
      thumbnail: fresh.thumbnail.isNotEmpty ? fresh.thumbnail : old.thumbnail,
      publishedAt: fresh.publishedAt.millisecondsSinceEpoch > 0 ? fresh.publishedAt : old.publishedAt,
      viewCount: fresh.viewCount > 0 ? fresh.viewCount : old.viewCount,
      duration: fresh.duration > 0 ? fresh.duration : old.duration,
    );
  }

  bool _refreshIn(List<YouTubeVideo> list, YouTubeVideo v) {
    final i = list.indexWhere((e) => e.id == v.id);
    if (i < 0) return false;
    list[i] = _merge(list[i], v);
    return true;
  }
}

/// A video known only by its YouTube id + title (e.g. the home "most
/// viewed" list or the player's metadata).
YouTubeVideo videoFromIdTitle(String id, String title, {int duration = 0}) => YouTubeVideo(
      id: id,
      title: fixTitle(title),
      thumbnail: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
      publishedAt: DateTime.fromMillisecondsSinceEpoch(0),
      duration: duration,
    );
