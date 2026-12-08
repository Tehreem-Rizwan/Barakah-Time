import 'dart:convert';

import 'package:barakah_time/core/constants/hadith_books.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:barakah_time/data/repositories/hadith_repository.dart';
import 'package:barakah_time/data/repositories/quran_repository.dart';
import 'package:barakah_time/data/repositories/quran_search.dart';
import 'package:barakah_time/data/repositories/tafsir_repository.dart';
import 'package:barakah_time/presentation/blocs/quran_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryCache implements QuranCache {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

http.Response _json(Object body) =>
    http.Response.bytes(utf8.encode(json.encode(body)), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('translators', () {
    test('every listed translator belongs to its language', () {
      QuranRepository.translators.forEach((lang, list) {
        expect(list.first.$1, QuranRepository.translationEditionFor(lang));
        for (final (id, name) in list) {
          expect(id.split('.').first, lang);
          expect(name, isNotEmpty);
          expect(QuranRepository.isKnownEdition(id), isTrue);
        }
      });
      expect(QuranRepository.isKnownEdition('xx.unknown'), isFalse);
    });

    test('chosen translator is used for its language only', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final bloc = QuranBloc(QuranRepository(), prefs: prefs);
      expect(bloc.translationEdition, 'ur.jalandhry');

      bloc.add(SetTranslationEdition('ur.maududi'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.translationEdition, 'ur.maududi');
      expect(bloc.translationLanguage, 'ur');

      // Another language: its default translator, not the Urdu one.
      bloc.add(SetTranslationLanguage('tr'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.translationEdition, 'tr.vakfi');

      // Back to Urdu: the chosen translator again.
      bloc.add(SetTranslationLanguage('ur'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.translationEdition, 'ur.maududi');

      // Picking an English translator switches the language too.
      bloc.add(SetTranslationEdition('en.hilali'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.translationLanguage, 'en');
      expect(bloc.translationEdition, 'en.hilali');
      await bloc.close();
    });
  });

  group('tafsir', () {
    test('HTML becomes readable text', () {
      expect(
        TafsirRepository.htmlToText(
          '<h2>Title</h2><p class="ur">اس سورت کا نام <span>«فاتحہ»</span>'
          '&nbsp;ہے۔</p><p>Second &amp; last</p>',
        ),
        'Title\n\nاس سورت کا نام «فاتحہ» ہے۔\n\nSecond & last',
      );
      // A heading glued to the next paragraph gets its own line.
      expect(
        TafsirRepository.htmlToText('باب<p>یہ آیت الکرسی ہے</p>'),
        'باب\n\nیہ آیت الکرسی ہے',
      );
    });

    test('default follows the language; Urdu otherwise', () {
      expect(TafsirRepository.defaultFor('ur').id, 160);
      expect(TafsirRepository.defaultFor('en').language, 'en');
      expect(TafsirRepository.defaultFor('tr').language, 'ur');
      expect(TafsirRepository.byId(159)?.language, 'ur');
      expect(TafsirRepository.byId(1), isNull);
    });

    test('fetched once, then served offline from the cache', () async {
      final urls = <Uri>[];
      var online = true;
      final repo = TafsirRepository(
        client: MockClient((req) async {
          urls.add(req.url);
          if (!online) throw Exception('offline');
          return _json({
            'tafsir': {'text': '<p>تفسیر</p>'},
          });
        }),
        cache: _MemoryCache(),
      );
      expect(await repo.tafsir(160, 2, 255), 'تفسیر');
      expect(urls.single.path, '/api/v4/tafsirs/160/by_ayah/2:255');
      online = false;
      expect(await repo.tafsir(160, 2, 255), 'تفسیر');
      expect(urls, hasLength(1));
    });

    test('offline without cache is a QuranLoadException', () {
      final repo = TafsirRepository(
        client: MockClient((_) async => throw Exception('offline')),
        cache: _MemoryCache(),
      );
      expect(repo.tafsir(160, 1, 1), throwsA(isA<QuranLoadException>()));
    });
  });

  group('Quran search', () {
    test('normalise drops diacritics and unifies letter variants', () {
      expect(QuranSearch.normalise('ٱلرَّحْمَٰنِ'), 'الرحمن');
      expect(QuranSearch.normalise('إِيَّاكَ'), 'اياک');
      expect(QuranSearch.normalise('مہربان، رحم!'), 'مهربان رحم');
      expect(QuranSearch.normalise('  The  MERCIFUL. '), 'the merciful');
    });

    final search = QuranSearch(QuranBundle());

    test('finds Arabic without diacritics', () async {
      final hits = await search.search('الرحمن الرحيم', [
        QuranBundle.arabicEdition,
      ]);
      expect(hits.first.ayah, 1); // 1:1
      expect(hits.map((h) => (h.surah, h.ayahInSurah)), contains((1, 3)));
    });

    test('finds Urdu and English translations, all words', () async {
      final ur = await search.search('بڑا مہربان', ['ur.jalandhry']);
      expect(ur.first.surah, 1);
      expect(ur.first.edition, 'ur.jalandhry');

      final en = await search.search('kursi extends', ['en.sahih']);
      expect(en.map((h) => (h.surah, h.ayahInSurah)), contains((2, 255)));
    });

    test('short queries and no matches return nothing', () async {
      expect(await search.search('a', ['en.sahih']), isEmpty);
      expect(await search.search('zzqqxx', ['en.sahih']), isEmpty);
    });

    test('results are capped and in Quran order', () async {
      final hits = await search.search('allah', ['en.sahih']);
      expect(hits.length, QuranSearch.maxResults);
      final order = hits.map((h) => h.ayah).toList();
      expect(order, [...order]..sort());
    });
  });

  group('hadith', () {
    test('generated book list is complete and consistent', () {
      expect(
        kHadithBooks.map((b) => b.key),
        containsAll([
          'bukhari',
          'muslim',
          'abudawud',
          'tirmidhi',
          'nasai',
          'ibnmajah',
        ]),
      );
      for (final b in kHadithBooks) {
        expect(b.sections, isNotEmpty, reason: b.key);
        for (final s in b.sections) {
          expect(s.count, greaterThan(0), reason: '${b.key} ${s.number}');
          expect(s.name, isNotEmpty);
        }
      }
      // Totals match the source (Muslim's number ranges used to inflate it).
      expect({
        for (final b in kHadithBooks) b.key: b.hadithCount,
      }, containsPair('muslim', 7563));
      expect(kHadithBooks.first.hadithCount, greaterThan(7000));
    });

    test('merge joins Arabic, translation and grades by number', () {
      final merged = HadithRepository.merge(
        [
          {'hadithnumber': 1, 'text': 'عربی ١'},
          {'hadithnumber': 2, 'text': 'عربی ٢'},
          {'hadithnumber': 3, 'text': ''},
        ],
        [
          {'hadithnumber': 2, 'text': 'ترجمہ ٢'},
          {'hadithnumber': 1, 'text': 'ترجمہ ١'},
          {'hadithnumber': 3, 'text': ' '},
        ],
        [
          {
            'hadithnumber': 1,
            'grades': [
              {'name': 'Al-Albani', 'grade': 'Sahih'},
              {'name': 'X', 'grade': ''},
            ],
          },
        ],
      );
      expect(merged.map((h) => h.numberLabel), ['1', '2']);
      expect(merged.first.translation, 'ترجمہ ١');
      expect(merged.first.grades, ['Al-Albani: Sahih']);
      expect(merged.last.grades, isEmpty);
    });

    test('Urdu when available, else English', () {
      final bukhari = kHadithBooks.firstWhere((b) => b.key == 'bukhari');
      final nawawi = kHadithBooks.firstWhere((b) => b.key == 'nawawi');
      expect(HadithRepository.languageFor(bukhari, 'ur'), 'urd');
      expect(HadithRepository.languageFor(bukhari, 'en'), 'eng');
      expect(HadithRepository.languageFor(nawawi, 'ur'), 'eng');
    });

    test('a chapter downloads once (3 editions) then works offline', () async {
      final paths = <String>[];
      var online = true;
      final cache = _MemoryCache();
      final repo = HadithRepository(
        cache: cache,
        client: MockClient((req) async {
          paths.add(req.url.path);
          if (!online) throw Exception('offline');
          final edition = req.url.pathSegments[req.url.pathSegments.length - 3];
          return _json({
            'hadiths': [
              {
                'hadithnumber': 1,
                'text': '$edition text',
                'grades': [
                  if (edition.startsWith('eng'))
                    {'name': 'Al-Albani', 'grade': 'Sahih'},
                ],
              },
            ],
          });
        }),
      );
      final bukhari = kHadithBooks.first;
      final first = await repo.section(bukhari, 1, 'ur');
      expect(first.single.arabic, 'ara-bukhari text');
      expect(first.single.translation, 'urd-bukhari text');
      expect(first.single.grades, ['Al-Albani: Sahih']);
      expect(paths, hasLength(3));
      expect(paths, contains(endsWith('/urd-bukhari/sections/1.min.json')));

      online = false;
      final again = await repo.section(bukhari, 1, 'ur');
      expect(again.single.translation, 'urd-bukhari text');
      expect(paths, hasLength(3));
    });

    test('offline without cache is a QuranLoadException', () {
      final repo = HadithRepository(
        client: MockClient((_) async => throw Exception('offline')),
        cache: _MemoryCache(),
      );
      expect(
        repo.section(kHadithBooks.first, 1, 'ur'),
        throwsA(isA<QuranLoadException>()),
      );
    });
  });
}
