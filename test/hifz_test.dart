import 'package:barakah_time/core/localization/app_localizations.dart';
import 'package:barakah_time/core/services/audio_service.dart';
import 'package:barakah_time/core/utils/hifz.dart';
import 'package:barakah_time/domain/entities/ayah.dart';
import 'package:barakah_time/injection_container.dart';
import 'package:barakah_time/presentation/pages/hifz_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudio implements AudioService {
  final calls = <({List<String> urls, String? mediaId, int repeat})>[];
  final played = <String>[];
  bool stopped = false;

  AudioStatus current = AudioStatus.idle;
  @override
  AudioStatus get status => current;
  @override
  Stream<AudioStatus> get statusStream => Stream.value(AudioStatus.idle);
  @override
  Stream<String> get errorStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<int?> get currentIndexStream => const Stream.empty();
  @override
  int? get currentIndex => null;
  @override
  Stream<int> get repeatPassStream => const Stream.empty();
  @override
  int get repeatPass => 1;
  @override
  int get repeatTotal => 1;
  @override
  Future<void> playList(
    List<String> urls, {
    String? title,
    String? artist,
    String? mediaId,
    int repeat = 1,
  }) async => calls.add((urls: urls, mediaId: mediaId, repeat: repeat));
  @override
  Future<void> playUrl(
    String url, {
    String? title,
    String? artist,
    String? mediaId,
  }) async => played.add(url);
  @override
  Future<void> stop() async => stopped = true;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// Al-Fatiha 2..4 style ayahs (global numbers 2..7).
Ayah _ayah(int n, String text) => Ayah(
  number: n,
  text: text,
  numberInSurah: n,
  juz: 1,
  manzil: 1,
  page: 1,
  ruku: 1,
  hizbQuarter: 1,
  audio: 'https://cdn.example/$n.mp3',
);

final _ayahs = [
  _ayah(1, 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ'),
  _ayah(2, 'ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'),
  _ayah(3, 'مَٰلِكِ يَوْمِ ٱلدِّينِ'),
  _ayah(4, 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ'),
  _ayah(5, 'ٱهْدِنَا ٱلصِّرَٰطَ ٱلْمُسْتَقِيمَ'),
  _ayah(6, 'صِرَٰطَ ٱلَّذِينَ أَنْعَمْتَ عَلَيْهِمْ'),
];

Future<(_FakeAudio, SharedPreferences)> _pump(
  WidgetTester tester, {
  int initialIndex = 0,
  List<Ayah>? ayahs,
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await tester.binding.setSurfaceSize(const Size(390, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await sl.reset();
  final audio = _FakeAudio();
  sl.registerSingleton<AudioService>(audio);
  sl.registerSingleton<SharedPreferences>(prefs);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder:
          (_, __) => MaterialApp(
            localizationsDelegates: const [AppLocalizationsDelegate()],
            home: HifzPage(
              ayahs: ayahs ?? _ayahs,
              title: 'Al-Fatiha',
              mediaBase: 'surah_1',
              initialIndex: initialIndex,
            ),
          ),
    ),
  );
  await tester.pump();
  return (audio, prefs);
}

final _l10n = AppLocalizations(const Locale('en'));

/// Scrolls [f] into view first: the page is a lazy list.
Future<void> _tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    // Scrolled past it (and the list let it go): scroll back up.
    await tester.scrollUntilVisible(
      f,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
}

void main() {
  group('HifzWords.split', () {
    test('splits on spaces', () {
      expect(HifzWords.split(' مَٰلِكِ  يَوْمِ ٱلدِّينِ '), [
        'مَٰلِكِ',
        'يَوْمِ',
        'ٱلدِّينِ',
      ]);
    });

    test('a stand-alone pause mark stays with the word before it', () {
      expect(HifzWords.split('لَا رَيْبَ ۛ فِيهِ ۛ هُدًى'), [
        'لَا',
        'رَيْبَ ۛ',
        'فِيهِ ۛ',
        'هُدًى',
      ]);
      expect(HifzWords.split(''), isEmpty);
    });

    test('the hizb-quarter sign opening an ayah joins the first word', () {
      // Al-Baqarah 26 starts with ۞: the cue must be a real word.
      expect(HifzWords.split('۞ إِنَّ ٱللَّهَ لَا يَسْتَحْىِۦٓ'), [
        '۞ إِنَّ',
        'ٱللَّهَ',
        'لَا',
        'يَسْتَحْىِۦٓ',
      ]);
      expect(HifzWords.split('۞'), ['۞']);
    });
  });

  group('HifzTest', () {
    test('first word as cue, hints, reveal and grading', () {
      final t = HifzTest([3, 5]);
      expect(t.current, 3);
      expect(t.shown, 1);
      expect(t.revealed, isFalse);
      t.hint(3);
      expect(t.shown, 2);
      t.hint(3);
      expect(t.revealed, isTrue, reason: 'all words shown = revealed');
      t.grade(correct: false);
      expect(t.current, 5);
      expect(t.shown, 1);
      expect(t.revealed, isFalse);
      t.reveal();
      t.grade(correct: true);
      expect(t.isDone, isTrue);
      expect(t.right, [5]);
      expect(t.wrong, [3]);
      t.grade(correct: true); // ignored once done
      expect(t.right, [5]);
    });

    test('a one-word ayah reveals on the first hint', () {
      final t = HifzTest([0]);
      t.hint(1);
      expect(t.revealed, isTrue);
    });
  });

  test('mistakes group by ayah, sorted', () {
    expect(groupMistakes({(4, 2), (1, 3), (4, 0), (1, 1)}), {
      1: [1, 3],
      4: [0, 2],
    });
    expect(groupMistakes({}), isEmpty);
  });

  group('HifzStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('counts mistakes; a correct recitation clears the ayah', () async {
      final store = HifzStore(await SharedPreferences.getInstance());
      await store.addMistakes([262, 7]);
      await store.addMistakes([262]);
      expect(store.weak, {262: 2, 7: 1});
      await store.markLearned([262]);
      expect(store.weak, {7: 1});
    });

    test('ignores corrupted or out-of-range data', () async {
      SharedPreferences.setMockInitialValues({
        HifzStore.key: '{"7":1,"0":2,"9999":1,"x":1,"8":"y"}',
      });
      final store = HifzStore(await SharedPreferences.getInstance());
      expect(store.weak, {7: 1});
      SharedPreferences.setMockInitialValues({HifzStore.key: 'oops'});
      final broken = HifzStore(await SharedPreferences.getInstance());
      expect(broken.weak, isEmpty);
    });
  });

  group('HifzPage', () {
    testWidgets('memorize repeats the chosen range', (tester) async {
      final (audio, _) = await _pump(tester);
      // Default range: first five ayahs.
      await _tap(tester, find.text('5×'));
      await tester.pump();
      await _tap(tester, find.text(_l10n.hifz_start));
      await tester.pump();
      final call = audio.calls.single;
      expect(call.repeat, 5);
      expect(call.urls, [
        for (var n = 1; n <= 5; n++) 'https://cdn.example/$n.mp3',
      ]);
      expect(call.mediaId, 'hifz_surah_1_0_4_5');

      await _tap(tester, find.text('∞'));
      await tester.pump();
      await _tap(tester, find.text(_l10n.hifz_start));
      await tester.pump();
      expect(audio.calls.last.repeat, 0);
    });

    testWidgets('self-test hides the ayah and records the verdict', (
      tester,
    ) async {
      final (audio, prefs) = await _pump(tester);
      await _tap(tester, find.text(_l10n.hifz_test));
      await tester.pump();
      await _tap(tester, find.text(_l10n.hifz_start));
      await tester.pump();

      expect(find.text(_l10n.hifzProgress(1, 5)), findsOneWidget);
      // Only the first word is visible.
      expect(find.textContaining('ٱلْحَمْدُ'), findsOneWidget);
      expect(find.textContaining('ٱلْعَٰلَمِينَ'), findsNothing);

      await _tap(tester, find.text(_l10n.hifz_next_word));
      await tester.pump();
      expect(find.textContaining('لِلَّهِ'), findsOneWidget);
      expect(find.textContaining('ٱلْعَٰلَمِينَ'), findsNothing);

      await _tap(tester, find.text(_l10n.hifz_reveal));
      await tester.pump();
      expect(find.textContaining('ٱلْعَٰلَمِينَ'), findsOneWidget);
      await _tap(tester, find.text(_l10n.play));
      expect(audio.played, ['https://cdn.example/1.mp3']);

      await _tap(tester, find.text(_l10n.hifz_mistake));
      await tester.pumpAndSettle();
      expect(HifzStore(prefs).weak, {1: 1});
      expect(find.text(_l10n.hifzProgress(2, 5)), findsOneWidget);
      // The weak-ayahs card now lists it.
      expect(find.text(_l10n.hifz_weak), findsOneWidget);

      for (var i = 0; i < 4; i++) {
        await _tap(tester, find.text(_l10n.hifz_reveal));
        await tester.pump();
        await _tap(tester, find.text(_l10n.hifz_correct));
        await tester.pumpAndSettle();
      }
      expect(find.text(_l10n.hifzResult(4, 1)), findsOneWidget);

      // Re-test the mistake and get it right: it leaves the weak list.
      await _tap(tester, find.text(_l10n.hifz_retry_mistakes));
      await tester.pump();
      expect(find.text(_l10n.hifzProgress(1, 1)), findsOneWidget);
      await _tap(tester, find.text(_l10n.hifz_reveal));
      await tester.pump();
      await _tap(tester, find.text(_l10n.hifz_correct));
      await tester.pumpAndSettle();
      expect(HifzStore(prefs).weak, isEmpty);
      expect(find.text(_l10n.hifz_weak), findsNothing);
    });

    testWidgets('listener marks wrong words and reports them', (tester) async {
      final (_, prefs) = await _pump(tester);
      await _tap(tester, find.text(_l10n.hifz_listen));
      await tester.pump();
      expect(find.text(_l10n.hifzMistakes(0)), findsOneWidget);

      // Ayah 4, word 3 (وَإِيَّاكَ) and ayah 1, word 2.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('hifz_word_3_2')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('hifz_word_3_2')));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('hifz_word_3_2')));
      await tester.pump();
      expect(find.text(_l10n.hifzMistakes(1)), findsOneWidget);
      // The correct word is shown large.
      expect(
        find.textContaining('${_l10n.hifz_correct_word} · ${_l10n.ayah} 4'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('hifz_word_0_1')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('hifz_word_0_1')));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('hifz_word_0_1')));
      await tester.pump();
      // Tapping again unmarks.
      await _tap(tester, find.byKey(const ValueKey('hifz_word_0_1')));
      await tester.pump();
      await _tap(tester, find.byKey(const ValueKey('hifz_word_0_1')));
      await tester.pump();
      expect(find.text(_l10n.hifzMistakes(2)), findsOneWidget);

      await _tap(tester, find.text(_l10n.hifz_finish));
      await tester.pumpAndSettle();
      expect(find.text(_l10n.hifz_report), findsOneWidget);
      expect(find.text('${_l10n.ayah} 1'), findsOneWidget);
      expect(find.text('${_l10n.ayah} 4'), findsOneWidget);
      expect(find.text(_l10n.hifz_report_saved), findsOneWidget);
      expect(HifzStore(prefs).weak, {1: 1, 4: 1});

      // Finishing again without changes doesn't count the mistakes twice.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await _tap(tester, find.text(_l10n.hifz_finish));
      await tester.pumpAndSettle();
      expect(HifzStore(prefs).weak, {1: 1, 4: 1});

      // A new mistake in ayah 2: only that one is added on the next Finish.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('hifz_word_1_0')));
      await tester.pump();
      await _tap(tester, find.text(_l10n.hifz_finish));
      await tester.pumpAndSettle();
      expect(HifzStore(prefs).weak, {1: 1, 4: 1, 2: 1});
    });

    testWidgets('a one-word ayah gives no cue away', (tester) async {
      await _pump(tester, ayahs: [_ayah(1, 'طه'), _ayah(2, 'مَآ أَنزَلْنَا')]);
      await _tap(tester, find.text(_l10n.hifz_test));
      await tester.pump();
      await _tap(tester, find.text(_l10n.hifz_start));
      await tester.pump();
      expect(find.text('…'), findsOneWidget);
      expect(find.textContaining('طه'), findsNothing);
      await _tap(tester, find.text(_l10n.hifz_next_word));
      await tester.pump();
      expect(find.textContaining('طه'), findsOneWidget);
    });

    testWidgets('range starts at the chosen ayah and stays in bounds', (
      tester,
    ) async {
      final (audio, _) = await _pump(tester, initialIndex: 4);
      await _tap(tester, find.text(_l10n.hifz_start));
      await tester.pump();
      // From ayah 5: up to 4 more, but the surah ends at ayah 6.
      expect(audio.calls.single.urls, [
        'https://cdn.example/5.mp3',
        'https://cdn.example/6.mp3',
      ]);
      await _tap(tester, find.text(_l10n.hifz_test));
      await tester.pump();
      await _tap(tester, find.text(_l10n.hifz_start));
      await tester.pump();
      expect(find.text(_l10n.hifzProgress(1, 2)), findsOneWidget);
    });

    testWidgets('leaving the page stops a memorize session', (tester) async {
      final (audio, _) = await _pump(tester);
      audio.current = const AudioStatus(
        mediaId: 'hifz_surah_1_0_4_0',
        isPlaying: true,
      );
      await tester.pumpWidget(const SizedBox());
      expect(audio.stopped, isTrue);
    });
  });
}
