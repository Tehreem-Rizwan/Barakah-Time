import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences keys for app settings, and their mapping to the
/// Firestore document `users/{uid}/settings/app`.
class SettingsPrefs {
  SettingsPrefs._();

  static const method = 'calculation_method';
  static const fontSize = 'quran_font_size';
  static const useAuto = 'use_auto_location';
  static const manualLocation = 'manual_location';
  static const manualLat = 'manual_latitude';
  static const manualLng = 'manual_longitude';
  static const language = 'language_code';
  static const notifications = 'notifications_enabled';
  static const madhab = 'asr_madhab';
  static const adhanSound = 'adhan_sound_enabled';
  static const prayerOffsets = 'prayer_offsets';
  static const themeMode = 'theme_mode';

  /// Allowed [themeMode] values.
  static const themeModes = ['system', 'light', 'dark'];

  static const quranMode = 'quran_reading_mode';

  static const audioSpeed = 'quran_audio_speed';

  static const quranFont = 'quran_font';

  /// IndoPak script and font (bundled), as in South Asian mushafs.
  static const indoPakFont = 'indoPak';

  /// Font used until the user picks one.
  static const defaultQuranFont = indoPakFont;

  /// Quran fonts: IndoPak (bundled with its own text) and the Uthmani
  /// fonts (free Google Fonts, downloaded on first use).
  static const quranFonts = [
    indoPakFont,
    'amiri',
    'amiriQuran',
    'scheherazadeNew',
    'notoNaskhArabic',
  ];

  /// Optional reminders (off by default): night recitations an hour after
  /// Isha, and Surah Al-Kahf on Friday morning.
  static const nightReminder = 'night_recitation_reminder';

  /// The saved Quran font, or [defaultQuranFont].
  static String quranFontOf(SharedPreferences prefs) {
    final font = prefs.getString(quranFont);
    return quranFonts.contains(font) ? font! : defaultQuranFont;
  }

  static const kahfReminder = 'kahf_friday_reminder';

  /// Daily inspiration (on by default): ayah of the day in the morning, a
  /// name of Allah at midday, a dua in the evening.
  static const dailyReminder = 'daily_inspiration_reminder';

  /// Playback speeds offered for recitation and translation audio. Capped
  /// at 2x: faster than that, tajweed (lengthening, pauses) is lost.
  static const audioSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  /// [raw] if it is one of [audioSpeeds], otherwise null.
  static double? validSpeed(Object? raw) {
    if (raw is! num) return null;
    final v = raw.toDouble();
    for (final s in audioSpeeds) {
      if ((s - v).abs() < 1e-6) return s;
    }
    return null;
  }

  /// Allowed [quranMode] values: ayah cards with translation, or Arabic
  /// only laid out in mushaf pages.
  static const quranModes = ['translation', 'mushaf'];

  /// Prayers whose time the user can shift.
  static const offsetPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

  /// Largest shift either way, in minutes.
  static const maxOffset = 30;

  /// Validated offsets from a decoded JSON/cloud map: known prayers only,
  /// clamped to ±[maxOffset], zeros dropped.
  static Map<String, int> cleanOffsets(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, int>{};
    for (final p in offsetPrayers) {
      final v = raw[p];
      if (v is num) {
        final m = v.round().clamp(-maxOffset, maxOffset);
        if (m != 0) out[p] = m;
      }
    }
    return out;
  }

  static Map<String, int> readOffsets(SharedPreferences prefs) {
    final s = prefs.getString(prayerOffsets);
    if (s == null || s.isEmpty) return const {};
    try {
      return cleanOffsets(jsonDecode(s));
    } catch (_) {
      return const {};
    }
  }

  /// Cloud payload from the persisted settings. Only keys that have been
  /// saved are included (unset values keep their device defaults).
  /// `updatedAt` is added by the sync service.
  static Map<String, dynamic> toCloud(SharedPreferences prefs) {
    final map = <String, dynamic>{};
    void put(String field, Object? value) {
      if (value != null) map[field] = value;
    }

    put('calculationMethod', prefs.getString(method));
    put('asrMadhab', prefs.getString(madhab));
    put('useAutoLocation', prefs.getBool(useAuto));
    put('manualLocation', prefs.getString(manualLocation));
    put('manualLatitude', prefs.getDouble(manualLat));
    put('manualLongitude', prefs.getDouble(manualLng));
    put('languageCode', prefs.getString(language));
    put('quranFontSize', prefs.getDouble(fontSize));
    put('notificationsEnabled', prefs.getBool(notifications));
    put('adhanSoundEnabled', prefs.getBool(adhanSound));
    put('themeMode', prefs.getString(themeMode));
    put('quranMode', prefs.getString(quranMode));
    put('audioSpeed', prefs.getDouble(audioSpeed));
    put('quranFont', prefs.getString(quranFont));
    put('nightReminder', prefs.getBool(nightReminder));
    put('kahfReminder', prefs.getBool(kahfReminder));
    put('dailyReminder', prefs.getBool(dailyReminder));
    if (prefs.getString(prayerOffsets) != null) {
      map['prayerOffsets'] = readOffsets(prefs);
    }
    return map;
  }

  /// Writes cloud settings into prefs. Unknown/invalid values are ignored.
  ///
  /// `notificationsEnabled` is NOT applied: notification permission is per
  /// device, so a new device must opt in itself.
  static Future<void> applyCloud(
    SharedPreferences prefs,
    Map<String, dynamic> data,
  ) async {
    Future<void> str(String field, String key) async {
      final v = data[field];
      if (v is String && v.isNotEmpty) await prefs.setString(key, v);
    }

    Future<void> dbl(String field, String key) async {
      final v = data[field];
      if (v is num) await prefs.setDouble(key, v.toDouble());
    }

    Future<void> boolean(String field, String key) async {
      final v = data[field];
      if (v is bool) await prefs.setBool(key, v);
    }

    await str('calculationMethod', method);
    final m = data['asrMadhab'];
    if (m == 'shafi' || m == 'hanafi')
      await prefs.setString(madhab, m as String);
    await boolean('useAutoLocation', useAuto);
    await str('manualLocation', manualLocation);
    await dbl('manualLatitude', manualLat);
    await dbl('manualLongitude', manualLng);
    await str('languageCode', language);
    await dbl('quranFontSize', fontSize);
    await boolean('adhanSoundEnabled', adhanSound);
    final t = data['themeMode'];
    if (t is String && themeModes.contains(t)) {
      await prefs.setString(themeMode, t);
    }
    final q = data['quranMode'];
    if (q is String && quranModes.contains(q)) {
      await prefs.setString(quranMode, q);
    }
    final speed = validSpeed(data['audioSpeed']);
    if (speed != null) await prefs.setDouble(audioSpeed, speed);
    final font = data['quranFont'];
    if (font is String && quranFonts.contains(font)) {
      await prefs.setString(quranFont, font);
    }
    await boolean('nightReminder', nightReminder);
    await boolean('kahfReminder', kahfReminder);
    await boolean('dailyReminder', dailyReminder);
    if (data['prayerOffsets'] is Map) {
      await prefs.setString(
        prayerOffsets,
        jsonEncode(cleanOffsets(data['prayerOffsets'])),
      );
    }
  }
}
