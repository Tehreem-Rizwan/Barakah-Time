import 'dart:convert';

import 'package:barakah_time/data/repositories/quran_repository.dart';
import 'package:barakah_time/data/repositories/word_by_word_repository.dart';
import 'package:barakah_time/presentation/widgets/widgets.dart';
import 'package:barakah_time/presentation/widgets/word_by_word_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryCache implements QuranCache {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

/// Shape of a Quran.com `verses/by_chapter` response (trimmed).
final _response = json.encode({
  'verses': [
    {
      'id': 1,
      'verse_key': '1:1',
      'words': [
        {
          'char_type_name': 'word',
          'text_uthmani': 'بِسْمِ',
          'translation': {'text': 'ساتھ نام'},
        },
        {
          'char_type_name': 'word',
          'text_uthmani': 'ٱللَّهِ',
          'translation': {'text': 'اللہ کے'},
        },
        {
          'char_type_name': 'end',
          'text_uthmani': '١',
          'translation': {'text': '(۱)'},
        },
      ],
    },
    {
      'id': 2,
      'verse_key': '1:2',
      'words': [
        {
          'char_type_name': 'word',
          'text_uthmani': 'ٱلْحَمْدُ',
          'translation': {'text': 'سب تعریف'},
        },
      ],
    },
  ],
});

void main() {
  test('parses words per global ayah number, without ayah-end markers', () {
    final words = WordByWordRepository.parseResponse(_response);
    expect(words.keys, [1, 2]);
    expect(words[1], const [
      QuranWord('بِسْمِ', 'ساتھ نام'),
      QuranWord('ٱللَّهِ', 'اللہ کے'),
    ]);
    expect(words[2], const [QuranWord('ٱلْحَمْدُ', 'سب تعریف')]);
  });

  test('cache form round-trips', () {
    final words = WordByWordRepository.parseResponse(_response);
    final raw = WordByWordRepository.encodeCached(words);
    expect(WordByWordRepository.decodeCached(raw), words);
  });

  test('meaning language: app translation language, else Urdu', () {
    for (final l in ['ur', 'en', 'tr', 'fa']) {
      expect(WordByWordRepository.languageFor(l), l);
    }
    expect(WordByWordRepository.languageFor('ar'), 'ur');
  });

  test('fetches once, then works offline from the cache', () async {
    final cache = _MemoryCache();
    final urls = <Uri>[];
    var online = true;
    final client = MockClient((req) async {
      urls.add(req.url);
      if (!online) throw Exception('offline');
      return http.Response.bytes(utf8.encode(_response), 200);
    });
    final repo = WordByWordRepository(client: client, cache: cache);

    final first = await repo.surah(1, 'ur');
    expect(first[1]!.first.meaning, 'ساتھ نام');
    expect(urls.single.path, '/api/v4/verses/by_chapter/1');
    expect(urls.single.queryParameters['language'], 'ur');
    expect(cache.data.keys, [
      WordByWordRepository.cacheKey('chapter', 1, 'ur'),
    ]);

    online = false;
    final again = await repo.surah(1, 'ur');
    expect(again, first);
    expect(urls, hasLength(1)); // served from the cache
  });

  test('para uses the juz endpoint; Arabic app falls back to Urdu', () async {
    final urls = <Uri>[];
    final repo = WordByWordRepository(
      client: MockClient((req) async {
        urls.add(req.url);
        return http.Response.bytes(utf8.encode(_response), 200);
      }),
      cache: _MemoryCache(),
    );
    await repo.juz(30, 'ar');
    expect(urls.single.path, '/api/v4/verses/by_juz/30');
    expect(urls.single.queryParameters['language'], 'ur');
  });

  test('network or server failure is a QuranLoadException', () async {
    final down = WordByWordRepository(
      client: MockClient((_) async => throw Exception('offline')),
      cache: _MemoryCache(),
    );
    expect(down.surah(1, 'ur'), throwsA(isA<QuranLoadException>()));

    final broken = WordByWordRepository(
      client: MockClient((_) async => http.Response('nope', 500)),
      cache: _MemoryCache(),
    );
    expect(broken.surah(1, 'ur'), throwsA(isA<QuranLoadException>()));
  });

  testWidgets('shows each word with its meaning, without overflow', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final words = [
      for (var i = 0; i < 12; i++)
        QuranWord('ٱلْحَمْدُ', i.isEven ? 'سب تعریف' : 'جو بے حد مہربان ہے'),
    ];
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder:
            (_, _) => MaterialApp(
              theme: AppTheme.dark(const Locale('en'), useGoogleFonts: false),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: WordByWordView(
                    words: words,
                    fontSize: 22,
                    meaningIsLtr: false,
                  ),
                ),
              ),
            ),
      ),
    );
    await tester.pump();
    expect(find.text('ٱلْحَمْدُ'), findsNWidgets(12));
    expect(find.text('جو بے حد مہربان ہے'), findsNWidgets(6));
    expect(tester.takeException(), isNull);
  });
}
