import 'package:barakah_time/core/theme/app_fonts.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:barakah_time/data/datasources/local/settings_prefs.dart';
import 'package:barakah_time/data/repositories/quran_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('IndoPak text: 6236 ayahs, all drawable by the IndoPak font', () async {
    final texts = await QuranBundle().indoPak();
    expect(texts, hasLength(6236));
    expect(texts!.every(AppFonts.indoPakCovers), isTrue);
    // Al-Fatiha numbered as Hafs: ayah 1 is the bismillah, ayah 7 the
    // whole of "sirat alladhina ... wa la ad-dallin".
    expect(texts[0], 'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ');
    expect(texts[6], startsWith('صِرَاطَ'));
    expect(texts[6], contains('الْمَغْضُوْبِ'));
    // Later surahs carry no bismillah prefix.
    expect(texts[7], isNot(contains('بِسْمِ')));
  });

  test('Uthmani text is not drawn with the IndoPak font', () {
    expect(AppFonts.indoPakCovers('بِسۡمِ ٱللَّهِ'), isFalse);
    expect(AppFonts.indoPakCovers('سُبْحَانَ اللّٰهِ'), isTrue);
  });

  QuranRepository repo(bool indoPak) => QuranRepository(
    client: _offline,
    cache: _MemoryCache(),
    bundle: QuranBundle(),
    useIndoPak: () => indoPak,
  );

  test('repository serves IndoPak text when chosen', () async {
    final indo = await repo(true).getSurahWithTranslation(2);
    final uth = await repo(false).getSurahWithTranslation(2);
    expect(indo, hasLength(286));
    expect(indo[254].number, 262);
    expect(indo[254].text, startsWith('اَللّٰهُ'));
    expect(uth[254].text, isNot(indo[254].text));
    // Everything else (translation, audio) unchanged.
    expect(indo[254].translation, uth[254].translation);
    expect(indo[254].audio, uth[254].audio);

    final juz = await repo(true).getJuz(30);
    expect(juz.last.text, 'مِنَ الْجِنَّةِ وَالنَّاسِࣖ');
  });

  test('IndoPak is the default Quran font; a saved choice is kept', () async {
    SharedPreferences.setMockInitialValues({});
    var prefs = await SharedPreferences.getInstance();
    expect(SettingsPrefs.quranFontOf(prefs), SettingsPrefs.indoPakFont);
    SharedPreferences.setMockInitialValues({SettingsPrefs.quranFont: 'amiri'});
    prefs = await SharedPreferences.getInstance();
    expect(SettingsPrefs.quranFontOf(prefs), 'amiri');
  });
}
