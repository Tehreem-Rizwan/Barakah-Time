import 'package:barakah_time/core/constants/hajj_guide.dart';
import 'package:barakah_time/core/localization/app_localizations.dart';
import 'package:barakah_time/core/theme/app_theme.dart';
import 'package:barakah_time/presentation/pages/hajj_guide_page.dart';
import 'package:barakah_time/presentation/pages/namaz_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every step has a title, what, how and dua text in each language', () {
    for (final step in kHajjSteps) {
      for (final lang in ['ur', 'en', 'fa', 'tr']) {
        expect(step.what[lang], isNotEmpty, reason: '${step.key}/$lang');
        expect(step.how[lang], isNotEmpty, reason: '${step.key}/$lang');
        if (step.arabic != null) {
          expect(step.meanings[lang], isNotEmpty, reason: '${step.key}/$lang');
        }
      }
      // Same number of instructions in every language.
      expect(
        {
          for (final l in ['ur', 'en', 'fa', 'tr']) step.how[l]!.length,
        },
        hasLength(1),
        reason: step.key,
      );
      for (final code in ['en', 'ar', 'fa', 'ur', 'tr']) {
        final l10n = AppLocalizations(Locale(code));
        expect(l10n.translate(step.key), isNot(step.key), reason: code);
      }
    }
  });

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
              home: HajjGuidePage(prefs: prefs),
            ),
      ),
    );
    await tester.pump();
  }

  for (final code in ['en', 'ar', 'fa', 'ur', 'tr']) {
    testWidgets('hajj guide ($code, text 1.3, small phone): points open in '
        'Urdu', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final locale = Locale(code);
      final l10n = AppLocalizations(locale);
      await pumpPage(tester, locale, prefs);

      final ihram = find.text(l10n.translate('hajj_ihram'));
      expect(ihram, findsOneWidget);
      final urduWhat = kHajjSteps.first.what['ur']!;
      expect(find.text(urduWhat), findsNothing);

      await tester.tap(ihram);
      await tester.pumpAndSettle();
      expect(find.text(urduWhat), findsOneWidget);
      expect(find.text(kHajjHowLabel['ur']!), findsOneWidget);
      expect(find.text(kHajjSteps.first.how['ur']!.first), findsOneWidget);
      // Talbiyah and its Urdu translation.
      await tester.scrollUntilVisible(
        find.text(kHajjSteps.first.meanings['ur']!),
        200,
      );

      // Open Arafat, further down.
      final arafat = find.text(l10n.translate('hajj_arafat'));
      await tester.scrollUntilVisible(arafat, 300);
      await tester.tap(arafat);
      await tester.pumpAndSettle();
      final arafatStep = kHajjSteps.firstWhere((s) => s.key == 'hajj_arafat');
      await tester.scrollUntilVisible(
        find.text(arafatStep.how['ur']!.last),
        200,
      );

      // The last point renders too.
      await tester.scrollUntilVisible(
        find.text(l10n.translate('hajj_wada')),
        400,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('English choice shows English and is shared with Namaz', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await pumpPage(tester, const Locale('ur'), prefs);
    await tester.tap(find.text('English'));
    await tester.pump();
    final ihram = find.text(
      AppLocalizations(const Locale('ur')).translate('hajj_ihram'),
    );
    await tester.tap(ihram);
    await tester.pumpAndSettle();
    expect(find.text(kHajjSteps.first.what['en']!), findsOneWidget);
    expect(find.text('What to do'), findsOneWidget);
    expect(prefs.getString(NamazPage.langKey), 'en');
    // Tap again: closes.
    await tester.tap(ihram);
    await tester.pumpAndSettle();
    expect(find.text(kHajjSteps.first.what['en']!), findsNothing);
  });
}
