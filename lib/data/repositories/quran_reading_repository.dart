import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One day of Quran reading.
@immutable
class QuranDay {
  const QuranDay({this.seconds = 0, this.ayahs = const {}, this.hasanat = 0});

  /// Time spent reading or listening.
  final int seconds;

  /// Ayahs (global numbers) read that day, each counted once a day.
  final Set<int> ayahs;

  /// Good deeds: 10 for every letter of the ayahs read (hadith, Tirmidhi
  /// 2910: "...a good deed, and a good deed is multiplied by ten").
  final int hasanat;

  int get minutes => seconds ~/ 60;

  bool metGoal(int goalMinutes) => seconds >= goalMinutes * 60;

  Map<String, dynamic> toJson() => {
    's': seconds,
    'a': ayahs.toList()..sort(),
    'h': hasanat,
  };

  static QuranDay fromJson(Object? json) {
    if (json is! Map) return const QuranDay();
    final a = json['a'];
    return QuranDay(
      seconds: (json['s'] as num?)?.toInt() ?? 0,
      ayahs: {
        if (a is List)
          for (final n in a)
            if (n is num) n.toInt(),
      },
      hasanat: (json['h'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Daily Quran goal, reading time, hasanat and streaks (kept on the
/// device). Notifies listeners whenever something changes.
class QuranReadingRepository extends ChangeNotifier {
  QuranReadingRepository(this._prefs, {Future<List<String>?> Function()? texts})
    : _texts = texts {
    _load();
  }

  static const goalKey = 'quran_goal_minutes';
  static const logKey = 'quran_reading_log';
  static const totalsKey = 'quran_reading_totals';

  /// Goals offered, in minutes a day.
  static const goals = [2, 5, 10, 15, 20, 30, 60];
  static const defaultGoal = 5;

  /// Days of detail kept (older days only count in the totals).
  static const keepDays = 120;

  final SharedPreferences _prefs;
  final Future<List<String>?> Function()? _texts;
  List<int>? _letters;
  final Map<String, QuranDay> _days = {};
  int _totalHasanat = 0;
  int _totalAyahs = 0;
  int _totalSeconds = 0;

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  void _load() {
    try {
      final raw = _prefs.getString(logKey);
      if (raw != null) {
        final map = json.decode(raw);
        if (map is Map) {
          map.forEach((k, v) => _days[k as String] = QuranDay.fromJson(v));
        }
      }
      final totals = _prefs.getString(totalsKey);
      if (totals != null) {
        final t = json.decode(totals) as Map;
        _totalHasanat = (t['h'] as num?)?.toInt() ?? 0;
        _totalAyahs = (t['a'] as num?)?.toInt() ?? 0;
        _totalSeconds = (t['s'] as num?)?.toInt() ?? 0;
      }
    } catch (e) {
      debugPrint('Quran reading log unreadable: $e');
    }
  }

  Future<void> _save(DateTime now) async {
    final cutoff = dayKey(now.subtract(const Duration(days: keepDays)));
    _days.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    await _prefs.setString(
      logKey,
      json.encode({for (final e in _days.entries) e.key: e.value.toJson()}),
    );
    await _prefs.setString(
      totalsKey,
      json.encode({'h': _totalHasanat, 'a': _totalAyahs, 's': _totalSeconds}),
    );
  }

  int get goalMinutes {
    final g = _prefs.getInt(goalKey);
    return g != null && goals.contains(g) ? g : defaultGoal;
  }

  Future<void> setGoal(int minutes) async {
    if (!goals.contains(minutes)) return;
    await _prefs.setInt(goalKey, minutes);
    notifyListeners();
  }

  /// Arabic letters of ayah [n] (1..6236), or 0 before the text is loaded.
  int lettersOf(int n) {
    final l = _letters;
    return l != null && n >= 1 && n <= l.length ? l[n - 1] : 0;
  }

  /// Loads the letter counts used for hasanat (once).
  Future<void> ensureLetters() async {
    if (_letters != null || _texts == null) return;
    final texts = await _texts();
    if (texts != null) _letters = texts.map(countLetters).toList();
  }

  /// Letters of [arabic], without harakat, signs or spaces.
  static int countLetters(String arabic) {
    var n = 0;
    for (final c in arabic.runes) {
      if ((c >= 0x0621 && c <= 0x063A) ||
          (c >= 0x0641 && c <= 0x064A) ||
          c == 0x0671) {
        n++;
      }
    }
    return n;
  }

  QuranDay dayOf(DateTime d) => _days[dayKey(d)] ?? const QuranDay();

  QuranDay get today => dayOf(DateTime.now());

  /// Adds [seconds] of reading and the [ayahs] read, to [now]'s day.
  Future<void> record({
    required DateTime now,
    int seconds = 0,
    Iterable<int> ayahs = const [],
  }) async {
    if (seconds <= 0 && ayahs.isEmpty) return;
    await ensureLetters();
    final key = dayKey(now);
    final day = _days[key] ?? const QuranDay();
    final fresh = ayahs.where((a) => !day.ayahs.contains(a)).toSet();
    final hasanat = fresh.fold<int>(0, (sum, a) => sum + lettersOf(a) * 10);
    _days[key] = QuranDay(
      seconds: day.seconds + seconds,
      ayahs: {...day.ayahs, ...fresh},
      hasanat: day.hasanat + hasanat,
    );
    _totalSeconds += seconds;
    _totalAyahs += fresh.length;
    _totalHasanat += hasanat;
    await _save(now);
    notifyListeners();
  }

  int get totalHasanat => _totalHasanat;
  int get totalAyahs => _totalAyahs;
  int get totalSeconds => _totalSeconds;

  /// The last 7 days, oldest first, ending with [now]'s day.
  List<QuranDay> week(DateTime now) => [
    for (var i = 6; i >= 0; i--)
      dayOf(DateTime(now.year, now.month, now.day - i)),
  ];

  /// Days in a row the goal was met, up to today; today not being done
  /// yet doesn't break it.
  int streak(DateTime now) {
    final goal = goalMinutes;
    var day = DateTime(now.year, now.month, now.day);
    if (!dayOf(day).metGoal(goal)) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    var n = 0;
    while (dayOf(day).metGoal(goal)) {
      n++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return n;
  }

  /// Longest run of goal days on record.
  int bestStreak() {
    final goal = goalMinutes;
    final keys = _days.keys.toList()..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final k in keys) {
      final d = DateTime.parse(k);
      if (!_days[k]!.metGoal(goal)) {
        run = 0;
        prev = d;
        continue;
      }
      final consecutive =
          prev != null &&
          DateTime(prev.year, prev.month, prev.day + 1) == d &&
          run > 0;
      run = consecutive ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  /// This week's (last 7 days) reading, for the leaderboard.
  ({int seconds, int ayahs, int hasanat}) weekTotals(DateTime now) {
    final days = week(now);
    return (
      seconds: days.fold(0, (s, d) => s + d.seconds),
      ayahs: days.fold(0, (s, d) => s + d.ayahs.length),
      hasanat: days.fold(0, (s, d) => s + d.hasanat),
    );
  }
}
