import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'quran_repository.dart';

/// A tafsir (commentary) offered in the reader.
class TafsirSource {
  final int id;
  final String name;
  final String language;
  const TafsirSource(this.id, this.name, this.language);
}

/// Tafsir per ayah from the Quran.com API (free, no key), cached after the
/// first read so it then works offline.
class TafsirRepository {
  static const String baseUrl = 'https://api.quran.com/api/v4';
  static const Duration requestTimeout = Duration(seconds: 25);

  /// Quran.com tafsir resource ids.
  static const List<TafsirSource> sources = [
    TafsirSource(160, 'تفسیر ابن کثیر', 'ur'),
    TafsirSource(159, 'بیان القرآن (ڈاکٹر اسرار احمد)', 'ur'),
    TafsirSource(157, 'فی ظلال القرآن', 'ur'),
    TafsirSource(818, 'تذکیر القرآن (وحید الدین خان)', 'ur'),
    TafsirSource(169, 'Ibn Kathir (Abridged)', 'en'),
    TafsirSource(168, "Ma'arif al-Qur'an", 'en'),
    TafsirSource(817, 'Tazkirul Quran (Wahiduddin Khan)', 'en'),
  ];

  /// First tafsir in [language], else the first Urdu one.
  static TafsirSource defaultFor(String language) => sources.firstWhere(
    (s) => s.language == language,
    orElse: () => sources.first,
  );

  static TafsirSource? byId(int id) {
    for (final s in sources) {
      if (s.id == id) return s;
    }
    return null;
  }

  final http.Client _client;
  final QuranCache _cache;

  TafsirRepository({http.Client? client, QuranCache? cache})
    : _client = client ?? http.Client(),
      _cache = cache ?? HiveQuranCache();

  static String cacheKey(int tafsirId, int surah, int ayah) =>
      'tafsir_v2_${tafsirId}_${surah}_$ayah';

  /// Plain text of tafsir [tafsirId] for ayah [surah]:[ayah]. Empty when
  /// the tafsir explains this ayah together with an earlier one.
  Future<String> tafsir(int tafsirId, int surah, int ayah) async {
    final key = cacheKey(tafsirId, surah, ayah);
    final cached = await _cache.read(key);
    if (cached != null) return cached;

    final uri = Uri.parse('$baseUrl/tafsirs/$tafsirId/by_ayah/$surah:$ayah');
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
    final String text;
    try {
      final body = json.decode(utf8.decode(response.bodyBytes));
      text = htmlToText((body['tafsir']?['text'] ?? '') as String);
    } catch (_) {
      throw const QuranLoadException('Invalid tafsir response');
    }
    await _cache.write(key, text);
    return text;
  }

  /// Tafsir HTML to readable plain text: block tags become line breaks,
  /// other tags are dropped and common entities decoded.
  static String htmlToText(String html) {
    var s = html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        // Block tags (opening or closing) start a new paragraph, so a
        // heading isn't glued to the text after it.
        .replaceAll(
          RegExp(
            r'</?(p|div|h\d|li|ul|ol|blockquote)\b[^>]*>',
            caseSensitive: false,
          ),
          '\n\n',
        )
        .replaceAll(RegExp(r'<[^>]+>'), '');
    const entities = {
      '&nbsp;': ' ',
      '&quot;': '"',
      '&#39;': "'",
      '&apos;': "'",
      '&lt;': '<',
      '&gt;': '>',
      '&amp;': '&',
    };
    entities.forEach((k, v) => s = s.replaceAll(k, v));
    s = s.replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (m) => String.fromCharCode(int.parse(m[1]!)),
    );
    return s
        .split('\n')
        .map((l) => l.trim())
        .join('\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }
}
