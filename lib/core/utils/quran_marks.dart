import '../constants/quran_meta.dart';

/// Para (juz) quarter marks used in South Asian mushafs.
enum JuzQuarter {
  /// الربع: a quarter of the para.
  quarter,

  /// النصف: half of the para.
  half,

  /// الثلاثة: three quarters of the para.
  threeQuarters,
}

/// Structural marks for one ayah.
class AyahMarks {
  const AyahMarks({
    this.juzStart,
    this.quarter,
    this.rukuEnd = false,
    this.sajda = false,
  });

  /// Para number when a para starts at this ayah.
  final int? juzStart;

  /// Para quarter that starts at this ayah.
  final JuzQuarter? quarter;

  /// The ayah ends a ruku (ع).
  final bool rukuEnd;

  /// The ayah is a sajda (prostration) ayah (۩).
  final bool sajda;

  static const none = AyahMarks();

  bool get isEmpty => juzStart == null && quarter == null && !rukuEnd && !sajda;
}

abstract final class QuranMarks {
  static final List<int> _surahStarts = () {
    final starts = <int>[];
    var total = 0;
    for (final c in kSurahAyahCounts) {
      starts.add(total);
      total += c;
    }
    return starts;
  }();

  static final Map<int, int> _juzByStart = {
    for (var i = 0; i < kJuzStarts.length; i++)
      globalAyah(kJuzStarts[i].$1, kJuzStarts[i].$2): i + 1,
  };

  static final Map<int, int> _quarterIndex = {
    for (var i = 0; i < kHizbQuarterStarts.length; i++)
      kHizbQuarterStarts[i]: i,
  };

  /// Global ayah number (1..6236) of [ayah] in [surah].
  static int globalAyah(int surah, int ayah) => _surahStarts[surah - 1] + ayah;

  /// Para (1..30) that contains global ayah [global].
  static int juzOf(int global) {
    var juz = 1;
    for (var i = 0; i < kJuzStarts.length; i++) {
      if (globalAyah(kJuzStarts[i].$1, kJuzStarts[i].$2) <= global) {
        juz = i + 1;
      }
    }
    return juz;
  }

  static AyahMarks of(int global) {
    final juz = _juzByStart[global];
    final q = _quarterIndex[global];
    final quarter = switch (q == null ? null : q % 8) {
      2 => JuzQuarter.quarter,
      4 => JuzQuarter.half,
      6 => JuzQuarter.threeQuarters,
      _ => null,
    };
    return AyahMarks(
      juzStart: juz,
      quarter: quarter,
      rukuEnd: kRukuEnds.contains(global),
      sajda: kSajdas.containsKey(global),
    );
  }

  /// Traditional para names (from each para's opening words).
  static const juzNames = [
    'الم',
    'سَيَقُولُ',
    'تِلْكَ الرُّسُلُ',
    'لَنْ تَنَالُوا',
    'وَالْمُحْصَنَاتُ',
    'لَا يُحِبُّ اللَّهُ',
    'وَإِذَا سَمِعُوا',
    'وَلَوْ أَنَّنَا',
    'قَالَ الْمَلَأُ',
    'وَاعْلَمُوا',
    'يَعْتَذِرُونَ',
    'وَمَا مِنْ دَابَّةٍ',
    'وَمَا أُبَرِّئُ',
    'رُبَمَا',
    'سُبْحَانَ الَّذِي',
    'قَالَ أَلَمْ',
    'اقْتَرَبَ',
    'قَدْ أَفْلَحَ',
    'وَقَالَ الَّذِينَ',
    'أَمَّنْ خَلَقَ',
    'اتْلُ مَا أُوحِيَ',
    'وَمَنْ يَقْنُتْ',
    'وَمَا لِيَ',
    'فَمَنْ أَظْلَمُ',
    'إِلَيْهِ يُرَدُّ',
    'حم',
    'قَالَ فَمَا خَطْبُكُمْ',
    'قَدْ سَمِعَ اللَّهُ',
    'تَبَارَكَ الَّذِي',
    'عَمَّ',
  ];
}
