import 'package:barakah_time/core/constants/quran_meta.dart';
import 'package:barakah_time/core/utils/quran_marks.dart';
import 'package:barakah_time/data/repositories/quran_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('global ayah numbers', () {
    expect(QuranMarks.globalAyah(1, 1), 1);
    expect(QuranMarks.globalAyah(2, 255), 262);
    expect(QuranMarks.globalAyah(114, 6), 6236);
  });

  test('30 paras, with the known starts', () {
    expect(kJuzStarts.length, 30);
    expect(kJuzStarts[1], (2, 142));
    expect(kJuzStarts[6], (5, 82));
    expect(kJuzStarts[29], (78, 1));
    expect(QuranMarks.juzOf(1), 1);
    expect(QuranMarks.juzOf(QuranMarks.globalAyah(2, 141)), 1);
    expect(QuranMarks.juzOf(QuranMarks.globalAyah(2, 142)), 2);
    expect(QuranMarks.juzOf(6236), 30);
    expect(QuranMarks.juzNames.length, 30);
  });

  test('para start and para quarters (rub, nisf, thalatha)', () {
    expect(QuranMarks.of(QuranMarks.globalAyah(2, 142)).juzStart, 2);
    // Para 1 = hizb quarters 1..8: quarter 3 starts the 1/4 mark, etc.
    expect(QuranMarks.of(kHizbQuarterStarts[2]).quarter, JuzQuarter.quarter);
    expect(QuranMarks.of(kHizbQuarterStarts[4]).quarter, JuzQuarter.half);
    expect(
      QuranMarks.of(kHizbQuarterStarts[6]).quarter,
      JuzQuarter.threeQuarters,
    );
    // Odd quarters (hizb halves) are not marked; para starts aren't quarters.
    expect(QuranMarks.of(kHizbQuarterStarts[3]).quarter, isNull);
    expect(QuranMarks.of(kHizbQuarterStarts[8]).quarter, isNull);
    expect(QuranMarks.of(kHizbQuarterStarts[8]).juzStart, 2);
    expect(kHizbQuarterStarts.length, 240);
  });

  test('ruku ends and sajdas', () {
    expect(kRukuEnds.length, 556);
    expect(QuranMarks.of(7).rukuEnd, isTrue); // end of Al-Fatiha
    expect(QuranMarks.of(QuranMarks.globalAyah(2, 7)).rukuEnd, isTrue);
    expect(QuranMarks.of(QuranMarks.globalAyah(2, 8)).rukuEnd, isFalse);
    expect(QuranMarks.of(6236).rukuEnd, isTrue);
    expect(kSajdas.length, 15);
    expect(QuranMarks.of(QuranMarks.globalAyah(7, 206)).sajda, isTrue);
    expect(QuranMarks.of(QuranMarks.globalAyah(96, 19)).sajda, isTrue);
    expect(QuranMarks.of(QuranMarks.globalAyah(96, 18)).sajda, isFalse);
    expect(QuranMarks.of(QuranMarks.globalAyah(2, 8)).isEmpty, isTrue);
  });

  test('para responses keep surah info and strip each bismillah', () {
    Map<String, dynamic> ar(int n, int surah, int inSurah, String text) => {
      'number': n,
      'text': text,
      'numberInSurah': inSurah,
      'juz': 30,
      'manzil': 7,
      'page': 582,
      'ruku': 1,
      'hizbQuarter': 233,
      'sajda': false,
      'surah': {'number': surah, 'name': 'سورة', 'englishName': 'S$surah'},
    };
    const bism = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
    final ayahs = QuranRepository.combineJuzAyahs(
      [ar(5712, 78, 40, 'last'), ar(5713, 79, 1, '$bism وَٱلنَّٰزِعَٰتِ')],
      [
        {'text': 't1'},
        {'text': 't2'},
      ],
      [
        {'audio': 'a1'},
        {'audio': 'a2'},
      ],
    );
    expect(ayahs[0].surahNumber, 78);
    expect(ayahs[1].surahEnglishName, 'S79');
    expect(ayahs[1].text.contains('بِسْمِ'), isFalse);
    expect(ayahs[1].translation, 't2');
    expect(ayahs[1].audio, 'a2');
  });
}
