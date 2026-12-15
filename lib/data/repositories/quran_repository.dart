import 'dart:async';
import 'dart:convert';
import 'package:barakah_time/core/services/app_init_status.dart';
import 'package:barakah_time/core/utils/arabic_text.dart';
import 'package:barakah_time/domain/entities/ayah.dart';
import 'package:barakah_time/domain/entities/surah.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;

/// Thrown by [QuranRepository]. [message] is safe to log; the UI shows its
/// own localized text.
class QuranLoadException implements Exception {
  final String message;
  const QuranLoadException(this.message);
  @override
  String toString() => message;
}

/// Key/value store for raw API payloads (JSON strings).
abstract class QuranCache {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Hive-backed cache (box `quran_cache`). Not user data: kept on sign-out.
/// Failures (e.g. Hive not initialised in tests) degrade to "no cache".
class HiveQuranCache implements QuranCache {
  static const boxName = 'quran_cache';

  Future<Box<String>?> _box() async {
    if (!AppInitStatus.hiveReady) return null;
    try {
      return await Hive.openBox<String>(boxName);
    } catch (e) {
      debugPrint('Quran cache unavailable: $e');
      return null;
    }
  }

  @override
  Future<String?> read(String key) async {
    try {
      return (await _box())?.get(key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await (await _box())?.put(key, value);
    } catch (_) {}
  }
}

class QuranRepository {
  final String baseUrl = 'https://api.alquran.cloud/v1';
  static const Duration requestTimeout = Duration(seconds: 20);

  static const String arabicEdition = 'quran-uthmani';
  static const String audioEdition = 'ar.alafasy';

  /// Human-voice translation recitations on the Islamic Network CDN
  /// (language → "bitrate/edition"). Urdu: Shamshad Ali Khan; English:
  /// Ibrahim Walk; Farsi: Hedayatfar (Fooladvand); Turkish: Diyanet Vakfı.
  static const Map<String, String> _translationAudio = {
    'ur': '64/ur.khan',
    'en': '192/en.walk',
    'fa': '40/fa.hedayatfarfooladvand',
    'tr': '128/tr.vakfi-audio',
  };

  /// Reader of the human-voice translation for [languageCode], if any.
  static String? translationReciter(String languageCode) =>
      switch (languageCode) {
        'ur' => 'Shamshad Ali Khan',
        'en' => 'Ibrahim Walk',
        'fa' => 'Hedayatfar',
        'tr' => 'Diyanet Vakfı',
        _ => null,
      };

  /// MP3 of ayah [globalAyahNumber] (1..6236) recited by Mishary Alafasy.
  static String arabicAudioUrl(int globalAyahNumber) =>
      'https://cdn.islamic.network/quran/audio/128/$audioEdition/$globalAyahNumber.mp3';

  /// MP3 of the translation of ayah [globalAyahNumber] (1..6236) read by a
  /// person, or null when there is none for [languageCode] (then use TTS).
  static String? translationAudioUrl(
    String languageCode,
    int globalAyahNumber,
  ) {
    final path = _translationAudio[languageCode];
    if (path == null || globalAyahNumber < 1) return null;
    return 'https://cdn.islamic.network/quran/audio/$path/$globalAyahNumber.mp3';
  }

  /// Text editions match the human-voice audio (see [_translationAudio]):
  /// English Saheeh International (read by Ibrahim Walk).
  static const String defaultTranslationEdition = 'en.sahih';

  /// alquran.cloud translation edition for an app language.
  /// ar uses the Tafsir al-Muyassar (simplified Arabic explanation).
  static String translationEditionFor(String languageCode) {
    switch (languageCode) {
      case 'ur':
        return 'ur.jalandhry';
      case 'tr':
        return 'tr.vakfi';
      case 'fa':
        return 'fa.fooladvand';
      case 'ar':
        return 'ar.muyassar';
      case 'en':
      default:
        return defaultTranslationEdition;
    }
  }

  /// Translators to choose from, per translation language (first = the
  /// bundled, offline default). Others download per surah on first use.
  static const Map<String, List<(String, String)>> translators = {
    'ur': [
      ('ur.jalandhry', 'فتح محمد جالندھری'),
      ('ur.kanzuliman', 'احمد رضا خان (کنز الایمان)'),
      ('ur.maududi', 'ابوالاعلیٰ مودودی (تفہیم القرآن)'),
      ('ur.qadri', 'طاہر القادری (عرفان القرآن)'),
      ('ur.junagarhi', 'محمد جوناگڑھی'),
      ('ur.ahmedali', 'احمد علی'),
      ('ur.jawadi', 'علامہ ذیشان حیدر جوادی'),
      ('ur.najafi', 'محمد حسین نجفی'),
    ],
    'en': [
      ('en.sahih', 'Saheeh International'),
      ('en.hilali', 'Hilali & Muhsin Khan'),
      ('en.yusufali', 'Abdullah Yusuf Ali'),
      ('en.pickthall', 'Marmaduke Pickthall'),
      ('en.maududi', 'Abul Ala Maududi'),
      ('en.ahmedraza', 'Ahmed Raza Khan'),
      ('en.itani', 'Clear Quran (Talal Itani)'),
      ('en.wahiduddin', 'Wahiduddin Khan'),
    ],
  };

  /// Whether [edition] is one of [translators] (or a language default).
  static bool isKnownEdition(String edition) =>
      translators.values.any((l) => l.any((t) => t.$1 == edition)) ||
      const [
        'tr',
        'fa',
        'ar',
        'ur',
        'en',
      ].any((l) => translationEditionFor(l) == edition);

  final http.Client _client;
  final QuranCache _cache;

  /// The Quran text shipped in the app: read first, so the Quran works
  /// offline from the first launch. Null = network/cache only (tests).
  final QuranBundle? _bundle;

  QuranRepository({
    http.Client? client,
    QuranCache? cache,
    QuranBundle? bundle,
    bool Function()? useIndoPak,
  }) : _client = client ?? http.Client(),
       _cache = cache ?? HiveQuranCache(),
       _bundle = bundle,
       _useIndoPak = useIndoPak;

  /// Whether the Arabic text should be in IndoPak script (asked on every
  /// load, so a change in Settings applies to the next surah opened).
  final bool Function()? _useIndoPak;

  /// [ayahs] with their Arabic text in IndoPak script when that is on
  /// and bundled; unchanged otherwise.
  Future<List<Ayah>> _withScript(List<Ayah> ayahs) async {
    if (_useIndoPak?.call() != true) return ayahs;
    final texts = await _bundle?.indoPak();
    if (texts == null) return ayahs;
    return [
      for (final a in ayahs)
        a.number >= 1 && a.number <= texts.length
            ? a.copyWith(text: texts[a.number - 1])
            : a,
    ];
  }

  Future<Map<String, dynamic>> _getJson(String path) async {
    final http.Response response;
    try {
      response = await _client
          .get(Uri.parse('$baseUrl$path'))
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const QuranLoadException('Request timed out');
    } catch (e) {
      throw QuranLoadException('Network error: $e');
    }
    if (response.statusCode != 200) {
      throw QuranLoadException('Server returned ${response.statusCode}');
    }
    try {
      // Always decode as UTF-8 (the server may omit the charset).
      final decoded = json.decode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic> || decoded['data'] == null) {
        throw const FormatException('missing data');
      }
      return decoded;
    } catch (_) {
      throw const QuranLoadException('Invalid response from server');
    }
  }

  // ── Surah list ──────────────────────────────────────────────────────────────
  static const _surahListKey = 'surah_list';

  /// Cached list first (refreshed in the background); [forceRefresh] goes
  /// to the network and falls back to the cache on failure.
  Future<List<Surah>> getSurahs({bool forceRefresh = false}) async {
    final bundled = await _bundledSurahs();
    if (bundled != null) return bundled;
    if (!forceRefresh) {
      final cached = await _cachedSurahs();
      if (cached != null) {
        unawaited(_fetchSurahs().then((_) {}, onError: (_) {}));
        return cached;
      }
    }
    try {
      return await _fetchSurahs();
    } on QuranLoadException {
      final cached = await _cachedSurahs();
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<List<Surah>> _fetchSurahs() async {
    final data = await _getJson('/surah');
    final List<Surah> surahs;
    try {
      final List<dynamic> surahsJson = data['data'];
      surahs = surahsJson.map((json) => Surah.fromJson(json)).toList();
    } catch (_) {
      throw const QuranLoadException('Invalid surah list');
    }
    await _cache.write(_surahListKey, json.encode(data['data']));
    return surahs;
  }

  Future<List<Surah>?> _bundledSurahs() async {
    try {
      final list = await _bundle?.surahList();
      if (list == null) return null;
      return list
          .map((j) => Surah.fromJson(Map<String, dynamic>.from(j as Map)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<List<Surah>?> _cachedSurahs() async {
    final raw = await _cache.read(_surahListKey);
    if (raw == null) return null;
    try {
      final list = json.decode(raw) as List;
      final surahs =
          list.map((j) => Surah.fromJson(j as Map<String, dynamic>)).toList();
      return surahs.isEmpty ? null : surahs;
    } catch (_) {
      return null;
    }
  }

  // ── Surah detail ────────────────────────────────────────────────────────────
  static String _ayahsKey(int surah, String edition) =>
      'ayahs_${surah}_$edition';

  /// Arabic text + [translationEdition] (see [translationEditionFor]) +
  /// audio. Each edition is cached separately, so a surah opened once works
  /// offline. [forceRefresh] bypasses the cache.
  Future<List<Ayah>> getSurahWithTranslation(
    int number, {
    String translationEdition = defaultTranslationEdition,
    bool forceRefresh = false,
  }) async {
    final editions = [arabicEdition, translationEdition, audioEdition];
    final results = await Future.wait(
      editions.map((e) => _editionAyahs(number, e, forceRefresh)),
    );
    final lists = [for (final r in results) r.ayahs];
    final arAyahs = lists[0];
    final trAyahs = lists[1];
    final audioAyahs = lists[2];
    if (arAyahs.isEmpty ||
        arAyahs.length != trAyahs.length ||
        arAyahs.length != audioAyahs.length) {
      throw const QuranLoadException('Surah data is incomplete');
    }
    final combined = combineAyahs(number, arAyahs, trAyahs, audioAyahs);
    // Cache only consistent data, and only what came from the network.
    for (var i = 0; i < editions.length; i++) {
      if (!results[i].fromNetwork) continue;
      await _cache.write(_ayahsKey(number, editions[i]), json.encode(lists[i]));
    }
    return _withScript(combined);
  }

  static String _juzKey(int juz, String edition) => 'juz_${juz}_$edition';

  /// A whole para (juz): Arabic + [translationEdition] + audio, each edition
  /// cached so a para opened once works offline. Ayahs carry their surah
  /// ([Ayah.surahNumber]); the bismillah is stripped from each surah's first
  /// ayah as for single surahs.
  Future<List<Ayah>> getJuz(
    int juz, {
    String translationEdition = defaultTranslationEdition,
    bool forceRefresh = false,
  }) async {
    if (juz < 1 || juz > 30) {
      throw const QuranLoadException('Invalid para');
    }
    final editions = [arabicEdition, translationEdition, audioEdition];
    final lists = await Future.wait(
      editions.map((e) => _juzAyahs(juz, e, forceRefresh)),
    );
    final ayahs = [for (final l in lists) l.ayahs];
    if (ayahs[0].isEmpty ||
        ayahs[0].length != ayahs[1].length ||
        ayahs[0].length != ayahs[2].length) {
      throw const QuranLoadException('Para data is incomplete');
    }
    final combined = combineJuzAyahs(ayahs[0], ayahs[1], ayahs[2]);
    // Save only what came from the network; cached copies are unchanged.
    for (var i = 0; i < editions.length; i++) {
      if (!lists[i].fromNetwork) continue;
      await _cache.write(_juzKey(juz, editions[i]), json.encode(ayahs[i]));
    }
    return _withScript(combined);
  }

  Future<({List ayahs, bool fromNetwork})> _juzAyahs(
    int juz,
    String edition,
    bool force,
  ) async {
    final (from, to) = QuranBundle.juzRange(juz);
    final bundled = await _bundle?.ayahs(edition, from, to, withSurah: true);
    if (bundled != null) return (ayahs: bundled, fromNetwork: false);
    Future<List?> cached() async {
      final raw = await _cache.read(_juzKey(juz, edition));
      if (raw == null) return null;
      try {
        final list = json.decode(raw) as List;
        return list.isEmpty ? null : list;
      } catch (_) {
        return null;
      }
    }

    if (!force) {
      final c = await cached();
      if (c != null) return (ayahs: c, fromNetwork: false);
    }
    try {
      final response = await _getJson('/juz/$juz/$edition');
      try {
        return (ayahs: response['data']['ayahs'] as List, fromNetwork: true);
      } catch (_) {
        throw const QuranLoadException('Invalid para data');
      }
    } on QuranLoadException {
      if (force) {
        final c = await cached();
        if (c != null) return (ayahs: c, fromNetwork: false);
      }
      rethrow;
    }
  }

  /// Merges a para's three editions. Public for testing.
  static List<Ayah> combineJuzAyahs(
    List arAyahs,
    List translationAyahs,
    List audioAyahs,
  ) {
    return List.generate(arAyahs.length, (i) {
      var ayah = Ayah.fromJson(arAyahs[i]);
      final surah = ayah.surahNumber;
      if (ayah.numberInSurah == 1 &&
          surah != null &&
          ArabicText.surahHasBismillahPrefix(surah)) {
        ayah = ayah.copyWith(text: ArabicText.stripBismillah(ayah.text));
      }
      final audio = audioAyahs[i];
      return ayah.copyWith(
        translation: translationAyahs[i]['text'],
        audio: audio['audio'],
        audioSecondary:
            audio['audioSecondary'] != null
                ? List<String>.from(audio['audioSecondary'])
                : null,
      );
    });
  }

  Future<({List ayahs, bool fromNetwork})> _editionAyahs(
    int surah,
    String edition,
    bool force,
  ) async {
    final (from, to) = QuranBundle.surahRange(surah);
    final bundled = await _bundle?.ayahs(edition, from, to);
    if (bundled != null) return (ayahs: bundled, fromNetwork: false);
    if (!force) {
      final cached = await _cachedAyahs(surah, edition);
      if (cached != null) return (ayahs: cached, fromNetwork: false);
    }
    try {
      final response = await _getJson('/surah/$surah/$edition');
      try {
        return (ayahs: response['data']['ayahs'] as List, fromNetwork: true);
      } catch (_) {
        throw const QuranLoadException('Invalid surah data');
      }
    } on QuranLoadException {
      if (force) {
        final cached = await _cachedAyahs(surah, edition);
        if (cached != null) return (ayahs: cached, fromNetwork: false);
      }
      rethrow;
    }
  }

  Future<List?> _cachedAyahs(int surah, String edition) async {
    final raw = await _cache.read(_ayahsKey(surah, edition));
    if (raw == null) return null;
    try {
      final list = json.decode(raw) as List;
      return list.isEmpty ? null : list;
    } catch (_) {
      return null;
    }
  }

  /// Merges the three editions into one list. Public for testing.
  static List<Ayah> combineAyahs(
    int surahNumber,
    List arAyahs,
    List translationAyahs,
    List audioAyahs,
  ) {
    return List.generate(arAyahs.length, (i) {
      var ayah = Ayah.fromJson(arAyahs[i]);
      if (i == 0 && ArabicText.surahHasBismillahPrefix(surahNumber)) {
        ayah = ayah.copyWith(text: ArabicText.stripBismillah(ayah.text));
      }
      final audio = audioAyahs[i];
      return ayah.copyWith(
        translation: translationAyahs[i]['text'],
        audio: audio['audio'],
        audioSecondary:
            audio['audioSecondary'] != null
                ? List<String>.from(audio['audioSecondary'])
                : null,
      );
    });
  }
}
