import '../core/localization/app_localizations.dart';
import '../core/services/notification_service.dart';
import '../data/repositories/daily_ayah_repository.dart';
import 'pages/duas_page.dart' show kDuas, duaMeaning;
import 'pages/names_all_page.dart' show kNumberedNames, nameMeaning;

/// Three short daily notifications: the ayah of the day in the morning, a
/// name of Allah with its meaning at midday, and a dua in the evening.
/// Each day brings a new one of each.
abstract final class DailyInspiration {
  /// Local times (hour, minute): morning ayah, midday name, evening dua.
  static const ayahTime = (8, 30);
  static const nameTime = (13, 30);
  static const duaTime = (17, 30);

  /// Longest notification body; longer ayahs end with "…".
  static const maxBody = 220;

  static String _clip(String text) =>
      text.length <= maxBody ? text : '${text.substring(0, maxBody - 1)}…';

  /// Index of [day]'s item in a list of [count] (a new one every day).
  static int indexFor(DateTime day, int count) =>
      DateTime.utc(
        day.year,
        day.month,
        day.day,
      ).difference(DateTime.utc(2024)).inDays %
      count;

  /// Reminders for [days] days from [now] (today's past times are dropped
  /// by the scheduler). [ayahs] null (e.g. in tests) skips the ayah.
  static Future<List<ExtraReminder>> reminders({
    required DateTime now,
    required int days,
    required AppLocalizations l10n,
    required String translationLanguage,
    DailyAyahRepository? ayahs,
  }) async {
    final lang = l10n.locale.languageCode;
    final out = <ExtraReminder>[];
    DateTime at(DateTime day, (int, int) t) =>
        DateTime(day.year, day.month, day.day, t.$1, t.$2);
    for (var d = 0; d < days; d++) {
      final day = DateTime(now.year, now.month, now.day + d);

      final ayah = await ayahs?.forDay(
        day,
        translationLanguage: translationLanguage,
      );
      if (ayah != null) {
        final ref = ayah.surah.substring(ayah.surah.indexOf('['));
        out.add(
          ExtraReminder(
            time: at(day, ayahTime),
            title: l10n.translate('daily_ayah_notif_title'),
            body: '${_clip(ayah.translation)} $ref',
          ),
        );
      }

      final name = kNumberedNames[indexFor(day, kNumberedNames.length)];
      out.add(
        ExtraReminder(
          time: at(day, nameTime),
          title: l10n.translate('daily_name_notif_title'),
          body:
              '${name.arabic} · ${name.name}\n'
              '${nameMeaning(name, lang)}',
        ),
      );

      final dua = kDuas[indexFor(day, kDuas.length)];
      out.add(
        ExtraReminder(
          time: at(day, duaTime),
          title:
              '${l10n.translate('daily_dua_notif_title')}: '
              '${l10n.translate(dua['key']!)}',
          body: _clip('${dua['arabic']}\n${duaMeaning(dua, lang)}'),
        ),
      );
    }
    return out;
  }
}
