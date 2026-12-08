import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/localization/app_localizations.dart';
import '../../data/datasources/local/quran_bundle.dart';
import '../../data/repositories/quran_repository.dart';
import '../../data/repositories/quran_search.dart';
import '../../domain/entities/surah.dart';
import '../../injection_container.dart';
import '../blocs/quran_bloc.dart';
import '../widgets/widgets.dart';
import 'surah_detail_page.dart';

/// Search the whole Quran (Arabic, the reader's translation, Urdu and
/// English), offline.
class QuranSearchPage extends StatefulWidget {
  const QuranSearchPage({super.key});

  @override
  State<QuranSearchPage> createState() => _QuranSearchPageState();
}

class _QuranSearchPageState extends State<QuranSearchPage> {
  Timer? _debounce;
  String _query = '';
  Future<List<QuranSearchHit>>? _results;
  late final Future<List<Surah>> _surahs = sl<QuranRepository>().getSurahs();

  /// Arabic, the current translation (when it ships with the app), Urdu
  /// and English.
  List<String> get _editions {
    String? current;
    try {
      current = context.read<QuranBloc>().translationEdition;
    } catch (_) {}
    return {
      QuranBundle.arabicEdition,
      if (current != null && QuranBundle.editions.contains(current)) current,
      'ur.jalandhry',
      'en.sahih',
    }.toList();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _results =
            _query.length < QuranSearch.minQueryLength
                ? null
                : sl<QuranSearch>().search(_query, _editions);
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.translate('quran_search'),
      body: Column(
        children: [
          Padding(
            padding: AppSpacing.only(start: 20, end: 20, top: 8, bottom: 8),
            child: AppSearchField(
              hint: l10n.translate('quran_search_hint'),
              autofocus: true,
              onChanged: _onChanged,
            ),
          ),
          Expanded(
            child:
                _results == null
                    ? StateView.empty(
                      icon: Icons.manage_search_rounded,
                      message: l10n.translate('quran_search_intro'),
                    )
                    : FutureBuilder<List<QuranSearchHit>>(
                      future: _results,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const StateView.loading();
                        }
                        final hits = snapshot.data ?? const [];
                        if (hits.isEmpty) {
                          return StateView.empty(
                            icon: Icons.search_off_rounded,
                            message: l10n.translate('quran_search_none'),
                          );
                        }
                        return FutureBuilder<List<Surah>>(
                          future: _surahs,
                          builder:
                              (context, surahs) =>
                                  _list(context, hits, surahs.data),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    List<QuranSearchHit> hits,
    List<Surah>? surahs,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final capped = hits.length >= QuranSearch.maxResults;
    return ListView.separated(
      padding: AppSpacing.only(start: 20, end: 20, top: 4, bottom: 32),
      itemCount: hits.length + 1,
      separatorBuilder: (_, _) => SizedBox(height: AppSpacing.vSm),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Text(
            (capped
                    ? l10n.translate('quran_search_count_capped')
                    : hits.length == 1
                    ? l10n.translate('quran_search_count_one')
                    : l10n.translate('quran_search_count'))
                .replaceAll('{n}', '${hits.length}'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          );
        }
        final hit = hits[i - 1];
        final surah =
            surahs != null && surahs.length >= hit.surah
                ? surahs[hit.surah - 1]
                : null;
        final isArabic = hit.edition == QuranBundle.arabicEdition;
        final lang = translationLanguageOf(hit.edition);
        return AppCard(
          onTap:
              surah == null
                  ? null
                  : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => SurahDetailPage(
                            surah: surah,
                            initialAyah: hit.ayahInSurah,
                          ),
                    ),
                  ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${surah?.englishName ?? hit.surah} · ${l10n.ayah} '
                '${hit.ayahInSurah}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: AppColors.secondaryGold,
                ),
              ),
              SizedBox(height: 6.h),
              isArabic
                  ? ArabicText(
                    hit.text,
                    fontSize: 20.sp,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  )
                  : TranslationText(
                    hit.text,
                    isLtr: isLtrLanguage(lang),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
            ],
          ),
        );
      },
    );
  }
}
