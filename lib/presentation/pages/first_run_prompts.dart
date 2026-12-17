import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/notification_service.dart';
import '../../injection_container.dart';
import '../blocs/location_bloc.dart';
import '../blocs/settings_bloc.dart';
import '../widgets/widgets.dart';

/// Asks once per install, on first use, for permission to show the adhan
/// notifications (the app's main feature), after the location question so
/// the two system dialogs never overlap. When granted, notifications are
/// switched on; Android 12+ then explains and opens "Alarms & reminders" so
/// the adhan fires exactly on time. Declining is respected: it can be
/// enabled later in Settings.
///
/// "Asked" is remembered per install (by install time), not as a plain
/// flag: Android's backup restores app data on a reinstall but not the
/// notification permission, so a restored flag would stop the question.
class FirstRunPrompts {
  FirstRunPrompts._();

  static const askedKey = 'notification_prompt_install';

  /// Pause after the location dialog closes before the next system dialog.
  static const dialogGap = Duration(milliseconds: 800);

  /// Identifies this install (its install time). Replaceable in tests.
  @visibleForTesting
  static Future<int?> Function() installId = () async {
    try {
      return (await PackageInfo.fromPlatform())
          .installTime
          ?.millisecondsSinceEpoch;
    } catch (_) {
      return null;
    }
  };

  static bool _running = false;

  /// A later caller's context, used for the exact-alarm explanation when
  /// the page that started the prompt has gone (onboarding → main).
  static BuildContext? _laterContext;

  /// Call after the first frame of onboarding and of the main screen, so
  /// the question follows the location dialog wherever that appears.
  static Future<void> run(BuildContext context) async {
    if (_running) {
      _laterContext = context;
      return;
    }
    if (!sl.isRegistered<NotificationService>() ||
        !sl.isRegistered<SharedPreferences>()) {
      return;
    }
    _running = true;
    try {
      final prefs = sl<SharedPreferences>();
      final settings = context.read<SettingsBloc>();
      final location = context.read<LocationBloc>();
      final install = await installId() ?? 0;
      if (prefs.getInt(askedKey) == install) return;

      final notifications = sl<NotificationService>();
      var granted = await notifications.arePermissionsGranted();
      if (granted && settings.state.notificationsEnabled) {
        await prefs.setInt(askedKey, install);
        return;
      }

      // The page that started this (e.g. onboarding) may be replaced while
      // we wait; the system dialogs and the blocs don't need it, only the
      // exact-alarm explanation below does.
      await _afterLocationQuestion(location);
      await Future<void>.delayed(dialogGap);
      await prefs.setInt(askedKey, install);

      if (!granted) granted = await notifications.requestPermission();
      if (!granted) {
        // E.g. restored "on" from a backup, but this install isn't allowed.
        if (settings.state.notificationsEnabled) {
          settings.add(const ToggleNotifications(false));
        }
        return;
      }
      settings.add(const ToggleNotifications(true, askExactAlarms: false));

      if (await notifications.canScheduleExactAlarms()) return;
      final dialogContext =
          context.mounted ? context : (_laterContext ?? context);
      if (!dialogContext.mounted) return;
      final open = await _explainExactAlarms(dialogContext);
      if (open) await notifications.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('First-run notification prompt failed: $e');
    } finally {
      _running = false;
      _laterContext = null;
    }
  }

  /// Waits until the location permission dialog has been answered, so the
  /// notification question follows it straight away. Doesn't wait for the
  /// GPS fix or the city name, which can take several more seconds.
  static Future<void> _afterLocationQuestion(LocationBloc bloc) async {
    bool settled(LocationState s) => s is LocationLoaded || s is LocationError;
    var state = bloc.state;
    if (state is LocationInitial) {
      // The location request hasn't started yet.
      state = await bloc.stream
          .firstWhere((s) => s is! LocationInitial)
          .timeout(const Duration(seconds: 10), onTimeout: () => bloc.state);
    }
    if (settled(state) || state is LocationInitial) return;
    try {
      await bloc.permissionQuestion.timeout(const Duration(seconds: 60));
    } on TimeoutException catch (_) {}
  }

  static Future<bool> _explainExactAlarms(BuildContext context) async {
    final l10n = context.l10n;
    final result = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            icon: Icon(Icons.alarm_on_rounded, color: AppColors.secondaryGold),
            title: Text(l10n.exact_alarm_prompt_title),
            content: Text(l10n.exact_alarm_prompt_body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                ),
                child: Text(l10n.later),
              ),
              FilledButton(
                style: dialogActionStyle(),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l10n.open_settings),
              ),
            ],
          ),
    );
    return result ?? false;
  }
}
