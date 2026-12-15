import '../../core/constants/daily_ayats.dart';
import '../../core/utils/arabic_text.dart';
import '../../core/utils/quran_marks.dart';
import '../datasources/local/quran_bundle.dart';
import 'quran_repository.dart';

/// The ayah of the day, read from the bundled Quran (works offline).
class DailyAyahRepository {
  DailyAyahRepository(this._bundle);

  final QuranBundle _bundle;
  List<String>? _uthmani;

  /// Today's (or [day]'s) ayah, translated into [translationLanguage]
  /// (a bundled edition), in IndoPak script when [indoPak]. Null when the
  /// bundle can't be read.
  Future<DailyAyat?> forDay(
    DateTime day, {
    required String translationLanguage,
    bool indoPak = false,
  }) async {
    final (surah, ayah) = kDailyAyahRefs[dailyAyahIndex(day)];
    final n = QuranMarks.globalAyah(surah, ayah);
    String? arabic;
    if (indoPak) arabic = (await _bundle.indoPak())?[n - 1];
    if (arabic == null) {
      final uthmani =
          _uthmani ??= await _bundle.texts(QuranBundle.arabicEdition);
      if (uthmani == null) return null;
      arabic = uthmani[n - 1];
      if (ayah == 1 && ArabicText.surahHasBismillahPrefix(surah)) {
        arabic = ArabicText.stripBismillah(arabic);
      }
    }
    final translations = await _bundle.texts(
      QuranRepository.translationEditionFor(translationLanguage),
    );
    final surahs = await _bundle.surahList();
    if (translations == null || surahs == null) return null;
    final name = (surahs[surah - 1] as Map)['englishName'] as String? ?? '';
    return DailyAyat(
      arabic: arabic,
      translation: translations[n - 1],
      surah: 'Surah $name [$surah:$ayah]',
      ayah: n,
    );
  }
}
