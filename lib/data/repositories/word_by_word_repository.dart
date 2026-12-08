import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'quran_repository.dart';

/// One Quran word and its meaning (word-by-word / lafzi translation).
@immutable
class QuranWord {
  final String arabic;
  final String meaning;
  const QuranWord(this.arabic, this.meaning);

  @override
  bool operator ==(Object other) =>
      other is QuranWord && other.arabic == arabic && other.meaning == meaning;

  @override
  int get hashCode => Object.hash(arabic, meaning);
}

/// Word-by-word meanings from the Quran.com API (free, no key). A surah or
/// para is fetched once per language and cached, so it then works offline.
class WordByWordRepository {
  static const String baseUrl = 'https://api.quran.com/api/v4';
  static const Duration requestTimeout = Duration(seconds: 25);

  /// Languages Quran.com has word meanings in (of the app's languages).
  /// Others (Arabic) use Urdu.
  static const Set<String> languages = {'ur', 'en', 'tr', 'fa'};
  static const String fallbackLanguage = 'ur';

  static String languageFor(String translationLanguage) =>
      languages.contains(translationLanguage)
          ? translationLanguage
          : fallbackLanguage;

  final http.Client _client;
  final QuranCache _cache;

  WordByWordRepository({http.Client? client, QuranCache? cache})
    : _client = client ?? http.Client(),
      _cache = cache ?? HiveQuranCache();

  /// Words of every ayah in surah [number], keyed by the global ayah
  /// number (1..6236, as [Ayah.number]).
  Future<Map<int, List<QuranWord>>> surah(int number, String language) =>
      _load('chapter', number, languageFor(language));

  /// Words of every ayah in para (juz) [number], keyed like [surah].
  Future<Map<int, List<QuranWord>>> juz(int number, String language) =>
      _load('juz', number, languageFor(language));

  static String cacheKey(String kind, int number, String lang) =>
      'wbw_${kind}_${number}_$lang';

  Future<Map<int, List<QuranWord>>> _load(
    String kind,
    int number,
    String lang,
  ) async {
    final key = cacheKey(kind, number, lang);
    final cached = await _cache.read(key);
    if (cached != null) {
      try {
        return decodeCached(cached);
      } catch (_) {
        // Corrupt entry: fetch again below.
      }
    }
    final words = await _fetch(kind, number, lang);
    await _cache.write(key, encodeCached(words));
    return words;
  }

  Future<Map<int, List<QuranWord>>> _fetch(
    String kind,
    int number,
    String lang,
  ) async {
    final uri = Uri.parse(
      '$baseUrl/verses/by_$kind/$number'
      '?words=true&language=$lang&word_fields=text_uthmani'
      '&per_page=1000&fields=text_uthmani',
    );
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
      final words = parseResponse(utf8.decode(response.bodyBytes));
      if (words.isEmpty) throw const FormatException('no verses');
      return words;
    } catch (_) {
      throw const QuranLoadException('Invalid word-by-word response');
    }
  }

  /// Parses a Quran.com `verses/by_*` response. Ayah-end markers are left
  /// out (the reader shows its own ayah number).
  @visibleForTesting
  static Map<int, List<QuranWord>> parseResponse(String body) {
    final verses =
        (json.decode(body) as Map<String, dynamic>)['verses'] as List;
    return {
      for (final v in verses.cast<Map<String, dynamic>>())
        v['id'] as int: [
          for (final w in (v['words'] as List).cast<Map<String, dynamic>>())
            if (w['char_type_name'] == 'word')
              QuranWord(
                (w['text_uthmani'] ?? w['text'] ?? '') as String,
                ((w['translation'] as Map?)?['text'] ?? '') as String,
              ),
        ],
    };
  }

  /// Compact cache form: `{"<ayah>": [[arabic, meaning], ...]}`.
  @visibleForTesting
  static String encodeCached(Map<int, List<QuranWord>> words) => json.encode({
    for (final e in words.entries)
      '${e.key}': [
        for (final w in e.value) [w.arabic, w.meaning],
      ],
  });

  @visibleForTesting
  static Map<int, List<QuranWord>> decodeCached(String raw) {
    final map = json.decode(raw) as Map<String, dynamic>;
    return {
      for (final e in map.entries)
        int.parse(e.key): [
          for (final w in (e.value as List).cast<List>())
            QuranWord(w[0] as String, w[1] as String),
        ],
    };
  }
}
