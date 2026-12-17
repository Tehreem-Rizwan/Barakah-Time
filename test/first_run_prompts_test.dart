import 'dart:async';

import 'package:barakah_time/core/localization/app_localizations.dart';
import 'package:barakah_time/core/services/location_service.dart';
import 'package:barakah_time/core/services/notification_service.dart';
import 'package:barakah_time/injection_container.dart';
import 'package:barakah_time/presentation/blocs/location_bloc.dart';
import 'package:barakah_time/presentation/blocs/settings_bloc.dart';
import 'package:barakah_time/presentation/pages/first_run_prompts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotifications implements NotificationService {
  _FakeNotifications({
    required this.grant,
    required this.exact,
    this.alreadyAllowed = false,
  });
  final bool grant;
  final bool exact;
  final bool alreadyAllowed;
  int permissionAsks = 0;
  int exactAsks = 0;
  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return grant;
  }

  @override
  Future<bool> arePermissionsGranted() async => alreadyAllowed;

  @override
  Future<void> cancelAll() async {}

  @override
  Future<bool> canScheduleExactAlarms() async => exact;
  @override
  Future<bool> requestExactAlarmsPermission() async {
    exactAsks++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _NoGps implements LocationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// GPS whose permission question is answered when [answer] completes and
/// whose fix never arrives (a slow GPS).
class _SlowGps implements LocationService {
  final answer = Completer<void>();
  final fix = Completer<Position>();
  @override
  Future<void> get permissionQuestion => answer.future;
  @override
  Future<Position> getCurrentPosition({bool forceRefresh = false}) =>
      fix.future;

  /// Ends the pending fetch inside the test, so the bloc can close.
  Future<void> finish(WidgetTester tester) async {
    fix.completeError(const LocationException(LocationFailure.unknown, 'end'));
    await tester.pump();
  }
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Future<(SettingsBloc, BuildContext)> _pump(
  WidgetTester tester,
  _FakeNotifications n, {
  LocationBloc? locationBloc,
}) async {
  await sl.reset();
  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(prefs);
  sl.registerSingleton<NotificationService>(n);
  final settings = SettingsBloc(
    prefs,
    countryCode: 'PK',
    notificationService: n,
  );
  final location =
      locationBloc ??
      (LocationBloc(_NoGps())..add(
        UpdateLocationManually(
          latitude: 33.7,
          longitude: 73.0,
          city: 'Islamabad',
        ),
      ));
  late BuildContext ctx;
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder:
          (_, __) => MultiBlocProvider(
            providers: [
              BlocProvider.value(value: settings),
              BlocProvider.value(value: location),
            ],
            child: MaterialApp(
              localizationsDelegates: const [AppLocalizationsDelegate()],
              home: Builder(
                builder: (c) {
                  ctx = c;
                  return const Scaffold();
                },
              ),
            ),
          ),
    ),
  );
  await tester.pump();
  addTearDown(settings.close);
  addTearDown(location.close);
  return (settings, ctx);
}

/// Lets the prompt run: the pause after the location dialog, then dialogs.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump(FirstRunPrompts.dialogGap * 2);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirstRunPrompts.installId = () async => 111;
  });
  final l10n = AppLocalizations(const Locale('en'));

  testWidgets('asks once, enables notifications, explains exact alarms', (
    tester,
  ) async {
    final n = _FakeNotifications(grant: true, exact: false);
    final (settings, ctx) = await _pump(tester, n);

    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, greaterThanOrEqualTo(1));
    expect(settings.state.notificationsEnabled, isTrue);
    expect(find.text(l10n.exact_alarm_prompt_title), findsOneWidget);

    await tester.tap(find.text(l10n.open_settings));
    await tester.pumpAndSettle();
    expect(n.exactAsks, 1);

    // Never asked again.
    final asks = n.permissionAsks;
    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, asks);
  });

  testWidgets('declined: stays off and is not asked again', (tester) async {
    final n = _FakeNotifications(grant: false, exact: false);
    final (settings, ctx) = await _pump(tester, n);

    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, 1);
    expect(settings.state.notificationsEnabled, isFalse);
    expect(find.text(l10n.exact_alarm_prompt_title), findsNothing);

    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, 1);
  });

  testWidgets('no exact-alarm dialog when already allowed', (tester) async {
    final n = _FakeNotifications(grant: true, exact: true);
    final (settings, ctx) = await _pump(tester, n);
    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(settings.state.notificationsEnabled, isTrue);
    expect(find.text(l10n.exact_alarm_prompt_title), findsNothing);
    expect(n.exactAsks, 0);
  });

  testWidgets('asks again after a reinstall restores old app data', (
    tester,
  ) async {
    // Backup restored "asked" (from another install) and "on", but the new
    // install has no notification permission.
    SharedPreferences.setMockInitialValues({
      FirstRunPrompts.askedKey: 42,
      'notifications_enabled': true,
    });
    final n = _FakeNotifications(grant: true, exact: true);
    final (settings, ctx) = await _pump(tester, n);
    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, greaterThanOrEqualTo(1));
    expect(settings.state.notificationsEnabled, isTrue);
    expect(sl<SharedPreferences>().getInt(FirstRunPrompts.askedKey), 111);
  });

  testWidgets('restored "on" but declined: switched off to match', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'notifications_enabled': true});
    final n = _FakeNotifications(grant: false, exact: true);
    final (settings, ctx) = await _pump(tester, n);
    expect(settings.state.notificationsEnabled, isTrue);
    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, 1);
    expect(settings.state.notificationsEnabled, isFalse);
  });

  testWidgets('already allowed and on: no question', (tester) async {
    SharedPreferences.setMockInitialValues({'notifications_enabled': true});
    final n = _FakeNotifications(grant: true, exact: true, alreadyAllowed: true);
    final (settings, ctx) = await _pump(tester, n);
    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, 0);
    expect(settings.state.notificationsEnabled, isTrue);
  });

  testWidgets('asks right after the location answer, not after the GPS fix', (
    tester,
  ) async {
    final gps = _SlowGps();
    final location = LocationBloc(gps)..add(FetchLocation());
    final n = _FakeNotifications(grant: true, exact: true);
    final (settings, ctx) = await _pump(tester, n, locationBloc: location);
    expect(location.state, isA<LocationLoading>());

    FirstRunPrompts.run(ctx);
    await _settle(tester);
    expect(n.permissionAsks, 0, reason: 'location dialog still open');

    gps.answer.complete();
    await _settle(tester);
    expect(location.state, isA<LocationLoading>(), reason: 'GPS still slow');
    expect(n.permissionAsks, greaterThanOrEqualTo(1));
    expect(settings.state.notificationsEnabled, isTrue);
    await gps.finish(tester);
  });

  testWidgets('started on onboarding, finishes after moving to main', (
    tester,
  ) async {
    final gps = _SlowGps();
    final location = LocationBloc(gps)..add(FetchLocation());
    final n = _FakeNotifications(grant: true, exact: false);
    final (settings, onboarding) = await _pump(
      tester,
      n,
      locationBloc: location,
    );

    FirstRunPrompts.run(onboarding);
    await _settle(tester);

    // Onboarding is replaced by the main screen, which also calls run().
    late BuildContext main;
    Navigator.of(onboarding).pushReplacement(
      MaterialPageRoute<void>(
        builder: (c) {
          main = c;
          return const Scaffold();
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(onboarding.mounted, isFalse);
    FirstRunPrompts.run(main);

    gps.answer.complete();
    await _settle(tester);
    expect(n.permissionAsks, greaterThanOrEqualTo(1));
    expect(settings.state.notificationsEnabled, isTrue);
    expect(find.text(l10n.exact_alarm_prompt_title), findsOneWidget);
    await gps.finish(tester);
  });
}
