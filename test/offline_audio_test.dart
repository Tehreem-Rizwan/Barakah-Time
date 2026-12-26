import 'dart:io';

import 'package:barakah_time/core/services/audio_cache.dart';
import 'package:barakah_time/core/services/offline_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tmp;
  late SharedPreferences prefs;
  late List<String> requested;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('offline_audio_test');
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    requested = [];
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  OfflineAudio make({
    Future<http.Response> Function(http.Request)? handler,
    AudioCache? cache,
  }) => OfflineAudio(
    prefs: prefs,
    baseDir: () async => tmp,
    cache: cache,
    client: MockClient(
      handler ??
          (req) async {
            requested.add(req.url.toString());
            return http.Response.bytes([1, 2, 3], 200);
          },
    ),
  );

  test('urls: recitation, plus the translation voice when there is one', () {
    // Al-Fatihah has 7 ayahs.
    expect(OfflineAudio.urlsFor(1), hasLength(7));
    expect(OfflineAudio.urlsFor(1, translationLang: 'ur'), hasLength(14));
    // Arabic has no human-voice translation.
    expect(OfflineAudio.urlsFor(1, translationLang: 'ar'), hasLength(7));
    expect(OfflineAudio.urlsFor(114).first, endsWith('/6231.mp3'));
  });

  test('downloads a surah and remembers it', () async {
    final offline = make();
    expect(offline.isDownloaded(1, translationLang: 'ur'), isFalse);

    await offline.downloadSurah(1, translationLang: 'ur');

    expect(requested, hasLength(14));
    expect(offline.isDownloaded(1, translationLang: 'ur'), isTrue);
    expect(offline.isDownloaded(1), isTrue);
    // Recitation only: the English voice still needs downloading.
    expect(offline.isDownloaded(1, translationLang: 'en'), isFalse);
    expect(offline.downloadedCount, 1);
    for (final url in OfflineAudio.urlsFor(1, translationLang: 'ur')) {
      expect(await offline.savedFile(url), isNotNull, reason: url);
    }
    expect(await offline.sizeBytes(), 14 * 3);

    // Kept across app restarts.
    expect(make().isDownloaded(1, translationLang: 'ur'), isTrue);
  });

  test('no internet: stops, marks nothing and leaves no half files', () async {
    final offline = make(
      handler: (_) async => throw const SocketException('offline'),
    );
    await offline.downloadSurah(1);

    expect(offline.lastFailed, isTrue);
    expect(offline.isDownloaded(1), isFalse);
    expect(offline.isBusy, isFalse);
    final names = [
      await for (final f in (await offline.directory()).list())
        f.uri.pathSegments.last,
    ];
    expect(names.where((n) => n.endsWith('.mp3')), isEmpty);
  });

  test('copies recitations already saved while listening', () async {
    final cache = AudioCache(baseDir: () async => tmp);
    final first = OfflineAudio.urlsFor(1).first;
    await (await cache.fileFor(first)).writeAsBytes([9, 9]);

    final offline = make(cache: cache);
    await offline.downloadSurah(1);

    expect(requested, hasLength(6));
    expect(requested, isNot(contains(first)));
    expect(await (await offline.savedFile(first))!.readAsBytes(), [9, 9]);
  });

  test('deletes one surah, or everything', () async {
    final offline = make();
    await offline.downloadSurah(1);
    await offline.downloadSurah(2 + 110); // surah 112, 4 ayahs

    await offline.deleteSurah(1);
    expect(offline.isDownloaded(1), isFalse);
    expect(await offline.savedFile(OfflineAudio.urlsFor(1).first), isNull);
    expect(offline.isDownloaded(112), isTrue);

    await offline.deleteAll();
    expect(offline.downloadedCount, 0);
    expect(await offline.sizeBytes(), 0);
  });

  test('queued surahs download one after another', () async {
    final offline = make();
    final a = offline.downloadSurah(112);
    final b = offline.downloadSurah(113);
    expect(offline.isPending(113), isTrue);
    await Future.wait([a, b]);
    expect(offline.isDownloaded(112), isTrue);
    expect(offline.isDownloaded(113), isTrue);
    expect(offline.isPending(113), isFalse);
  });
}
