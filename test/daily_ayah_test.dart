import 'package:barakah_time/core/constants/daily_ayats.dart';
import 'package:barakah_time/core/utils/quran_marks.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:barakah_time/data/repositories/daily_ayah_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('daily ayah references are real, distinct ayahs', () async {
    final surahs = (await QuranBundle().surahList())!;
    final seen = <(int, int)>{};
    for (final ref in kDailyAyahRefs) {
      final (surah, ayah) = ref;
      expect(surah, inInclusiveRange(1, 114), reason: '$ref');
      final count = (surahs[surah - 1] as Map)['numberOfAyahs'] as int;
      expect(ayah, inInclusiveRange(1, count), reason: '$ref');
      expect(seen.add(ref), isTrue, reason: 'duplicate $ref');
    }
    expect(kDailyAyahRefs.length, greaterThanOrEqualTo(200));
  });

  test('a new ayah every day, the same all day', () {
    final morning = DateTime(2026, 12, 15, 6);
    final night = DateTime(2026, 12, 15, 23, 59);
    final tomorrow = DateTime(2026, 12, 16, 0, 1);
    expect(dailyAyahIndex(morning), dailyAyahIndex(night));
    expect(dailyAyahIndex(tomorrow), isNot(dailyAyahIndex(night)));
    final week = {
      for (var d = 0; d < 7; d++) dailyAyahIndex(DateTime(2026, 12, 15 + d)),
    };
    expect(week, hasLength(7));
  });

  test('loads text and translation from the bundled Quran', () async {
    final repo = DailyAyahRepository(QuranBundle());
    // Find a day whose ayah is Ayat al-Kursi.
    var day = DateTime(2026);
    while (kDailyAyahRefs[dailyAyahIndex(day)] != (2, 255)) {
      day = day.add(const Duration(days: 1));
    }
    final ur = (await repo.forDay(day, translationLanguage: 'ur'))!;
    expect(ur.ayah, QuranMarks.globalAyah(2, 255));
    expect(ur.surah, 'Surah Al-Baqara [2:255]');
    final uthmani = (await QuranBundle().texts(QuranBundle.arabicEdition))!;
    expect(ur.arabic, uthmani[261]);
    expect(ur.translation, contains('خدا'));
    final en = (await repo.forDay(day, translationLanguage: 'en'))!;
    expect(en.translation, contains('Allah'));
    final indoPak =
        (await repo.forDay(day, translationLanguage: 'ur', indoPak: true))!;
    expect(indoPak.arabic, (await QuranBundle().indoPak())![261]);
  });
}
