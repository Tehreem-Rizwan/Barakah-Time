import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/hajj_guide.dart';
import '../../core/localization/app_localizations.dart';
import '../../injection_container.dart';
import '../widgets/widgets.dart';
import 'namaz_page.dart';

/// Manasik-e-Hajj: the rites of Hajj Tamattu' (Hanafi) as a timeline of
/// points. Tapping a point shows what to do, how to do it and its dua,
/// in the chosen language (Urdu the first time).
class HajjGuidePage extends StatefulWidget {
  const HajjGuidePage({super.key, this.prefs});

  /// Where the chosen language is kept. Defaults to the app's.
  final SharedPreferences? prefs;

  @override
  State<HajjGuidePage> createState() => _HajjGuidePageState();
}

class _HajjGuidePageState extends State<HajjGuidePage> {
  late String _lang;

  /// Steps whose details are open (indexes into [kHajjSteps]).
  final _open = <int>{};

  SharedPreferences? get _prefs =>
      widget.prefs ??
      (sl.isRegistered<SharedPreferences>() ? sl<SharedPreferences>() : null);

  @override
  void initState() {
    super.initState();
    // Shares the language choice with the Namaz guide.
    final saved = _prefs?.getString(NamazPage.langKey);
    _lang = guideLangNames.containsKey(saved) ? saved! : NamazPage.defaultLang;
  }

  void _choose(String lang) {
    if (lang == _lang) return;
    _prefs?.setString(NamazPage.langKey, lang);
    setState(() => _lang = lang);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: context.l10n.hajj_guide,
      body: ListView.builder(
        padding: AppSpacing.page,
        itemCount: kHajjSteps.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.vLg),
              child: GuideLangPicker(selected: _lang, onSelected: _choose),
            );
          }
          final index = i - 1;
          return _TimelineStep(
            number: i,
            isLast: index == kHajjSteps.length - 1,
            step: kHajjSteps[index],
            lang: _lang,
            expanded: _open.contains(index),
            onToggle:
                () => setState(() {
                  if (!_open.remove(index)) _open.add(index);
                }),
          );
        },
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.number,
    required this.isLast,
    required this.step,
    required this.lang,
    required this.expanded,
    required this.onToggle,
  });

  final int number;
  final bool isLast;
  final HajjStep step;
  final String lang;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ltr = const {'en', 'tr'}.contains(lang);
    final what = step.what[lang];
    final how = step.how[lang];
    final meaning = step.meanings[lang];
    // The connector is positioned, so it follows the card's height as it
    // opens and closes (no intrinsic sizing).
    return Stack(
      children: [
        if (!isLast)
          PositionedDirectional(
            start: 16.r - 1,
            top: 32.r + AppSpacing.vXs,
            bottom: AppSpacing.vXs,
            child: Container(
              width: 2,
              color: AppColors.secondaryGold.withValues(alpha: 0.35),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32.r,
              height: 32.r,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.secondaryGold,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$number',
                style: text.labelLarge?.copyWith(
                  color: AppColors.onGold,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  bottom: isLast ? 0 : AppSpacing.vLg,
                ),
                child: AppCard(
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
                                  Expanded(
                                    child: Semantics(
                                      header: true,
                                      child: Text(
                                        context.l10n.translate(step.key),
                                        style: text.titleMedium?.copyWith(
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
                                  child: Directionality(
                                    textDirection:
                                        ltr
                                            ? TextDirection.ltr
                                            : TextDirection.rtl,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (what != null)
                                          GuideInfoBox(
                                            icon: Icons.flag_outlined,
                                            label: kHajjWhatLabel[lang] ?? '',
                                            lines: [what],
                                          ),
                                        if (how != null) ...[
                                          SizedBox(height: AppSpacing.vSm),
                                          GuideInfoBox(
                                            icon: Icons.directions_walk_rounded,
                                            label: kHajjHowLabel[lang] ?? '',
                                            lines: how,
                                          ),
                                        ],
                                        if (step.arabic != null) ...[
                                          SizedBox(height: AppSpacing.vMd),
                                          Text(
                                            kHajjDuaLabel[lang] ?? '',
                                            style: text.titleSmall?.copyWith(
                                              color: AppColors.secondaryGold,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SizedBox(height: AppSpacing.vSm),
                                          ArabicText(
                                            step.arabic!,
                                            fontSize: 20.sp,
                                            textAlign: TextAlign.center,
                                          ),
                                          if (meaning != null) ...[
                                            SizedBox(height: AppSpacing.vSm),
                                            TranslationText(
                                              meaning,
                                              isLtr: ltr,
                                            ),
                                          ],
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
