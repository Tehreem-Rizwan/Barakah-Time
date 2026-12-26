import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/namaz_guide.dart';
import '../../core/localization/app_localizations.dart';
import '../../data/datasources/local/quran_bundle.dart';
import '../../injection_container.dart';
import '../widgets/widgets.dart';

/// The words of namaz in order (Hanafi), each with its translation.
class NamazPage extends StatefulWidget {
  const NamazPage({super.key, this.bundle, this.loadTexts, this.prefs});

  /// Where the chosen translation language is kept. Defaults to the app's.
  final SharedPreferences? prefs;

  /// Prefs key of the chosen translation language.
  static const langKey = 'namaz_translation_lang';

  /// Translation shown the first time, whatever the app language.
  static const defaultLang = 'ur';

  /// Translation languages to pick from, with their own names.
  static const langNames = guideLangNames;

  /// Source of the Quran parts. Defaults to the app's bundled Quran.
  final QuranBundle? bundle;

  /// Replaces loading from [bundle] (tests).
  @visibleForTesting
  final Future<NamazQuranTexts> Function(String lang)? loadTexts;

  /// Bundled Quran translation per translation language.
  static const translationEditions = {
    'en': 'en.sahih',
    'ur': 'ur.jalandhry',
    'fa': 'fa.fooladvand',
    'tr': 'tr.vakfi',
  };

  @override
  State<NamazPage> createState() => _NamazPageState();
}

/// The 6236 ayahs in Arabic and in the translation for the app language.
typedef NamazQuranTexts = ({List<String>? arabic, List<String>? translation});

class _NamazPageState extends State<NamazPage> {
  Future<NamazQuranTexts>? _texts;
  String? _lang;

  /// Steps whose details are open (indexes into [kNamazSteps]).
  final _open = <int>{};

  QuranBundle get _bundle =>
      widget.bundle ??
      (sl.isRegistered<QuranBundle>() ? sl<QuranBundle>() : QuranBundle());

  SharedPreferences? get _prefs =>
      widget.prefs ??
      (sl.isRegistered<SharedPreferences>() ? sl<SharedPreferences>() : null);

  @override
  void initState() {
    super.initState();
    final saved = _prefs?.getString(NamazPage.langKey);
    _select(
      NamazPage.langNames.containsKey(saved) ? saved! : NamazPage.defaultLang,
    );
  }

  void _select(String lang) {
    _lang = lang;
    _texts = widget.loadTexts?.call(lang) ?? _load(lang);
  }

  void _choose(String lang) {
    if (lang == _lang) return;
    _prefs?.setString(NamazPage.langKey, lang);
    setState(() => _select(lang));
  }

  Future<NamazQuranTexts> _load(String lang) async {
    final edition = NamazPage.translationEditions[lang];
    final results = await Future.wait([
      _bundle.texts(QuranBundle.arabicEdition),
      if (edition != null) _bundle.texts(edition),
    ]);
    return (
      arabic: results.first,
      translation: results.length > 1 ? results[1] : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.translate('namaz_title'),
      body: FutureBuilder<NamazQuranTexts>(
        future: _texts,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final texts = snapshot.data ?? (arabic: null, translation: null);
          return ListView.separated(
            padding: AppSpacing.page,
            itemCount: kNamazSteps.length + 1,
            separatorBuilder: (_, _) => SizedBox(height: AppSpacing.vMd),
            itemBuilder:
                (context, i) =>
                    i == 0
                        ? GuideLangPicker(selected: _lang!, onSelected: _choose)
                        : _StepCard(
                          number: i,
                          step: kNamazSteps[i - 1],
                          lang: _lang!,
                          texts: texts,
                          expanded: _open.contains(i - 1),
                          onToggle:
                              () => setState(() {
                                if (!_open.remove(i - 1)) _open.add(i - 1);
                              }),
                        ),
          );
        },
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.step,
    required this.lang,
    required this.texts,
    required this.expanded,
    required this.onToggle,
  });

  final int number;
  final NamazStep step;
  final String lang;
  final NamazQuranTexts texts;

  /// Whether the details (how to, Arabic, translation) are shown.
  final bool expanded;
  final VoidCallback onToggle;

  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

  static String _arabicNumber(int n) =>
      '$n'.split('').map((d) => _arabicDigits[int.parse(d)]).join();

  /// Arabic of the step: its own words, or the ayahs with end markers.
  String? get _arabic {
    if (!step.isQuran) return step.arabic;
    final all = texts.arabic;
    if (all == null) return null;
    return step.ayahs
        .map((n) {
          final inSurah = QuranBundle.locate(n).$2;
          return '${all[n - 1]} ﴿${_arabicNumber(inSurah)}﴾';
        })
        .join(' ');
  }

  /// Translation of the step in [lang], or null (Arabic, or unavailable).
  String? get _translation {
    if (!step.isQuran) return step.meanings[lang];
    final all = texts.translation;
    if (all == null) return null;
    final parts = <String>[
      // Al-Ikhlas's first ayah starts with the bismillah in the Arabic
      // text, but its translation doesn't include it.
      if (step.ayahs.first != kBismillahAyah &&
          QuranBundle.locate(step.ayahs.first).$2 == 1)
        all[kBismillahAyah - 1],
      for (final n in step.ayahs) '${all[n - 1]} (${QuranBundle.locate(n).$2})',
    ];
    return parts.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final arabic = _arabic;
    final translation = _translation;
    final how = kNamazHow[step.key]?[lang];
    final ltr = const {'en', 'tr'}.contains(lang);
    final direction = ltr ? TextDirection.ltr : TextDirection.rtl;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            type: MaterialType.transparency,
            child: Semantics(
              button: true,
              expanded: expanded,
              child: InkWell(
                onTap: onToggle,
                borderRadius: AppRadius.lgAll,
                child: Padding(
                  padding: AppSpacing.card,
                  child: Row(
                    children: [
                      Container(
                        width: 28.r,
                        height: 28.r,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.glassFill,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$number',
                          style: text.labelMedium?.copyWith(
                            color: AppColors.secondaryGold,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            l10n.translate(step.key),
                            style: text.titleMedium?.copyWith(
                              color: AppColors.secondaryGold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.expand_more_rounded,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child:
                !expanded
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.vLg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (how != null)
                            Directionality(
                              textDirection: direction,
                              child: GuideInfoBox(
                                icon: Icons.directions_walk_rounded,
                                label: kNamazHowLabel[lang] ?? '',
                                lines: how.split('\n'),
                              ),
                            ),
                          if (arabic != null) ...[
                            SizedBox(height: AppSpacing.vMd),
                            ArabicText(
                              arabic,
                              fontSize: 22.sp,
                              textAlign: TextAlign.center,
                            ),
                          ],
                          if (translation != null) ...[
                            SizedBox(height: AppSpacing.vSm),
                            TranslationText(translation, isLtr: ltr),
                          ],
                        ],
                      ),
                    ),
          ),
        ],
      ),
    );
  }
}
