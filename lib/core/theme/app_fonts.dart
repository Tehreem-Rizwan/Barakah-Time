import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Central font switchboard.
///
/// Set [useGoogleFonts] to `false` in widget tests (together with
/// `GoogleFonts.config.allowRuntimeFetching = false`) so no network fetch is
/// attempted; the platform default font is used instead.
abstract final class AppFonts {
  static bool useGoogleFonts = true;

  /// Whether [locale] needs an Arabic-script UI font.
  static bool isArabicScript(Locale locale) =>
      const {'ar', 'fa', 'ur'}.contains(locale.languageCode);

  /// Latin UI font (Outfit).
  static TextStyle outfit([TextStyle? style]) =>
      useGoogleFonts
          ? GoogleFonts.outfit(textStyle: style)
          : (style ?? const TextStyle());

  /// Quranic / Arabic display font (Amiri).
  static TextStyle amiri([TextStyle? style]) =>
      useGoogleFonts
          ? GoogleFonts.amiri(textStyle: style)
          : (style ?? const TextStyle());

  /// The bundled IndoPak Quran font (DigitalKhatt, SIL OFL 1.1).
  static const indoPakFamily = 'DigitalKhattIndoPak';

  /// Settings value of the IndoPak font (`SettingsPrefs.indoPakFont`).
  static const indoPakFont = 'indoPak';

  /// Characters the IndoPak font draws (its cmap, minus spaces/joiners
  /// handled below). Text with anything else uses Amiri instead, so no
  /// glyph is missing (e.g. Uthmani-only marks like U+06E1).
  static final Set<int> _indoPakChars = {
    0x0614,
    0x0615,
    0x0617,
    for (var c = 0x0621; c <= 0x063A; c++) c,
    for (var c = 0x0640; c <= 0x0657; c++) c,
    for (var c = 0x0660; c <= 0x0671; c++) c,
    0x06D6,
    0x06D8,
    0x06D9,
    0x06DA,
    0x06DB,
    0x06DC,
    0x06DD,
    0x06DE,
    0x06DF,
    0x06E2,
    0x06E6,
    0x06E8,
    0x06E9,
    0x06ED,
    0x089C,
    0x08D5,
    0x08D6,
    0x08D7,
    0x08D9,
    0x08DB,
    0x08DD,
    0x08DE,
    0x08DF,
    0x08E2,
    0x08F0,
    0x08F1,
    0x08F2,
  };

  /// Whether the IndoPak font can draw all of [text].
  static bool indoPakCovers(String text) {
    for (final c in text.runes) {
      if (c <= 0x20 ||
          c == 0xA0 ||
          c == 0x034F ||
          (c >= 0x200B && c <= 0x200F)) {
        continue;
      }
      if (!_indoPakChars.contains(c)) return false;
    }
    return true;
  }

  /// Quran / Arabic text in the font the user chose (see
  /// `SettingsPrefs.quranFonts`). Unknown values use Amiri.
  static TextStyle quran(String font, [TextStyle? style]) {
    if (font == indoPakFont) {
      // Bundled, so used in tests too. Ayah-end ornaments (﴿﴾) and Latin
      // aren't in it and fall back to Amiri.
      final fallback = useGoogleFonts ? GoogleFonts.amiri().fontFamily : null;
      return (style ?? const TextStyle()).copyWith(
        fontFamily: indoPakFamily,
        fontFamilyFallback: [if (fallback != null) fallback],
      );
    }
    if (!useGoogleFonts) return style ?? const TextStyle();
    return switch (font) {
      'amiriQuran' => GoogleFonts.amiriQuran(textStyle: style),
      'scheherazadeNew' => GoogleFonts.scheherazadeNew(textStyle: style),
      'notoNaskhArabic' => GoogleFonts.notoNaskhArabic(textStyle: style),
      _ => GoogleFonts.amiri(textStyle: style),
    };
  }

  /// Display names for the Quran font picker (font names aren't translated).
  static const quranFontNames = {
    'indoPak': 'IndoPak',
    'amiri': 'Amiri',
    'amiriQuran': 'Amiri Quran',
    'scheherazadeNew': 'Scheherazade',
    'notoNaskhArabic': 'Noto Naskh',
  };

  /// Applies the locale-appropriate UI font family to [base].
  ///
  /// - ar / fa → Noto Naskh Arabic (Latin falls back to Outfit)
  /// - ur → Noto Nastaliq Urdu (Latin falls back to Outfit)
  /// - everything else → Outfit
  static TextTheme textTheme(TextTheme base, Locale locale) {
    if (!useGoogleFonts) return base;
    final latinFamily = GoogleFonts.outfit().fontFamily;
    final fallback = latinFamily == null ? null : <String>[latinFamily];
    switch (locale.languageCode) {
      case 'ar':
      case 'fa':
        return GoogleFonts.notoNaskhArabicTextTheme(
          base,
        ).apply(fontFamilyFallback: fallback);
      case 'ur':
        return GoogleFonts.notoNastaliqUrduTextTheme(
          base,
        ).apply(fontFamilyFallback: fallback);
      default:
        return GoogleFonts.outfitTextTheme(base);
    }
  }
}
