import 'dart:convert';
import 'dart:io';

import 'package:barakah_time/core/constants/namaz_guide.dart';
import 'package:barakah_time/core/localization/app_localizations.dart';
import 'package:barakah_time/core/theme/app_theme.dart';
import 'package:barakah_time/data/datasources/local/quran_bundle.dart';
import 'package:barakah_time/presentation/pages/namaz_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every step has Arabic and a translation in each language', () {
    for (final step in kNamazSteps) {
      if (step.isQuran) continue;
      expect(step.arabic, isNotEmpty, reason: step.key);
      for (final lang in ['en', 'ur', 'fa', 'tr']) {
        expect(step.meanings[lang], isNotEmpty, reason: '${step.key}/$lang');
      }
    }
    for (final step in kNamazSteps) {
      for (final lang in ['en', 'ur', 'fa', 'tr']) {
        expect(
          kNamazHow[step.key]?[lang],
          isNotEmpty,
          reason: 'how ${step.key}/$lang',
        );
        expect(kNamazHowLabel[lang], isNotEmpty);
      }
    }
    for (final code in ['en', 'ar', 'fa', 'ur', 'tr']) {
      final l10n = AppLocalizations(Locale(code));
      for (final key in [
        'namaz_title',
        'namaz_tool_subtitle',
        'namaz_translation_lang',
        for (final s in kNamazSteps) s.key,
      ]) {
        expect(l10n.translate(key), isNot(key), reason: '$code/$key');
      }
    }
  });

  test('Quran parts are the right ayahs', () {
    final surah = kNamazSteps.firstWhere((s) => s.key == 'namaz_surah');
    expect(surah.ayahs.map((n) => QuranBundle.locate(n)).toList(), [
      (112, 1),
      (112, 2),
      (112, 3),
      (112, 4),
    ]);
    final dua = kNamazSteps.firstWhere((s) => s.key == 'namaz_dua');
    expect(dua.ayahs.map((n) => QuranBundle.locate(n)).toList(), [
      (14, 40),
      (14, 41),
    ]);
  });

  // The real bundled Quran files, read directly.
  final arabic = [
    for (final row
        in (jsonDecode(File('assets/quran/quran.json').readAsStringSync())
                as Map)['ayahs']
            as List)
      (row as List)[0] as String,
  ];
  NamazQuranTexts textsFor(String lang) => (
    arabic: arabic,
    translation:
        (jsonDecode(
                  File(
                    'assets/quran/${NamazPage.translationEditions[lang]}.json',
                  ).readAsStringSync(),
                )
                as List)
            .cast<String>(),
  );

  Future<void> pumpPage(
    WidgetTester tester,
    Locale locale,
    SharedPreferences prefs,
  ) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder:
            (_, _) => MaterialApp(
              theme: AppTheme.dark(locale, useGoogleFonts: false),
              locale: locale,
              supportedLocales: [
                for (final c in ['en', 'ar', 'fa', 'ur', 'tr']) Locale(c),
              ],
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
                    ).copyWith(textScaler: const TextScaler.linear(1.3)),
                    child: child!,
                  ),
              home: NamazPage(
                prefs: prefs,
                loadTexts: (lang) async => textsFor(lang),
              ),
            ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  for (final code in ['en', 'ar', 'fa', 'ur', 'tr']) {
    testWidgets('namaz page ($code, text 1.3, small phone) opens in Urdu', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final locale = Locale(code);
      await pumpPage(tester, locale, prefs);
      final l10n = AppLocalizations(locale);
      // Only the points show; details open on tap.
      expect(find.text(l10n.translate('namaz_takbir')), findsOneWidget);
      expect(find.text('اللہ سب سے بڑا ہے۔'), findsNothing);
      await tester.tap(find.text(l10n.translate('namaz_takbir')));
      await tester.pumpAndSettle();
      // Urdu is the language the first time, whatever the app language:
      // how to perform, then the translation.
      expect(find.text(kNamazHowLabel['ur']!), findsOneWidget);
      expect(find.textContaining('قبلہ رخ سیدھے کھڑے ہوں'), findsOneWidget);
      expect(find.text('اللہ سب سے بڑا ہے۔'), findsOneWidget);
      // Close it again.
      await tester.tap(find.text(l10n.translate('namaz_takbir')));
      await tester.pumpAndSettle();
      expect(find.text('اللہ سب سے بڑا ہے۔'), findsNothing);
      // Open Al-Fatihah: Arabic exactly as the bundle spells it (1:2).
      final fatihaTitle = find.text(l10n.translate('namaz_fatiha'));
      await tester.scrollUntilVisible(fatihaTitle, 200);
      await tester.tap(fatihaTitle);
      await tester.pumpAndSettle();
      final fatiha = find.textContaining(arabic[1], findRichText: true);
      await tester.scrollUntilVisible(fatiha, 200);
      expect(fatiha, findsOneWidget);
      // Urdu translation of Al-Fatihah 1:2 (Jalandhry).
      expect(
        find.textContaining('سب طرح کی تعریف', findRichText: true),
        findsOneWidget,
      );
      // Scroll to the end: the last step renders too.
      await tester.scrollUntilVisible(
        find.text(l10n.translate('namaz_salam')),
        400,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('picking English shows English and is remembered', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await pumpPage(tester, const Locale('ur'), prefs);
    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final takbir = find.text(
      AppLocalizations(const Locale('ur')).translate('namaz_takbir'),
    );
    await tester.tap(takbir);
    await tester.pumpAndSettle();
    expect(find.text('How to perform'), findsOneWidget);
    expect(find.text('Allah is the Greatest.'), findsOneWidget);
    expect(find.text('اللہ سب سے بڑا ہے۔'), findsNothing);
    expect(prefs.getString(NamazPage.langKey), 'en');

    // Opening again keeps English.
    await tester.pumpWidget(const SizedBox());
    await pumpPage(tester, const Locale('ur'), prefs);
    await tester.tap(takbir);
    await tester.pumpAndSettle();
    expect(find.text('Allah is the Greatest.'), findsOneWidget);
  });
}
