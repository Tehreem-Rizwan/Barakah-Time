import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/quran_meta.dart';
import '../../../core/utils/quran_marks.dart';

/// The Quran text shipped inside the app (assets/quran, built by
/// tool/gen_quran_assets.py from the same alquran.cloud editions the app
/// used to download), so every surah and para opens offline from the
/// first launch.
///
/// Returns data in the API's JSON shape, so the repository treats it like
/// a cached response. Anything missing (e.g. a translation edition that
/// isn't bundled) returns null and the repository falls back to the
/// network.
class QuranBundle {
  QuranBundle({AssetBundle? assets}) : _assets = assets ?? rootBundle;

  final AssetBundle _assets;

  static const dir = 'assets/quran';

  /// Translation editions shipped with the app (one per app language).
  static const editions = {
    'en.sahih',
    'ur.jalandhry',
    'tr.vakfi',
    'fa.fooladvand',
    'ar.muyassar',
  };

  static const arabicEdition = 'quran-uthmani';
  static const audioEdition = 'ar.alafasy';

  Future<Map<String, dynamic>?>? _quran;
  Future<List<String>?>? _indoPak;

  /// The 6236 ayahs in IndoPak script (DigitalKhatt text, ayah numbering
  /// as [arabicEdition]; no bismillah prefix on first ayahs), or null.
  Future<List<String>?> indoPak() =>
      _indoPak ??= () async {
        final data = await _load('$dir/quran_indopak.json');
        return data is List && data.length == 6236 ? data.cast<String>() : null;
      }();
  final Map<String, Future<List?>> _translations = {};

  static Object? _decode(String raw) => json.decode(raw);

  Future<Object?> _load(String path) async {
    try {
      final raw = await _assets.loadString(path);
      // Large files: decode off the UI thread.
      return raw.length > 50000 ? await compute(_decode, raw) : _decode(raw);
    } catch (e) {
      debugPrint('Bundled Quran unavailable ($path): $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _quranData() =>
      _quran ??= () async {
        final data = await _load('$dir/quran.json');
        if (data is! Map<String, dynamic>) return null;
        final ayahs = data['ayahs'];
        final surahs = data['surahs'];
        if (ayahs is! List || ayahs.length != 6236) return null;
        if (surahs is! List || surahs.length != 114) return null;
        return data;
      }();

  Future<List?> _translation(String edition) =>
      _translations[edition] ??= () async {
        final data = await _load('$dir/$edition.json');
        return data is List && data.length == 6236 ? data : null;
      }();

  /// All 6236 ayah texts of [edition] (Arabic or a bundled translation),
  /// in order, or null when it isn't bundled. Used by Quran search.
  Future<List<String>?> texts(String edition) async {
    if (edition == arabicEdition) {
      final rows = (await _quranData())?['ayahs'] as List?;
      return rows?.map((r) => (r as List)[0] as String).toList();
    }
    if (!editions.contains(edition)) return null;
    return (await _translation(edition))?.cast<String>();
  }

  /// The 114 surah headers (`/surah`), or null.
  Future<List?> surahList() async => (await _quranData())?['surahs'] as List?;

  /// Ayahs [from]..[to] (global numbers, inclusive) of [edition] in the
  /// API's shape, or null when [edition] isn't bundled. [withSurah] adds
  /// the `surah` object, as the `/juz` endpoint does.
  Future<List<Map<String, dynamic>>?> ayahs(
    String edition,
    int from,
    int to, {
    bool withSurah = false,
  }) async {
    if (from < 1 || to > 6236 || from > to) return null;
    if (edition == audioEdition) {
      return [
        for (var n = from; n <= to; n++)
          {
            'number': n,
            'audio':
                'https://cdn.islamic.network/quran/audio/128/$audioEdition/$n.mp3',
            'audioSecondary': [
              'https://cdn.islamic.network/quran/audio/64/$audioEdition/$n.mp3',
            ],
          },
      ];
    }
    final quran = await _quranData();
    if (quran == null) return null;
    final surahs = quran['surahs'] as List;
    Map<String, dynamic> base(int n) {
      final (surah, inSurah) = locate(n);
      return {
        'number': n,
        'numberInSurah': inSurah,
        if (withSurah) 'surah': surahs[surah - 1],
      };
    }

    if (edition == arabicEdition) {
      final rows = quran['ayahs'] as List;
      return [
        for (var n = from; n <= to; n++)
          () {
            final r = rows[n - 1] as List;
            return {
              ...base(n),
              'text': r[0],
              'juz': r[1],
              'manzil': r[2],
              'page': r[3],
              'ruku': r[4],
              'hizbQuarter': r[5],
            };
          }(),
      ];
    }
    if (!editions.contains(edition)) return null;
    final texts = await _translation(edition);
    if (texts == null) return null;
    return [
      for (var n = from; n <= to; n++) {...base(n), 'text': texts[n - 1]},
    ];
  }

  /// Global range of surah [surah].
  static (int, int) surahRange(int surah) => (
    QuranMarks.globalAyah(surah, 1),
    QuranMarks.globalAyah(surah, kSurahAyahCounts[surah - 1]),
  );

  /// Global range of para [juz].
  static (int, int) juzRange(int juz) {
    final (s, a) = kJuzStarts[juz - 1];
    final from = QuranMarks.globalAyah(s, a);
    if (juz == 30) return (from, 6236);
    final (ns, na) = kJuzStarts[juz];
    return (from, QuranMarks.globalAyah(ns, na) - 1);
  }

  /// (surah, ayah in surah) of global ayah [global] (1..6236).
  static (int, int) locate(int global) {
    var surah = 1;
    while (surah < 114 && QuranMarks.globalAyah(surah + 1, 1) <= global) {
      surah++;
    }
    return (surah, global - QuranMarks.globalAyah(surah, 1) + 1);
  }
}
