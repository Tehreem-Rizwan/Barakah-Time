import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Splitting an ayah into the words a hafiz recites. Nothing here judges a
/// recitation: the hafiz (self-test) or a listener decides what was wrong,
/// the app only shows the real text and remembers the result.
abstract final class HifzWords {
  /// An Arabic letter (stand-alone pause marks such as ۚ ۖ ۗ have none).
  static final _letter = RegExp(r'[ء-غف-يٮ-ۓۺ-ۼ]');

  /// Words of [text]. A mark written on its own is never counted (or
  /// hidden) as a word: a pause mark (ۚ ۖ ۗ) stays with the word before it,
  /// and a mark that opens the ayah (the hizb-quarter sign ۞) with the word
  /// after it, so the self-test cue is always a real word.
  static List<String> split(String text) {
    final words = <String>[];
    String? leading;
    for (final token in text.trim().split(RegExp(r'\s+'))) {
      if (token.isEmpty) continue;
      if (_letter.hasMatch(token)) {
        words.add(leading == null ? token : '$leading $token');
        leading = null;
      } else if (words.isNotEmpty) {
        words[words.length - 1] = '${words.last} $token';
      } else {
        leading = leading == null ? token : '$leading $token';
      }
    }
    // Only marks (shouldn't happen in the Quran text): keep them as one.
    if (words.isEmpty && leading != null) words.add(leading);
    return words;
  }
}

/// One self-test run over some ayahs (indices into the reader's list).
/// Each ayah starts with only its first word shown; the hafiz recites from
/// memory, reveals it and marks themselves right or wrong.
class HifzTest {
  HifzTest(Iterable<int> items) : items = List.unmodifiable(items);

  final List<int> items;
  int _pos = 0;
  int _shown = 1;
  bool _revealed = false;
  final List<int> right = [];
  final List<int> wrong = [];

  bool get isDone => _pos >= items.length;
  int get position => _pos;
  int get total => items.length;

  /// Index (into the reader's list) of the ayah being tested.
  int get current => items[_pos];

  /// Words shown so far (the first word is the cue).
  int get shown => _shown;
  bool get revealed => _revealed;

  /// Shows one more word; the last one reveals the ayah.
  void hint(int wordCount) {
    if (_revealed) return;
    _shown++;
    if (_shown >= wordCount) _revealed = true;
  }

  void reveal() => _revealed = true;

  /// Records the hafiz's own verdict and moves to the next ayah.
  void grade({required bool correct}) {
    if (isDone) return;
    (correct ? right : wrong).add(current);
    _pos++;
    _shown = 1;
    _revealed = false;
  }
}

/// Mistakes a listener marked: ayah index → word indices, both sorted.
Map<int, List<int>> groupMistakes(Set<(int, int)> marks) {
  final byAyah = <int, List<int>>{};
  for (final (ayah, word) in marks) {
    (byAyah[ayah] ??= []).add(word);
  }
  final keys = byAyah.keys.toList()..sort();
  return {for (final k in keys) k: byAyah[k]!..sort()};
}

/// "Weak ayahs": ayahs (by global number, 1..6236) the hafiz got wrong, with
/// how many times. Kept on the phone. Getting one right in a self-test
/// takes it off the list.
class HifzStore {
  HifzStore(this.prefs);

  final SharedPreferences prefs;
  static const key = 'hifz_weak';

  Map<int, int> get weak {
    try {
      final raw = prefs.getString(key);
      if (raw == null) return {};
      final data = json.decode(raw) as Map<String, dynamic>;
      return {
        for (final e in data.entries)
          if (int.tryParse(e.key) case final ayah?)
            if (ayah >= 1 && ayah <= 6236 && e.value is int) ayah: e.value,
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _write(Map<int, int> data) => prefs.setString(
    key,
    json.encode({for (final e in data.entries) '${e.key}': e.value}),
  );

  Future<void> addMistakes(Iterable<int> ayahs) async {
    final data = weak;
    for (final a in ayahs) {
      data[a] = (data[a] ?? 0) + 1;
    }
    await _write(data);
  }

  Future<void> markLearned(Iterable<int> ayahs) async {
    final data = weak;
    if (!ayahs.any(data.containsKey)) return;
    ayahs.forEach(data.remove);
    await _write(data);
  }
}
