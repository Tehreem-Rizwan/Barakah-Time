import 'package:flutter/foundation.dart';

import '../datasources/local/quran_bundle.dart';

/// One ayah matching a search.
@immutable
class QuranSearchHit {
  /// Global ayah number (1..6236).
  final int ayah;

  /// Edition whose text matched (Arabic or a translation).
  final String edition;
  final String text;

  const QuranSearchHit(this.ayah, this.edition, this.text);

  int get surah => QuranBundle.locate(ayah).$1;
  int get ayahInSurah => QuranBundle.locate(ayah).$2;
}

/// Offline full-text search over the Quran shipped in the app: the Arabic
/// text and the bundled translations. Diacritics and the Arabic/Urdu
/// letter variants are ignored, so "رحمن" finds "ٱلرَّحْمَٰنِ".
class QuranSearch {
  QuranSearch(this._bundle);

  final QuranBundle _bundle;

  /// Normalised texts per edition, built once (off the UI thread).
  final Map<String, Future<List<String>?>> _index = {};

  static const int maxResults = 200;
  static const int minQueryLength = 2;

  Future<List<String>?> _normalised(String edition) =>
      _index[edition] ??= () async {
        final texts = await _bundle.texts(edition);
        if (texts == null) return null;
        return compute(_normaliseAll, texts);
      }();

  static List<String> _normaliseAll(List<String> texts) =>
      texts.map(normalise).toList(growable: false);

  /// Ayahs whose text in any of [editions] contains [query] (all its words,
  /// in any order), in Quran order; at most [maxResults].
  Future<List<QuranSearchHit>> search(
    String query,
    List<String> editions,
  ) async {
    final words =
        normalise(query).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.join().length < minQueryLength) return const [];
    final hits = <int, QuranSearchHit>{};
    for (final edition in editions) {
      final normalised = await _normalised(edition);
      if (normalised == null) continue;
      final original = await _bundle.texts(edition);
      for (var i = 0; i < normalised.length; i++) {
        if (hits.containsKey(i + 1)) continue;
        final t = normalised[i];
        if (words.every(t.contains)) {
          hits[i + 1] = QuranSearchHit(i + 1, edition, original![i]);
        }
      }
    }
    final sorted = hits.keys.toList()..sort();
    return [for (final k in sorted.take(maxResults)) hits[k]!];
  }

  static final RegExp _marks = RegExp(
    // Harakat, superscript alef, Quranic annotation signs, tatweel.
    '[ؐ-ًؚ-ٰٟۖ-ۭـ]',
  );
  static final RegExp _punctuation = RegExp(
    r'''[.,;:!?'"()\[\]{}«»،؛؟۔\-–—]''',
  );

  /// Lower case, no diacritics or punctuation, one letter for each Arabic /
  /// Urdu / Persian variant, single spaces.
  static String normalise(String text) {
    var s = text.toLowerCase().replaceAll(_marks, '');
    const map = {
      'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ٲ': 'ا', 'ٳ': 'ا', //
      'ى': 'ي', 'ی': 'ي', 'ې': 'ي', 'ئ': 'ي', 'ے': 'ي', //
      'ك': 'ک', 'ة': 'ه', 'ۃ': 'ه', 'ہ': 'ه', 'ۀ': 'ه', 'ھ': 'ه', //
      'ؤ': 'و', 'ۓ': 'ي',
    };
    final b = StringBuffer();
    for (final rune in s.runes) {
      final c = String.fromCharCode(rune);
      b.write(map[c] ?? c);
    }
    return b
        .toString()
        .replaceAll(_punctuation, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
