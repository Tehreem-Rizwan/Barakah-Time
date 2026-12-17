import 'dart:convert';
// QA sweep: pumps every screen that can be built without Firebase/network in
// all five locales on a small phone (360x640 logical px) at text scale 1.0
// and 1.3, scrolls every scrollable to the end and opens the main sheets,
// collecting every FlutterError (overflows, render exceptions) along the way.
//
// If the macOS "Arial Unicode" system font is available it is loaded as the
// default family so text has realistic widths (the built-in test font draws
// every glyph as a full em-square, which exaggerates overflows).

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:barakah_time/core/localization/app_localizations.dart';
import 'package:barakah_time/data/datasources/remote/adhan_service.dart';
import 'package:barakah_time/core/services/app_init_status.dart';
import 'package:barakah_time/core/services/audio_service.dart';
import 'package:barakah_time/core/services/firebase_service.dart';
import 'package:barakah_time/core/services/location_service.dart';
import 'package:barakah_time/core/services/ramadan_service.dart';
import 'package:barakah_time/core/services/supabase_service.dart';
import 'package:barakah_time/data/repositories/qaza_repository.dart';
import 'package:barakah_time/data/repositories/quran_repository.dart';
import 'package:barakah_time/data/repositories/tasbeeh_repository.dart';
import 'package:barakah_time/core/constants/hadith_books.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:barakah_time/data/repositories/hadith_repository.dart';
import 'package:barakah_time/data/repositories/quran_search.dart';
import 'package:barakah_time/data/repositories/tafsir_repository.dart';
import 'package:barakah_time/data/repositories/word_by_word_repository.dart';
import 'package:barakah_time/presentation/pages/hadith_pages.dart';
import 'package:barakah_time/presentation/pages/quran_search_page.dart';
import 'package:barakah_time/presentation/pages/quran_goal_page.dart';
import 'package:barakah_time/presentation/pages/leaderboard_section.dart';
import 'package:barakah_time/core/services/leaderboard_service.dart';
import 'package:barakah_time/data/repositories/quran_reading_repository.dart';
import 'package:barakah_time/data/repositories/khatam_repository.dart';
import 'package:barakah_time/domain/entities/ayah.dart';
import 'package:barakah_time/domain/entities/prayer_times.dart';
import 'package:barakah_time/domain/entities/saved_verse.dart';
import 'package:barakah_time/domain/entities/spiritual_activity.dart';
import 'package:barakah_time/domain/entities/spiritual_pulse.dart';
import 'package:barakah_time/domain/entities/surah.dart';
import 'package:barakah_time/domain/entities/user.dart';
import 'package:barakah_time/domain/repositories/prayer_repository.dart';
import 'package:barakah_time/domain/repositories/saved_verses_repository.dart';
import 'package:barakah_time/domain/repositories/spiritual_pulse_repository.dart';
import 'package:barakah_time/injection_container.dart';
import 'package:barakah_time/presentation/blocs/auth_bloc.dart';
import 'package:barakah_time/presentation/blocs/location_bloc.dart';
import 'package:barakah_time/presentation/blocs/prayer_bloc.dart';
import 'package:barakah_time/presentation/blocs/pulse_bloc.dart';
import 'package:barakah_time/presentation/blocs/quran_bloc.dart';
import 'package:barakah_time/presentation/blocs/settings_bloc.dart';
import 'package:barakah_time/presentation/pages/about_page.dart';
import 'package:barakah_time/presentation/pages/activity_history_page.dart';
import 'package:barakah_time/presentation/pages/auth/sign_in_page.dart';
import 'package:barakah_time/presentation/pages/auth/sign_up_page.dart';
import 'package:barakah_time/presentation/pages/duas_page.dart';
import 'package:barakah_time/presentation/pages/hajj_guide_page.dart';
import 'package:barakah_time/presentation/pages/home_page.dart';
import 'package:barakah_time/presentation/pages/islamic_calendar_page.dart';
import 'package:barakah_time/presentation/pages/memorial_pages.dart';
import 'package:barakah_time/presentation/pages/mosque_finder_page.dart';
import 'package:barakah_time/presentation/pages/names_all_page.dart';
import 'package:barakah_time/presentation/pages/onboarding_page.dart';
import 'package:barakah_time/presentation/pages/prayer_times_page.dart';
import 'package:barakah_time/presentation/pages/profile_page.dart';
import 'package:barakah_time/presentation/pages/pulse_page.dart';
import 'package:barakah_time/presentation/pages/qaza_tracker_page.dart';
import 'package:barakah_time/presentation/pages/qibla_page.dart';
import 'package:barakah_time/presentation/pages/quran_page.dart';
import 'package:barakah_time/presentation/pages/ramadan_page.dart';
import 'package:barakah_time/presentation/pages/saved_verses_page.dart';
import 'package:barakah_time/presentation/pages/settings_page.dart';
import 'package:barakah_time/presentation/pages/surah_detail_page.dart';
import 'package:barakah_time/core/utils/quran_marks.dart';
import 'package:barakah_time/presentation/pages/recitation_card.dart';
import 'package:barakah_time/presentation/pages/challenges_card.dart';
import 'package:barakah_time/presentation/pages/hifz_page.dart';
import 'package:barakah_time/presentation/pages/tasbeeh_page.dart';
import 'package:barakah_time/presentation/pages/tools_grid_page.dart';
import 'package:barakah_time/presentation/pages/zakat_calculator_page.dart';
import 'package:barakah_time/presentation/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _localeCodes = ['en', 'ar', 'fa', 'ur', 'tr'];
const _scales = [1.0, 1.3];

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _FakePrayerRepo implements PrayerRepository {
  @override
  Future<PrayerTimesEntity> getPrayerTimes(
    double latitude,
    double longitude, {
    String method = 'Karachi',
    String? madhab,
    Map<String, int> offsets = const {},
  }) async {
    final now = DateTime.now();
    DailyPrayerTimes day(int offset) {
      final d = DateTime(now.year, now.month, now.day + offset);
      return DailyPrayerTimes(
        date: d,
        fajr: d.add(const Duration(hours: 5, minutes: 10)),
        sunrise: d.add(const Duration(hours: 6, minutes: 30)),
        dhuhr: d.add(const Duration(hours: 12, minutes: 5)),
        asr: d.add(const Duration(hours: 15, minutes: 20)),
        maghrib: d.add(const Duration(hours: 17, minutes: 45)),
        isha: d.add(const Duration(hours: 19, minutes: 10)),
      );
    }

    return PrayerTimesEntity(today: day(0), tomorrow: day(1));
  }
}

class _FakePulseRepo implements SpiritualPulseRepository {
  List<SpiritualActivity> _activities() {
    final now = DateTime.now();
    return [
      for (var i = 0; i < 14; i++)
        SpiritualActivity(
          id: 'a$i',
          type: const ['prayer', 'dhikr', 'quran', 'dua'][i % 4],
          subType: i % 4 == 0 ? 'fajr' : null,
          timestamp: now.subtract(Duration(hours: i * 9)),
          points: 10 + i,
        ),
    ];
  }

  @override
  Future<SpiritualPulseEntity> getPulseData() async => SpiritualPulseEntity(
    dailyPoints: const [0, 20, 55, 100, 40, 75, 15],
    currentStreak: 124,
    longestStreak: 365,
    totalPoints: 123456,
    recentActivities: _activities(),
    badges: const ['first_step', 'streak_7'],
  );

  @override
  Future<bool> logActivity(SpiritualActivity activity) async => true;

  @override
  Future<List<SpiritualActivity>> getActivitiesOn(DateTime day) async =>
      _activities();
}

class _FakeSaved implements SavedVersesRepository {
  @override
  Future<void> deleteVerse(String id) async {}
  @override
  Future<List<SavedVerse>> getSavedVerses() async => [
    for (var i = 1; i <= 4; i++)
      SavedVerse(
        id: '2:$i',
        surahNumber: 2,
        ayahNumber: 255 + i,
        text:
            'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ',
        translation:
            'Allah - there is no deity except Him, the Ever-Living, the '
            'Sustainer of existence. Neither drowsiness overtakes Him nor sleep.',
        surahName: 'Al-Baqara',
        timestamp: DateTime(2026, 11, 10 + i),
      ),
  ];
  @override
  Future<bool> isVerseSaved(String id) async => false;
  @override
  Future<void> saveVerse(SavedVerse verse) async {}
}

class _MemoryCache implements QuranCache {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

Surah _surah(int n, String name, String en, String meaning) => Surah(
  number: n,
  name: name,
  englishName: en,
  englishNameTranslation: meaning,
  numberOfAyahs: 7,
  revelationType: 'Meccan',
);

final _surahs = [
  _surah(1, 'سُورَةُ ٱلْفَاتِحَةِ', 'Al-Faatiha', 'The Opening'),
  _surah(2, 'سُورَةُ البَقَرَةِ', 'Al-Baqara', 'The Cow'),
  _surah(18, 'سُورَةُ الكَهۡفِ', 'Al-Kahf', 'The Cave'),
  _surah(114, 'سُورَةُ النَّاسِ', 'An-Naas', 'Mankind'),
];

class _FakeQuranRepository extends QuranRepository {
  _FakeQuranRepository() : super(cache: _MemoryCache());
  @override
  Future<List<Surah>> getSurahs({bool forceRefresh = false}) async => _surahs;

  @override
  Future<List<Ayah>> getSurahWithTranslation(
    int number, {
    String translationEdition = QuranRepository.defaultTranslationEdition,
    bool forceRefresh = false,
  }) async => [
    for (var i = 1; i <= 7; i++)
      Ayah(
        number: i,
        text:
            'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
        translation:
            'In the name of Allah, the Entirely Merciful, the Especially '
            'Merciful. All praise is due to Allah, Lord of the worlds.',
        numberInSurah: i,
        audio: 'https://example.test/$i.mp3',
        juz: 1,
        manzil: 1,
        // Two mushaf pages, to exercise the page grouping.
        page: i <= 4 ? 2 : 3,
        ruku: 1,
        hizbQuarter: 1,
      ),
  ];

  /// Para 30 sample: two surahs, with a para quarter, a sajda and a ruku end.
  @override
  Future<List<Ayah>> getJuz(
    int juz, {
    String translationEdition = QuranRepository.defaultTranslationEdition,
    bool forceRefresh = false,
  }) async {
    Ayah a(int surah, int inSurah, String name) => Ayah(
      number: QuranMarks.globalAyah(surah, inSurah),
      text:
          'إِذَا ٱلسَّمَآءُ ٱنشَقَّتْ وَأَذِنَتْ لِرَبِّهَا وَحُقَّتْ وَإِذَا ٱلْأَرْضُ مُدَّتْ',
      translation: 'When the sky has split open and has listened to its Lord.',
      numberInSurah: inSurah,
      juz: 30,
      manzil: 7,
      page: surah == 84 && inSurah <= 20 ? 589 : 590,
      ruku: 1,
      hizbQuarter: 236,
      surahNumber: surah,
      surahName: name,
      surahEnglishName: 'Surah $surah',
    );
    return [
      a(84, 1, 'سُورَةُ الانشِقَاقِ'),
      a(84, 20, 'سُورَةُ الانشِقَاقِ'),
      a(84, 21, 'سُورَةُ الانشِقَاقِ'), // sajda
      a(84, 25, 'سُورَةُ الانشِقَاقِ'), // ruku end (end of surah)
      a(85, 1, 'سُورَةُ البُرُوجِ'),
      a(85, 2, 'سُورَةُ البُرُوجِ'),
    ];
  }
}

class _FakeAudio implements AudioService {
  /// Playback requests, and controllable state for tests that act as if
  /// something is playing.
  final lists = <({List<String> urls, String? mediaId})>[];
  final urls = <String>[];
  AudioStatus current = AudioStatus.idle;
  int? index;
  final _status = StreamController<AudioStatus>.broadcast();
  final _index = StreamController<int?>.broadcast();

  void emit(AudioStatus status, int? i) {
    current = status;
    index = i;
    _status.add(status);
    _index.add(i);
  }

  @override
  Future<void> playList(
    List<String> urls, {
    String? title,
    String? artist,
    String? mediaId,
    int repeat = 1,
  }) async => lists.add((urls: urls, mediaId: mediaId));
  @override
  Future<void> playUrl(
    String url, {
    String? title,
    String? artist,
    String? mediaId,
  }) async => urls.add(url);
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  AudioStatus get status => current;
  @override
  Stream<AudioStatus> get statusStream => _status.stream;
  @override
  Stream<String> get errorStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<int?> get currentIndexStream => _index.stream;
  @override
  int? get currentIndex => index;
  @override
  Stream<int> get repeatPassStream => const Stream.empty();
  @override
  int get repeatPass => 1;
  @override
  int get repeatTotal => 1;
  @override
  String? get currentMediaId => current.mediaId;
  @override
  Future<void> stop() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

class _Ctx {
  _Ctx(this.screen, this.locale, this.scale);
  final String screen;
  final String locale;
  final double scale;
  final List<String> errors = [];
  final Set<String> _seen = {};
  String step = 'initial';

  static final _loc = RegExp(
    r'(?:package:barakah_time|file://[^\s]*?/lib)/'
    r'([^\s:]+\.dart):(\d+)(?::\d+)?',
  );

  void record(FlutterErrorDetails d) {
    final text = d.toString();
    final first = d.exceptionAsString().split('\n').first.trim();
    // Prefer the "relevant error-causing widget" location in lib/.
    String where = '?';
    final creatorIdx = text.indexOf('relevant error-causing widget');
    final m =
        creatorIdx >= 0
            ? _loc.firstMatch(text.substring(creatorIdx))
            : _loc.firstMatch(text);
    if (m != null) where = 'lib/${m.group(1)}:${m.group(2)}';
    final key = '$first@$where';
    if (!_seen.add(key)) return;
    final line =
        'QAERR|$screen|$locale|${scale.toStringAsFixed(1)}|$step|$first|$where';
    errors.add(line);
    // ignore: avoid_print
    print(line);
  }
}

enum _Auth { initial, guest, signedIn }

class _SignedInAuthBloc extends AuthBloc {
  _SignedInAuthBloc(SharedPreferences prefs)
    : super(
        prefs,
        SupabaseService(idTokenProvider: () async => null),
        FirebaseService(),
      ) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(
      Authenticated(
        UserEntity(
          id: 'u1',
          name: 'Muhammad Abdullah Al-Rahman Siddiqui',
          email: 'muhammad.abdullah.siddiqui@example.com',
          memberSince: DateTime(2024, 3, 1),
          totalQuranPoints: 98765,
          signInProvider: 'password',
        ),
      ),
    );
  }
}

/// Word-by-word meanings for every ayah (long Urdu meanings on purpose).
class _FakeWordByWord extends WordByWordRepository {
  static final Map<int, List<QuranWord>> _all = {
    for (var n = 1; n <= 6236; n++)
      n: const [
        QuranWord('بِسْمِ', 'ساتھ نام'),
        QuranWord('ٱللَّهِ', 'اللہ کے'),
        QuranWord('ٱلرَّحْمَٰنِ', 'جو بے حد مہربان ہے'),
        QuranWord('ٱلرَّحِيمِ', 'بار بار رحم فرمانے والا ہے'),
      ],
  };
  @override
  Future<Map<int, List<QuranWord>>> surah(int number, String language) async =>
      _all;
  @override
  Future<Map<int, List<QuranWord>>> juz(int number, String language) async =>
      _all;
}

class _FakeTafsir extends TafsirRepository {
  @override
  Future<String> tafsir(int tafsirId, int surah, int ayah) async => List.filled(
    12,
    'اس سورت کا نام سورۂ فاتحہ ہے۔ فاتحہ کہتے ہیں شروع کرنے والی کو، '
    'چونکہ قرآن کریم میں سب سے پہلے یہی سورت لکھی گئی ہے۔',
  ).join('\n\n');
}

class _FakeHadith extends HadithRepository {
  @override
  Future<List<Hadith>> section(
    HadithBook book,
    int section,
    String preferred,
  ) async => [
    for (var i = 1; i <= 3; i++)
      Hadith(
        number: i,
        arabic:
            'حَدَّثَنَا الْحُمَيْدِيُّ عَبْدُ اللَّهِ بْنُ الزُّبَيْرِ قَالَ '
            'حَدَّثَنَا سُفْيَانُ قَالَ حَدَّثَنَا يَحْيَى بْنُ سَعِيدٍ الْأَنْصَارِيُّ',
        translation:
            'ہم کو حمیدی نے یہ حدیث بیان کی، انہوں نے کہا کہ ہم کو سفیان نے یہ '
            'حدیث بیان کی، وہ کہتے ہیں ہم کو یحییٰ بن سعید انصاری نے یہ حدیث '
            'بیان کی۔',
        grades: const [
          'Ahmad Muhammad Shakir: Sahih',
          'Al-Albani: Sahih',
          'Zubair Ali Zai: Sahih - Bukhari And Muslim',
        ],
      ),
  ];
}

/// Fixed hits (the real search is covered in islamic_library_test.dart).
class _FakeSearch extends QuranSearch {
  _FakeSearch() : super(QuranBundle());
  @override
  Future<List<QuranSearchHit>> search(
    String query,
    List<String> editions,
  ) async => const [
    QuranSearchHit(
      1,
      QuranBundle.arabicEdition,
      'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
    ),
    QuranSearchHit(
      2,
      'ur.jalandhry',
      'سب طرح کی تعریف خدا ہی کو (سزاوار) ہے جو تمام مخلوقات کا پروردگار ہے',
    ),
    QuranSearchHit(
      262,
      'en.sahih',
      'Allah - there is no deity except Him, the Ever-Living, the Sustainer '
          'of [all] existence. Neither drowsiness overtakes Him nor sleep.',
    ),
  ];
}

class _FakeLeaderboard implements Leaderboard {
  final friends = <LeaderboardEntry>[
    const LeaderboardEntry(
      uid: 'f1',
      name: 'Fatima Zahra Abdul-Rahman Al-Hashimi',
      seconds: 5400,
      ayahs: 120,
      hasanat: 98000,
    ),
    const LeaderboardEntry(uid: 'f2', name: 'Ali', seconds: 300, hasanat: 900),
  ];
  final added = <String>[];
  LeaderboardEntry? me;

  @override
  Future<String?> myCode(String uid) async => 'AB3XYZ';

  @override
  Future<void> publish(
    String uid, {
    required String name,
    required DateTime now,
    required int seconds,
    required int ayahs,
    required int hasanat,
  }) async {
    me = LeaderboardEntry(
      uid: uid,
      name: name,
      seconds: seconds,
      ayahs: ayahs,
      hasanat: hasanat,
      isMe: true,
    );
  }

  @override
  Future<AddFriendResult> addFriend(String uid, String code) async {
    if (code == 'AB3XYZ') return AddFriendResult.yourOwnCode;
    if (code != 'FRND22') return AddFriendResult.notFound;
    added.add(code);
    friends.add(const LeaderboardEntry(uid: 'f3', name: 'Ammi', seconds: 60));
    return AddFriendResult.added;
  }

  @override
  Future<void> removeFriend(String uid, String friendUid) async =>
      friends.removeWhere((e) => e.uid == friendUid);

  @override
  Future<List<LeaderboardEntry>?> entries(
    String uid, {
    required DateTime now,
  }) async => [if (me != null) me!, ...friends];
}

class _Screen {
  const _Screen(
    this.name,
    this.build, {
    this.interact,
    this.settle,
    this.auth = _Auth.guest,
  });
  final String name;
  final _Auth auth;
  final Widget Function() build;
  final Future<void> Function(WidgetTester, _Ctx, AppLocalizations)? interact;

  /// Extra wait after the first frame (e.g. compass timeout).
  final Duration? settle;
}

late SharedPreferences _prefs;

Future<void> _registerServices() async {
  SharedPreferences.setMockInitialValues({});
  _prefs = await SharedPreferences.getInstance();
  await sl.reset();
  sl.registerSingleton<SharedPreferences>(_prefs);
  sl.registerSingleton<TasbeehRepository>(TasbeehRepository(_prefs));
  sl.registerSingleton<RamadanService>(RamadanService(_prefs));
  sl.registerSingleton<QazaRepository>(QazaRepository(_prefs));
  sl.registerSingleton<QuranRepository>(_FakeQuranRepository());
  sl.registerSingleton<WordByWordRepository>(_FakeWordByWord());
  sl.registerSingleton<TafsirRepository>(_FakeTafsir());
  sl.registerSingleton<HadithRepository>(_FakeHadith());
  sl.registerSingleton<QuranSearch>(_FakeSearch());
  // Some reading this week, so the goal card, week dots and streak show.
  final now = DateTime.now();
  String day(int ago) => QuranReadingRepository.dayKey(
    DateTime(now.year, now.month, now.day - ago),
  );
  await _prefs.setString(
    QuranReadingRepository.logKey,
    jsonEncode({
      day(0): {
        's': 190,
        'a': [1, 2, 3],
        'h': 1230,
      },
      day(1): {
        's': 400,
        'a': [4, 5],
        'h': 800,
      },
      day(2): {
        's': 360,
        'a': [6],
        'h': 420,
      },
    }),
  );
  sl.registerSingleton<QuranReadingRepository>(QuranReadingRepository(_prefs));
  sl.registerSingleton<Leaderboard>(_FakeLeaderboard());
  await _prefs.setString(
    KhatamRepository.key,
    jsonEncode([
      {'id': 'k1', 'n': 'Ramadan khatam 1447', 's': 2, 'a': 3, 'c': 1, 'u': 1},
      {'id': 'k2', 'n': 'Regular', 's': 18, 'a': 5, 'u': 2},
    ]),
  );
  sl.registerSingleton<KhatamRepository>(KhatamRepository(_prefs));
  sl.registerSingleton<AudioService>(_FakeAudio());
  sl.registerSingleton<LocationService>(LocationService());
  sl.registerSingleton<AdhanService>(AdhanService());
}

Widget _app(Widget home, Locale locale, double scale, _Auth auth) {
  return MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => SettingsBloc(_prefs, countryCode: 'PK')),
      BlocProvider(
        create:
            (_) => PrayerBloc(_FakePrayerRepo(), LocationService())..add(
              LoadPrayerTimes(
                const PrayerConfig(
                  method: 'Karachi',
                  madhab: 'hanafi',
                  useAutoLocation: false,
                  manualLatitude: 21.42,
                  manualLongitude: 39.82,
                ),
              ),
            ),
      ),
      BlocProvider(
        create:
            (_) => LocationBloc(LocationService())..add(
              UpdateLocationManually(
                latitude: 21.42,
                longitude: 39.82,
                city: 'Makkah al-Mukarramah',
              ),
            ),
      ),
      BlocProvider(
        create:
            (_) => PulseBloc(
              repository: _FakePulseRepo(),
              savedVersesRepository: _FakeSaved(),
            )..add(LoadPulseData()),
      ),
      BlocProvider(
        create: (_) => QuranBloc(_FakeQuranRepository())..add(LoadSurahs()),
      ),
      BlocProvider(
        create: (_) {
          if (auth == _Auth.signedIn) return _SignedInAuthBloc(_prefs);
          final bloc = AuthBloc(
            _prefs,
            SupabaseService(idTokenProvider: () async => null),
            FirebaseService(),
          );
          if (auth == _Auth.guest) bloc.add(ContinueAsGuest());
          return bloc;
        },
      ),
    ],
    child: ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      builder:
          (_, _) => MaterialApp(
            theme: AppTheme.dark(locale, useGoogleFonts: false),
            locale: locale,
            supportedLocales: [for (final c in _localeCodes) Locale(c)],
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
            home: home,
          ),
    ),
  );
}

Future<void> _frames(WidgetTester tester, _Ctx ctx, {int n = 3}) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  expect(tester.takeException(), isNull); // errors are routed to ctx
}

/// Scrolls every visible scrollable to its end in viewport-sized steps.
Future<void> _scrollAll(WidgetTester tester, _Ctx ctx, String label) async {
  for (var i = 0; i < 16; i++) {
    final finder = find.byType(Scrollable);
    final elements = finder.evaluate().toList();
    if (i >= elements.length) break;
    final element = elements[i] as StatefulElement;
    final state = element.state as ScrollableState;
    var guard = 0;
    while (guard++ < 60) {
      if (!state.mounted) break;
      final pos = state.position;
      if (!pos.hasContentDimensions || !pos.hasPixels) break;
      if (pos.pixels >= pos.maxScrollExtent - 0.5) break;
      final step = math.max(pos.viewportDimension * 0.7, 40.0);
      ctx.step = '$label scroll#$i ${pos.axis.name}';
      pos.jumpTo(math.min(pos.pixels + step, pos.maxScrollExtent));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.takeException(), isNull);
    }
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f, warnIfMissed: false);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _screens = <_Screen>[
  _Screen('Home', () => const HomePage()),
  _Screen('PrayerTimes', () => const PrayerTimesPage()),
  _Screen('ToolsGrid', () => const ToolsGridPage()),
  _Screen(
    'QazaTracker',
    () => QazaTrackerPage(repository: sl<QazaRepository>()),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'open estimate sheet';
      await _tap(tester, find.text(l10n.translate('qaza_calculate')).first);
      await _scrollAll(tester, ctx, 'estimate sheet');
      final fields = find.byType(TextField);
      if (fields.evaluate().isNotEmpty) {
        ctx.step = 'estimate sheet: enter 12 years';
        await tester.enterText(fields.first, '12');
        await tester.pump(const Duration(milliseconds: 200));
        ctx.step = 'estimate sheet: add';
        await _tap(tester, find.text(l10n.translate('qaza_add')).last);
        await tester.pump(const Duration(seconds: 1));
        ctx.step = 'populated list';
        await _scrollAll(tester, ctx, 'populated');
        // Edit-count dialog.
        final edit = find.byIcon(Icons.edit_outlined);
        if (edit.evaluate().isNotEmpty) {
          ctx.step = 'edit count dialog';
          await _tap(tester, edit.first);
        }
      }
    },
  ),
  _Screen(
    'Ramadan',
    () => const RamadanPage(),
    interact: (tester, ctx, l10n) async {
      await tester.scrollUntilVisible(
        find.byType(GridView),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final cells = find.descendant(
        of: find.byType(GridView),
        matching: find.byType(InkWell),
      );
      if (cells.evaluate().isEmpty) {
        throw StateError('no day cells');
      }
      ctx.step = 'open day sheet';
      await _tap(tester, cells.first);
      await _scrollAll(tester, ctx, 'day sheet');
    },
  ),
  _Screen('EsaalESawab(guest)', () => const MemorialsPage()),
  _Screen(
    'Tasbeeh',
    () => const TasbeehPage(),
    interact: (tester, ctx, l10n) async {
      final ring = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter.runtimeType.toString() == '_BeadRingPainter',
      );
      expect(ring, findsOneWidget);
      ctx.step = 'tap the circle';
      for (var i = 0; i < 3; i++) {
        await _tap(tester, find.text('$i').first);
      }
      expect(find.text('3'), findsOneWidget);
      ctx.step = 'swipe down pulls a bead';
      await tester.fling(find.text('3'), const Offset(0, 120), 800);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('4'), findsOneWidget);
      ctx.step = 'tap anywhere off: blank space does not count';
      final arabic = find.text(kDhikrs.first.arabic).first;
      await _tap(tester, arabic);
      expect(find.text('4'), findsOneWidget);
      ctx.step = 'turn tap anywhere on';
      final toggle = find.byType(SwitchListTile);
      await tester.scrollUntilVisible(
        toggle,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, toggle);
      await tester.scrollUntilVisible(
        arabic,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, arabic);
      expect(find.text('5'), findsOneWidget);
    },
  ),
  _Screen('Duas', () => const DuasPage()),
  _Screen(
    'QuranGoal(leaderboard guest)',
    () => const QuranGoalPage(leaderboard: LeaderboardSection()),
    interact: (tester, ctx, l10n) async {
      await _scrollAll(tester, ctx, 'leaderboard sign in');
      expect(
        find.text(l10n.translate('leaderboard_sign_in')),
        findsOneWidget,
      );
    },
  ),
  _Screen(
    'QuranGoal(leaderboard)',
    () => const QuranGoalPage(leaderboard: LeaderboardSection()),
    auth: _Auth.signedIn,
    interact: (tester, ctx, l10n) async {
      ctx.step = 'leaderboard list';
      final board = sl<Leaderboard>() as _FakeLeaderboard;
      await tester.pump(const Duration(milliseconds: 100));
      expect(board.me?.name, 'Muhammad');
      expect(board.me?.seconds, 190 + 400 + 360);
      await _scrollAll(tester, ctx, 'leaderboard');
      ctx.step = 'add friend';
      final add = find.text(l10n.translate('leaderboard_add'));
      await tester.ensureVisible(add.first);
      await _tap(tester, add.first);
      await tester.enterText(find.byType(TextField).last, 'frnd22');
      await _tap(tester, find.text(l10n.translate('leaderboard_add')).last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(board.added, ['FRND22']);
      expect(find.text('Ammi'), findsOneWidget);
      ctx.step = 'remove friend';
      await tester.longPress(find.text('Ali'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text(l10n.translate('leaderboard_remove')).last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Ali'), findsNothing);
      board.friends
        ..removeWhere((e) => e.uid == 'f3')
        ..add(const LeaderboardEntry(uid: 'f2', name: 'Ali', seconds: 300));
      board.added.clear();
    },
  ),
  _Screen(
    'QuranGoal',
    () => const QuranGoalPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'change the goal';
      final repo = sl<QuranReadingRepository>();
      expect(repo.streak(DateTime.now()), 2);
      await _tap(
        tester,
        find.text(l10n.translate('quran_goal_minutes').replaceAll('{n}', '2')),
      );
      expect(repo.goalMinutes, 2);
      expect(repo.streak(DateTime.now()), 3);
      await _scrollAll(tester, ctx, 'goal page');
    },
  ),
  _Screen(
    '99Names',
    () => const NamesOfAllahPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'name details sheet';
      await tester.enterText(find.byType(TextField).first, '99');
      await tester.pump(const Duration(milliseconds: 200));
      await _tap(tester, find.text('As-Sabur').first);
      await _scrollAll(tester, ctx, 'name sheet');
    },
  ),
  _Screen('IslamicCalendar', () => const IslamicCalendarPage()),
  _Screen(
    'Zakat',
    () => const ZakatCalculatorPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'zakat result';
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '123456789');
      await tester.enterText(fields.at(5), '1');
      await tester.pump();
      final button = find.byType(PrimaryButton);
      if (button.evaluate().isNotEmpty) await _tap(tester, button.first);
      await _scrollAll(tester, ctx, 'zakat result');
    },
  ),
  _Screen('HajjGuide', () => const HajjGuidePage()),
  _Screen(
    'Settings',
    () => const SettingsPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'open adjust-times sheet';
      await _tap(tester, find.text(l10n.adjust_times).first);
      final plus = find.byIcon(Icons.add_rounded);
      for (var i = 0; i < 3; i++) {
        await _tap(tester, plus.first);
      }
      await _tap(tester, find.byIcon(Icons.remove_rounded).last);
      await _scrollAll(tester, ctx, 'adjust-times sheet');
      expect(find.text(l10n.minutesShort(3)), findsOneWidget);
      await _tap(tester, find.text(l10n.reset).last);
      await _tap(tester, find.text(l10n.close).last);
    },
  ),
  _Screen(
    'Settings(Quran font)',
    () => const SettingsPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'open font sheet';
      await tester.scrollUntilVisible(
        find.text(l10n.quran_font),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, find.text(l10n.quran_font));
      expect(find.text('Scheherazade'), findsOneWidget);
      await _scrollAll(tester, ctx, 'font sheet');
      ctx.step = 'pick Scheherazade';
      await tester.ensureVisible(find.text('Scheherazade'));
      await tester.tap(find.text('Scheherazade'));
      await tester.pumpAndSettle();
      expect(find.text('Scheherazade'), findsOneWidget); // tile subtitle
    },
  ),
  _Screen(
    'About',
    () => const AboutPage(),
    interact: (tester, ctx, l10n) async {
      await _scrollAll(tester, ctx, 'about');
      expect(find.text('Quran.com'), findsOneWidget);
      expect(
        find.text(l10n.translate('about_licenses'), skipOffstage: false),
        findsOneWidget,
      );
    },
  ),
  _Screen(
    'Onboarding',
    () => const OnboardingPage(),
    interact: (tester, ctx, l10n) async {
      for (var i = 0; i < 3; i++) {
        final next = find.text(l10n.onboarding_next);
        if (next.evaluate().isEmpty) break;
        ctx.step = 'onboarding page ${i + 2}';
        await _tap(tester, next.first);
        await tester.pump(const Duration(seconds: 1));
      }
    },
  ),
  _Screen(
    'SignIn',
    () => const SignInPage(),
    auth: _Auth.initial,
    interact: (tester, ctx, l10n) async {
      ctx.step = 'sign-in validation errors';
      await _tap(tester, find.byType(PrimaryButton).first);
      await _scrollAll(tester, ctx, 'errors');
    },
  ),
  _Screen(
    'SignUp',
    () => const SignUpPage(),
    auth: _Auth.initial,
    interact: (tester, ctx, l10n) async {
      ctx.step = 'sign-up validation errors';
      await _tap(tester, find.byType(PrimaryButton).first);
      await _scrollAll(tester, ctx, 'errors');
    },
  ),
  _Screen('Pulse', () => const PulsePage()),
  _Screen(
    'Qibla(compass)',
    () => const QiblaPage(),
    settle: const Duration(milliseconds: 500),
  ),
  _Screen(
    'Qibla(no sensor)',
    () => const QiblaPage(),
    settle: const Duration(seconds: 4),
  ),
  _Screen(
    'RecitationCard(Thu night)',
    () => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        // Thursday 22:00: both the night and the Friday (Al-Kahf) cards.
        child: RecitationCard(clock: () => DateTime(2026, 11, 26, 22)),
      ),
    ),
    interact: (tester, ctx, l10n) async {
      expect(find.text(l10n.night_rec_title), findsOneWidget);
      expect(find.text(l10n.friday_rec_title), findsOneWidget);
      // The Friday card comes first: tick Al-Kahf, then Ayat al-Kursi.
      ctx.step = 'tick al-kahf';
      await _tap(tester, find.byTooltip(l10n.mark_done).first);
      expect(find.text('1/1'), findsOneWidget);
      ctx.step = 'tick ayat al-kursi';
      await _tap(tester, find.byTooltip(l10n.mark_done).first);
      expect(find.text('1/7'), findsOneWidget);
    },
  ),
  _Screen(
    'ChallengesCard(all done)',
    () => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ChallengesCard(
          today: [
            for (final p in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'])
              SpiritualActivity(
                id: p,
                type: 'prayer',
                subType: p,
                timestamp: DateTime(2026, 11, 24),
                points: 15,
              ),
            SpiritualActivity(
              id: 'q',
              type: 'quran',
              timestamp: DateTime(2026, 11, 24),
              points: 20,
            ),
            SpiritualActivity(
              id: 'd',
              type: 'dhikr',
              timestamp: DateTime(2026, 11, 24),
              points: 5,
            ),
          ],
        ),
      ),
    ),
    interact: (tester, ctx, l10n) async {
      await tester.pumpAndSettle();
      expect(find.text('3/3'), findsOneWidget);
      expect(find.text(l10n.perfectDaysWeek(1)), findsOneWidget);
    },
  ),
  _Screen(
    'Quran(paras)',
    () => const QuranPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'paras tab';
      await _tap(tester, find.text(l10n.quran_paras));
      expect(find.text(l10n.juzN(1)), findsOneWidget);
      await _scrollAll(tester, ctx, 'paras list');
    },
  ),
  _Screen(
    'Para reader(mushaf)',
    () => const SurahDetailPage.juz(juz: 30),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'mushaf';
      await _tap(tester, find.text(l10n.mushaf));
      await _scrollAll(tester, ctx, 'para mushaf');
    },
  ),
  _Screen(
    'Para reader(translation)',
    () => const SurahDetailPage.juz(juz: 30),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'translation';
      await _tap(tester, find.text(l10n.translation).first);
      await tester.scrollUntilVisible(
        find.textContaining(l10n.mark_sajda),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining(l10n.mark_sajda), findsWidgets);
      await _scrollAll(tester, ctx, 'para translation');
    },
  ),
  _Screen(
    'Hifz(memorize)',
    () => const SurahDetailPage.juz(juz: 30),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'open hifz';
      await _tap(tester, find.byTooltip(l10n.hifz_mode));
      await tester.pumpAndSettle();
      expect(find.text(l10n.hifz_memorize_hint), findsOneWidget);
      ctx.step = 'mode names not cut off';
      for (final name in [
        l10n.hifz_memorize,
        l10n.hifz_test,
        l10n.hifz_listen,
      ]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.descendant(
              of: find.byType(SegmentedButton<HifzMode>),
              matching: find.text(name),
            ),
            matching: find.byType(RichText),
          ),
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: name);
      }
      await _tap(tester, find.text('∞'));
      await _scrollAll(tester, ctx, 'memorize');
    },
  ),
  _Screen(
    'Hifz(self-test)',
    () => const SurahDetailPage.juz(juz: 30),
    interact: (tester, ctx, l10n) async {
      await _tap(tester, find.byTooltip(l10n.hifz_mode));
      await tester.pumpAndSettle();
      ctx.step = 'self-test';
      await _tap(tester, find.text(l10n.hifz_test));
      await _tap(tester, find.text(l10n.hifz_start));
      await _tap(tester, find.text(l10n.hifz_next_word));
      await _scrollAll(tester, ctx, 'cue');
      await _tap(tester, find.text(l10n.hifz_reveal));
      await _scrollAll(tester, ctx, 'revealed');
      ctx.step = 'grade';
      await _tap(tester, find.text(l10n.hifz_mistake));
      for (var i = 0; i < 4; i++) {
        await _tap(tester, find.text(l10n.hifz_reveal));
        await _tap(tester, find.text(l10n.hifz_correct));
      }
      expect(find.text(l10n.hifzResult(4, 1)), findsOneWidget);
      expect(find.text(l10n.hifz_weak), findsOneWidget);
      await _scrollAll(tester, ctx, 'result');
    },
  ),
  _Screen(
    'Hifz(listener)',
    () => const SurahDetailPage.juz(juz: 30),
    interact: (tester, ctx, l10n) async {
      await _tap(tester, find.byTooltip(l10n.hifz_mode));
      await tester.pumpAndSettle();
      ctx.step = 'listener';
      await _tap(tester, find.text(l10n.hifz_listen));
      final list =
          find
              .descendant(
                of: find.byType(HifzPage),
                matching: find.byType(Scrollable),
              )
              .first;
      for (final key in ['hifz_word_1_2', 'hifz_word_0_0']) {
        final word = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          word,
          key.endsWith('0_0') ? -150 : 150,
          scrollable: list,
        );
        await _tap(tester, word);
      }
      expect(find.text(l10n.hifzMistakes(2)), findsOneWidget);
      await _scrollAll(tester, ctx, 'marked');
      ctx.step = 'report';
      await _tap(tester, find.text(l10n.hifz_finish));
      await tester.pumpAndSettle();
      expect(find.text(l10n.hifz_report), findsOneWidget);
      await _scrollAll(tester, ctx, 'report');
    },
  ),
  _Screen('SavedVerses', () => const SavedVersesPage()),
  _Screen('ActivityHistory', () => const ActivityHistoryPage()),
  _Screen('Quran', () => const QuranPage()),
  _Screen(
    'Quran(khatams)',
    () => const QuranPage(),
    interact: (tester, ctx, l10n) async {
      final repo = sl<KhatamRepository>();
      expect(find.text('Regular'), findsOneWidget);
      ctx.step = 'new khatam';
      final add = find.text(l10n.translate('khatam_new'));
      await tester.ensureVisible(add);
      await _tap(tester, add);
      await tester.enterText(find.byType(TextField).last, 'Family khatam');
      await _scrollAll(tester, ctx, 'new khatam dialog');
      await _tap(tester, find.text(l10n.save).last);
      expect(repo.all.map((k) => k.name), contains('Family khatam'));
      final added = repo.all.firstWhere((k) => k.name == 'Family khatam');
      expect((added.surah, added.ayah), (1, 1));
      await _scrollAll(tester, ctx, 'khatams');
      ctx.step = 'delete khatam';
      await repo.remove(added.id);
      await tester.pump();
      expect(find.text('Family khatam'), findsNothing);
    },
  ),
  _Screen(
    'SurahDetail(khatam place)',
    () => SurahDetailPage(surah: _surahs[1], initialAyah: 3, khatamId: 'k1'),
    interact: (tester, ctx, l10n) async {
      final repo = sl<KhatamRepository>();
      expect(find.textContaining('Ramadan khatam 1447'), findsOneWidget);
      ctx.step = 'place follows reading';
      // Opening at ayah 3 isn't reading yet: nothing moves.
      await tester.pump(const Duration(seconds: 3));
      expect(repo.byId('k1')!.ayah, 3);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -6000));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(repo.byId('k1')!.surah, 2);
      expect(repo.byId('k1')!.ayah, 7);
      expect(QuranLastRead.load()?.ayah, 7);
      expect(sl<KhatamRepository>().byId('k2')!.surah, 18);
      await repo.moveTo('k1', 2, 3);
    },
  ),
  _Screen('SurahDetail', () => SurahDetailPage(surah: _surahs[1])),
  _Screen(
    'SurahDetail(word by word + tafsir)',
    () => SurahDetailPage(surah: _surahs[1]),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'word by word on';
      await _tap(tester, find.text(l10n.translate('quran_word_by_word')));
      expect(find.text('جو بے حد مہربان ہے'), findsWidgets);
      await _scrollAll(tester, ctx, 'word by word');
      ctx.step = 'tafsir sheet';
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await tester.pump(const Duration(milliseconds: 200));
      await _tap(tester, find.byTooltip(l10n.translate('quran_tafsir')).first);
      expect(find.textContaining('سورۂ فاتحہ'), findsOneWidget);
      await _scrollAll(tester, ctx, 'tafsir');
    },
  ),
  _Screen(
    'Quran(translator sheet)',
    () => const QuranPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'translation sheet';
      await _tap(
        tester,
        find.byTooltip(l10n.translate('quran_translation_language')),
      );
      expect(find.text(l10n.translate('quran_translator')), findsOneWidget);
      await _scrollAll(tester, ctx, 'translation sheet');
    },
  ),
  _Screen(
    'QuranSearch',
    () => const QuranSearchPage(),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'search';
      await tester.enterText(find.byType(TextField), 'رحمن');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AppCard), findsWidgets);
      await _scrollAll(tester, ctx, 'results');
    },
  ),
  _Screen('HadithBooks', () => const HadithBooksPage()),
  _Screen(
    'HadithChapters',
    () => HadithChaptersPage(book: kHadithBooks.first),
    interact: (tester, ctx, l10n) async {
      await _scrollAll(tester, ctx, 'chapters');
      ctx.step = 'filter';
      await tester.enterText(find.byType(TextField), 'prayer');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Prayer'), findsWidgets);
    },
  ),
  _Screen(
    'HadithChapter',
    () => HadithChapterPage(
      book: kHadithBooks.first,
      section: kHadithBooks.first.sections.first,
    ),
  ),
  _Screen(
    'SurahDetail(auto play)',
    () => SurahDetailPage(surah: _surahs[1]),
    interact: (tester, ctx, l10n) async {
      final audio = sl<AudioService>() as _FakeAudio;
      ctx.step = 'auto play from the first ayah';
      await _tap(tester, find.byTooltip(l10n.play).first);
      expect(audio.lists, hasLength(1));
      expect(audio.lists.single.mediaId, 'surah_2');
      expect(audio.lists.single.urls, hasLength(7));
      ctx.step = 'follows the ayah being recited';
      audio.emit(const AudioStatus(mediaId: 'surah_2', isPlaying: true), 4);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Ayah 5 is on screen with a pause button.
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byTooltip(l10n.pause),
        ),
        findsOneWidget,
      );
      ctx.step = 'auto play off: one ayah only';
      audio.emit(AudioStatus.idle, null);
      await tester.pump();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.text(l10n.translate('quran_auto_play')));
      await _tap(tester, find.byTooltip(l10n.play).first);
      expect(audio.urls, ['https://example.test/1.mp3']);
      expect(audio.lists, hasLength(1));
    },
  ),
  _Screen(
    'SurahDetail(mushaf)',
    () => SurahDetailPage(surah: _surahs[1]),
    interact: (tester, ctx, l10n) async {
      ctx.step = 'mushaf mode';
      await _tap(tester, find.text(l10n.mushaf));
      expect(find.text('${l10n.juzN(1)}  ·  ${l10n.pageN(2)}'), findsOneWidget);
      await _scrollAll(tester, ctx, 'mushaf');
      ctx.step = 'ayah sheet';
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
      await tester.pumpAndSettle();
      final page = find.byWidgetPredicate(
        (w) =>
            w is RichText &&
            (w.text.toPlainText().contains('\uFD3F') ||
                w.text.toPlainText().contains('\u06DD')),
      );
      await tester.ensureVisible(page.first);
      await tester.pumpAndSettle();
      // Page cards can be taller than the screen: tap the first words
      // (top right, the text is right-to-left), past the gold "الجزء ١"
      // label that opens the para.
      // Where the label ends depends on the font and text scale: try a few
      // spots along the first line.
      for (final dx in const [-130.0, -170.0, -210.0, -250.0]) {
        await tester.tapAt(tester.getTopRight(page.first) + Offset(dx, 24));
        await tester.pumpAndSettle();
        if (find.text(l10n.play_from_here).evaluate().isNotEmpty) break;
      }
      expect(find.text(l10n.play_from_here), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      ctx.step = 'back to translation';
      await _tap(tester, find.text(l10n.translation).first);
    },
  ),
  _Screen('Profile(guest)', () => const ProfilePage()),
  _Screen(
    'Profile(signed in)',
    () => const ProfilePage(),
    auth: _Auth.signedIn,
  ),
  _Screen(
    'Settings(signed in)',
    () => const SettingsPage(),
    auth: _Auth.signedIn,
  ),
  _Screen('Home(signed in)', () => const HomePage(), auth: _Auth.signedIn),
  _Screen('MosqueFinder(no location)', () => const MosqueFinderPage()),
];

Future<void> _runScreen(
  WidgetTester tester,
  _Screen screen,
  String code,
  double scale,
) async {
  final ctx = _Ctx(screen.name, code, scale);
  final locale = Locale(code);
  final l10n = AppLocalizations(locale);
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;

  // Compass: emit a reading for the "compass" variant, nothing otherwise.
  const compass = EventChannel('hemanthraj/flutter_compass');
  tester.binding.defaultBinaryMessenger.setMockStreamHandler(
    compass,
    MockStreamHandler.inline(
      onListen: (args, sink) {
        if (screen.name == 'Qibla(compass)') sink.success(<double>[35, 35, 15]);
      },
    ),
  );

  final original = FlutterError.onError;
  FlutterError.onError = ctx.record;
  try {
    await tester.pumpWidget(_app(screen.build(), locale, scale, screen.auth));
    await _frames(tester, ctx);
    if (screen.settle != null) {
      await tester.pump(screen.settle!);
      await _frames(tester, ctx, n: 1);
    }
    await _scrollAll(tester, ctx, 'page');
    if (screen.interact != null) {
      // Back to the top before interacting.
      for (final e in find.byType(Scrollable).evaluate()) {
        final s = (e as StatefulElement).state as ScrollableState;
        if (s.position.hasPixels) s.position.jumpTo(0);
      }
      await tester.pump();
      try {
        await screen.interact!(tester, ctx, l10n);
      } on TestFailure catch (e) {
        ctx.errors.add(
          'QAHARNESS|${screen.name}|$code|$scale|${ctx.step}|${e.message}',
        );
      } on StateError catch (e) {
        ctx.errors.add('QAHARNESS|${screen.name}|$code|$scale|${ctx.step}|$e');
      }
      await _frames(tester, ctx);
    }
    ctx.step = 'teardown';
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  } finally {
    FlutterError.onError = original;
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(compass, null);
    tester.view.reset();
  }
  expect(ctx.errors, isEmpty, reason: ctx.errors.join('\n'));
}

Future<void> _loadRealFont() async {
  const candidates = [
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/Library/Fonts/Arial Unicode.ttf',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    final data = ByteData.view(Uint8List.fromList(bytes).buffer);
    for (final family in ['Roboto', 'MaterialIcons-fallback']) {
      final loader = FontLoader(family)..addFont(Future.value(data));
      await loader.load();
    }
    return;
  }
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    AppFonts.useGoogleFonts = false;
    await initializeDateFormatting();
    PackageInfo.setMockInitialValues(
      appName: 'Barakah Time',
      packageName: 'com.tehreem.barakah_time',
      version: '1.2.3',
      buildNumber: '45',
      buildSignature: '',
    );
    await _loadRealFont();
  });

  setUp(() async {
    AppInitStatus.firebaseReady = true;
    await _registerServices();
  });

  tearDown(() async {
    AppInitStatus.reset();
    await sl.reset();
  });

  for (final screen in _screens) {
    group(screen.name, () {
      for (final code in _localeCodes) {
        for (final scale in _scales) {
          testWidgets('$code @ 360x640 x$scale', (tester) async {
            await _runScreen(tester, screen, code, scale);
          });
        }
      }
    });
  }
}
