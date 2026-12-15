import 'package:barakah_time/core/localization/app_localizations.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:barakah_time/data/datasources/local/settings_prefs.dart';
import 'package:barakah_time/data/repositories/daily_ayah_repository.dart';
import 'package:barakah_time/presentation/blocs/settings_bloc.dart';
import 'package:barakah_time/presentation/daily_inspiration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('three new reminders every day: ayah, name of Allah, dua', () async {
    final now = DateTime(2026, 12, 15, 7);
    final items = await DailyInspiration.reminders(
      now: now,
      days: 7,
      l10n: AppLocalizations(const Locale('ur')),
      translationLanguage: 'ur',
      ayahs: DailyAyahRepository(QuranBundle()),
    );
    expect(items, hasLength(21));
    final first = items.take(3).toList();
    expect(first[0].time, DateTime(2026, 12, 15, 8, 30));
    expect(first[0].title, 'آج کی آیت');
    expect(first[0].body, matches(RegExp(r'\[\d+:\d+\]$')));
    expect(first[1].time, DateTime(2026, 12, 15, 13, 30));
    expect(first[1].title, 'اللہ کا نام');
    expect(first[2].time, DateTime(2026, 12, 15, 17, 30));
    expect(first[2].title, startsWith('دعا: '));
    for (final r in items) {
      expect(r.body.length, lessThanOrEqualTo(DailyInspiration.maxBody + 20));
    }
    // A different ayah, name and dua each day.
    for (var k = 0; k < 3; k++) {
      final bodies = {for (var d = 0; d < 7; d++) items[d * 3 + k].body};
      expect(bodies, hasLength(7));
    }
  });

  test('daily reminders, night and Kahf reminders and light theme are '
      'the defaults', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final s = SettingsBloc.readFromPrefs(prefs, countryCode: 'PK');
    expect(s.dailyReminder, isTrue);
    expect(s.nightReminder, isTrue);
    expect(s.kahfReminder, isTrue);
    expect(s.themeMode, 'light');
    await prefs.setBool(SettingsPrefs.dailyReminder, false);
    expect(
      SettingsBloc.readFromPrefs(prefs, countryCode: 'PK').dailyReminder,
      isFalse,
    );
  });
}
