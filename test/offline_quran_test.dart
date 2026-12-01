import 'package:barakah_time/core/constants/quran_meta.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:barakah_time/data/repositories/quran_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// No internet: every request fails.
final _offline = MockClient((_) async => throw Exception('no internet'));

class _MemoryCache implements QuranCache {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MemoryCache cache;
  late QuranRepository repo;
  setUp(() {
    cache = _MemoryCache();
    repo = QuranRepository(
      client: _offline,
      cache: cache,
      bundle: QuranBundle(),
    );
  });

  test('surah list works offline', () async {
    final surahs = await repo.getSurahs();
    expect(surahs.length, 114);
    expect(surahs.first.englishName, 'Al-Faatiha');
    expect(surahs[17].numberOfAyahs, 110);
    expect(surahs.last.number, 114);
  });

  test('a surah opens offline with translation and audio', () async {
    final fatiha = await repo.getSurahWithTranslation(1);
    expect(fatiha.length, 7);
    expect(fatiha.first.text, startsWith('بِسْمِ'));
    expect(fatiha.first.translation, contains('Allah'));
    expect(
      fatiha.first.audio,
      'https://cdn.islamic.network/quran/audio/128/ar.alafasy/1.mp3',
    );
    expect(fatiha.last.number, 7);

    // Bismillah stripped from Al-Baqarah 1, as with the online data.
    final baqarah = await repo.getSurahWithTranslation(
      2,
      translationEdition: 'ur.jalandhry',
    );
    expect(baqarah.length, 286);
    expect(baqarah.first.text, isNot(contains('بِسْمِ')));
    expect(baqarah[254].number, 262); // Ayat al-Kursi
    expect(baqarah[254].juz, 3);
    // Nothing was fetched or re-saved.
    expect(cache.data, isEmpty);
  });

  test('every surah in every bundled language is complete', () async {
    for (final edition in QuranBundle.editions) {
      for (var s = 1; s <= 114; s++) {
        final ayahs = await repo.getSurahWithTranslation(
          s,
          translationEdition: edition,
        );
        expect(ayahs.length, kSurahAyahCounts[s - 1], reason: '$edition $s');
        expect(
          ayahs.every(
            (a) => a.text.isNotEmpty && (a.translation ?? '').isNotEmpty,
          ),
          isTrue,
          reason: '$edition $s',
        );
      }
    }
  });

  test('every para opens offline and the paras cover the Quran', () async {
    var total = 0;
    var next = 1;
    for (var juz = 1; juz <= 30; juz++) {
      final ayahs = await repo.getJuz(juz, translationEdition: 'fa.fooladvand');
      expect(ayahs.first.number, next, reason: 'para $juz starts');
      expect(ayahs.every((a) => a.juz == juz), isTrue, reason: 'para $juz');
      expect(ayahs.every((a) => a.surahNumber != null), isTrue);
      next = ayahs.last.number + 1;
      total += ayahs.length;
    }
    expect(total, 6236);
    final amma = await repo.getJuz(30);
    expect(amma.first.surahEnglishName, 'An-Naba');
    expect(amma.last.surahNumber, 114);
    expect(cache.data, isEmpty);
  });

  test(
    'a translation that is not bundled still comes from the internet',
    () async {
      var asked = '';
      final online = QuranRepository(
        cache: cache,
        bundle: QuranBundle(),
        client: MockClient((req) async {
          asked = req.url.path;
          return http.Response(
            '{"code":200,"data":{"ayahs":['
            '{"number":1,"text":"x"},{"number":2,"text":"x"},'
            '{"number":3,"text":"x"},{"number":4,"text":"x"},'
            '{"number":5,"text":"x"},{"number":6,"text":"x"},'
            '{"number":7,"text":"x"}]}}',
            200,
          );
        }),
      );
      final ayahs = await online.getSurahWithTranslation(
        1,
        translationEdition: 'en.asad',
      );
      expect(asked, '/v1/surah/1/en.asad');
      expect(ayahs.first.translation, 'x');
      expect(ayahs.first.text, startsWith('بِسْمِ'));
      // Only the downloaded edition is saved.
      expect(cache.data.keys, ['ayahs_1_en.asad']);
    },
  );
}
