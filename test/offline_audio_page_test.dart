import 'dart:io';

import 'package:barakah_time/core/localization/app_localizations.dart';
import 'package:barakah_time/core/services/offline_audio.dart';
import 'package:barakah_time/core/theme/app_theme.dart';
import 'package:barakah_time/domain/entities/surah.dart';
import 'package:barakah_time/presentation/pages/offline_audio_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final code in ['en', 'ar', 'fa', 'ur', 'tr']) {
    testWidgets('offline audio page ($code, text 1.3, small phone)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final tmp = Directory.systemTemp.createTempSync('offline_page');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final offline = OfflineAudio(
        prefs: prefs,
        baseDir: () async => tmp,
        client: MockClient((_) async => http.Response.bytes([1], 200)),
      );
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final locale = Locale(code);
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
                home: OfflineAudioPage(downloads: offline, prefs: prefs),
              ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 200));
      final l10n = AppLocalizations(locale);
      expect(find.text(l10n.translate('offline_download_all')), findsOneWidget);
      expect(
        find.text(l10n.translate('offline_count').replaceAll('{n}', '0')),
        findsOneWidget,
      );
      // Arabic has no translation voice, so no switch.
      expect(
        find.text(l10n.translate('offline_include_translation')),
        code == 'ar' ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('lists downloaded surahs by name and deletes one', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final tmp = Directory.systemTemp.createTempSync('offline_list');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final offline = OfflineAudio(
      prefs: prefs,
      baseDir: () async => tmp,
      client: MockClient((_) async => http.Response.bytes([1, 2, 3], 200)),
    );
    await tester.runAsync(() async {
      await offline.downloadSurah(1);
      await offline.downloadSurah(112);
    });
    expect(offline.downloadedSurahs, [1, 112]);
    Surah surah(int n, String en, String ar) => Surah(
      number: n,
      name: ar,
      englishName: en,
      englishNameTranslation: '',
      numberOfAyahs: 1,
      revelationType: 'Meccan',
    );
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder:
            (_, _) => MaterialApp(
              theme: AppTheme.dark(const Locale('en'), useGoogleFonts: false),
              localizationsDelegates: const [
                AppLocalizationsDelegate(),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              home: OfflineAudioPage(
                downloads: offline,
                prefs: prefs,
                loadSurahs:
                    () async => [
                      surah(1, 'Al-Faatiha', 'الفاتحة'),
                      surah(112, 'Al-Ikhlaas', 'الإخلاص'),
                    ],
              ),
            ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    final l10n = AppLocalizations(const Locale('en'));
    await tester.scrollUntilVisible(find.text('Al-Ikhlaas'), 200);
    expect(
      find.text(l10n.translate('offline_downloaded_list')),
      findsOneWidget,
    );
    expect(find.text('Al-Faatiha'), findsOneWidget);
    expect(find.textContaining('الإخلاص'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('Al-Ikhlaas'),
          matching: find.byType(ListTile),
        ),
        matching: find.byIcon(Icons.delete_outline_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text(l10n.translate('offline_delete')));
    await tester.pumpAndSettle();
    // Deleting touches real files: give them real time.
    for (var i = 0; i < 50 && offline.downloadedSurahs.length > 1; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(offline.downloadedSurahs, [1]);
    expect(find.text('Al-Ikhlaas'), findsNothing);
    expect(find.text('Al-Faatiha'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
