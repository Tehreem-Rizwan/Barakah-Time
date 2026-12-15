import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/repositories/quran_reading_repository.dart';

/// Counts reading while a Quran screen is open: time (only while the user
/// is active or listening) and the ayahs read.
///
/// An ayah counts as read once it has been on screen as long as it takes
/// to read its letters ([lettersPerSecond]); the time on screen is shared
/// between the ayahs visible together, so a mushaf page of 15 ayahs needs
/// as long as all 15. An ayah being recited counts as read.
class QuranReadingSession with WidgetsBindingObserver {
  QuranReadingSession(
    this._repo, {
    required this.visibleAyahs,
    required this.playingAyah,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final QuranReadingRepository _repo;

  /// Global numbers of the ayahs on screen now.
  final Iterable<int> Function() visibleAyahs;

  /// Global number of the ayah being recited, or null.
  final int? Function() playingAyah;

  final DateTime Function() _clock;

  static const tick = Duration(seconds: 1);

  /// Without a touch or scroll for this long (and no recitation), time
  /// stops counting: the screen was probably just left open.
  static const idleAfter = Duration(minutes: 2);

  static const double lettersPerSecond = 25;

  /// Unsaved progress is written at least this often.
  static const flushEvery = Duration(seconds: 10);

  Timer? _timer;
  bool _foreground = true;
  late DateTime _lastInteraction = _clock();
  DateTime? _lastFlush;
  int _pendingSeconds = 0;
  final Set<int> _pendingAyahs = {};
  final Map<int, double> _dwell = {};
  final Set<int> _done = {};

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _timer ??= Timer.periodic(tick, (_) => onTick());
  }

  /// A touch or scroll on the reading screen.
  void interaction() => _lastInteraction = _clock();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) flush();
  }

  /// One [tick] of reading. Public for tests.
  void onTick() {
    final now = _clock();
    final playing = playingAyah();
    final active =
        playing != null ||
        (_foreground && now.difference(_lastInteraction) < idleAfter);
    if (!active) return;
    _pendingSeconds += tick.inSeconds;

    if (playing != null && _done.add(playing)) _pendingAyahs.add(playing);

    if (_foreground) {
      final visible = visibleAyahs().where((a) => !_done.contains(a)).toList();
      final letters = {for (final a in visible) a: _repo.lettersOf(a)};
      final total = letters.values.fold<int>(0, (s, l) => s + l);
      for (final a in visible) {
        // Each ayah gets a share of the time in proportion to its letters,
        // so the visible ayahs are done together once there was time to
        // read all of their letters.
        final share =
            total == 0 ? 1 / visible.length : letters[a]! / total.toDouble();
        final dwell = (_dwell[a] ?? 0) + tick.inSeconds * share;
        if (dwell * lettersPerSecond >= letters[a]!) {
          _done.add(a);
          _pendingAyahs.add(a);
          _dwell.remove(a);
        } else {
          _dwell[a] = dwell;
        }
      }
    }

    final last = _lastFlush;
    if (last == null || now.difference(last) >= flushEvery) flush();
  }

  /// Saves what was counted since the last save.
  Future<void> flush() async {
    _lastFlush = _clock();
    if (_pendingSeconds == 0 && _pendingAyahs.isEmpty) return;
    final seconds = _pendingSeconds;
    final ayahs = _pendingAyahs.toList();
    _pendingSeconds = 0;
    _pendingAyahs.clear();
    await _repo.record(now: _clock(), seconds: seconds, ayahs: ayahs);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
    flush();
  }
}
