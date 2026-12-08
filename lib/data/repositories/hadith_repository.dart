import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'quran_repository.dart';

/// A chapter (book section) of a hadith collection.
@immutable
class HadithSection {
  final int number;
  final String name;

  /// Hadiths in the chapter.
  final int count;
  const HadithSection(this.number, this.name, this.count);
}

/// A hadith collection; chapters are listed in `hadith_books.dart`.
@immutable
class HadithBook {
  /// hadith-api key, e.g. `bukhari`.
  final String key;
  final String englishName;
  final String urduName;
  final bool hasUrdu;
  final List<HadithSection> sections;

  const HadithBook(
    this.key,
    this.englishName,
    this.urduName, {
    required this.hasUrdu,
    required this.sections,
  });

  int get hadithCount => sections.fold(0, (n, s) => n + s.count);
}

/// One hadith: Arabic text, translation and grades (when known).
@immutable
class Hadith {
  final num number;
  final String arabic;
  final String translation;

  /// e.g. "Al-Albani: Sahih".
  final List<String> grades;

  const Hadith({
    required this.number,
    required this.arabic,
    required this.translation,
    this.grades = const [],
  });

  String get numberLabel =>
      number == number.truncate() ? '${number.toInt()}' : '$number';

  Map<String, dynamic> toJson() => {
    'n': number,
    'a': arabic,
    't': translation,
    'g': grades,
  };

  factory Hadith.fromJson(Map<String, dynamic> j) => Hadith(
    number: j['n'] as num,
    arabic: j['a'] as String,
    translation: j['t'] as String,
    grades: (j['g'] as List).cast<String>(),
  );
}

/// Hadith from fawazahmed0/hadith-api on the jsDelivr CDN (public domain,
/// free, no key). A chapter is fetched once (Arabic + translation) and
/// cached, so it then works offline.
class HadithRepository {
  static const String baseUrl =
      'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions';
  static const Duration requestTimeout = Duration(seconds: 25);

  final http.Client _client;
  final QuranCache _cache;

  HadithRepository({http.Client? client, QuranCache? cache})
    : _client = client ?? http.Client(),
      _cache = cache ?? HiveQuranCache();

  /// Translation language for [book]: Urdu when wanted and available,
  /// otherwise English.
  static String languageFor(HadithBook book, String preferred) =>
      preferred == 'ur' && book.hasUrdu ? 'urd' : 'eng';

  static String cacheKey(String book, int section, String lang) =>
      'hadith_${book}_${section}_$lang';

  /// Hadiths of [section] in [book], with the translation in [preferred]
  /// ('ur' or anything else for English).
  Future<List<Hadith>> section(
    HadithBook book,
    int section,
    String preferred,
  ) async {
    final lang = languageFor(book, preferred);
    final key = cacheKey(book.key, section, lang);
    final cached = await _cache.read(key);
    if (cached != null) {
      try {
        return [
          for (final j in (json.decode(cached) as List))
            Hadith.fromJson(j as Map<String, dynamic>),
        ];
      } catch (_) {}
    }
    final results = await Future.wait([
      _fetch('ara-${book.key}', section),
      _fetch('$lang-${book.key}', section),
      // Grades are only in the English edition.
      if (lang != 'eng') _fetch('eng-${book.key}', section),
    ]);
    final hadiths = merge(
      results[0],
      results[1],
      results.length > 2 ? results[2] : results[1],
    );
    if (hadiths.isEmpty) {
      throw const QuranLoadException('Empty chapter');
    }
    await _cache.write(key, json.encode([for (final h in hadiths) h.toJson()]));
    return hadiths;
  }

  Future<List<Map<String, dynamic>>> _fetch(String edition, int section) async {
    final uri = Uri.parse('$baseUrl/$edition/sections/$section.min.json');
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(requestTimeout);
    } on TimeoutException {
      throw const QuranLoadException('Request timed out');
    } catch (e) {
      throw QuranLoadException('Network error: $e');
    }
    if (response.statusCode != 200) {
      throw QuranLoadException('Server returned ${response.statusCode}');
    }
    try {
      final body = json.decode(utf8.decode(response.bodyBytes));
      return (body['hadiths'] as List).cast<Map<String, dynamic>>();
    } catch (_) {
      throw const QuranLoadException('Invalid hadith response');
    }
  }

  /// Joins the Arabic, translation and graded (English) lists by hadith
  /// number, in order. Entries with neither text are skipped.
  @visibleForTesting
  static List<Hadith> merge(
    List<Map<String, dynamic>> arabic,
    List<Map<String, dynamic>> translation,
    List<Map<String, dynamic>> graded,
  ) {
    Map<num, Map<String, dynamic>> byNumber(List<Map<String, dynamic>> l) => {
      for (final h in l) h['hadithnumber'] as num: h,
    };
    final ar = byNumber(arabic);
    final tr = byNumber(translation);
    final gr = byNumber(graded);
    final numbers = {...ar.keys, ...tr.keys}.toList()..sort();
    return [
      for (final n in numbers)
        if (((ar[n]?['text'] ?? '') as String).trim().isNotEmpty ||
            ((tr[n]?['text'] ?? '') as String).trim().isNotEmpty)
          Hadith(
            number: n,
            arabic: ((ar[n]?['text'] ?? '') as String).trim(),
            translation: ((tr[n]?['text'] ?? '') as String).trim(),
            grades: [
              for (final g in (gr[n]?['grades'] as List? ?? const []))
                if (g is Map && (g['grade'] ?? '').toString().isNotEmpty)
                  '${g['name']}: ${g['grade']}',
            ],
          ),
    ];
  }
}
