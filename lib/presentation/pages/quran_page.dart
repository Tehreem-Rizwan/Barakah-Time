import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/utils/arabic_text.dart' as arabic_utils;
import '../../domain/entities/surah.dart';
import '../../data/repositories/quran_repository.dart';
import '../blocs/quran_bloc.dart';
import '../widgets/widgets.dart';
import '../../core/constants/quran_meta.dart';
import '../../core/utils/quran_marks.dart';
import 'quran_search_page.dart';
import 'khatam_section.dart';
import 'surah_detail_page.dart';
import '../../data/repositories/khatam_repository.dart' show resumePosition;

/// Filters [surahs] by Arabic name, English name, English meaning or number.
List<Surah> filterSurahs(List<Surah> surahs, String rawQuery) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) return surahs;
  final latin = _latinKey(query);
  final arabic = arabic_utils.ArabicText.normalize(query);
  return surahs.where((s) {
    if ('${s.number}' == query) return true;
    if (latin.isNotEmpty &&
        (_latinKey(s.englishName).contains(latin) ||
            _latinKey(s.englishNameTranslation).contains(latin))) {
      return true;
    }
    return arabic.isNotEmpty &&
        arabic_utils.ArabicText.normalize(s.name).contains(arabic);
  }).toList();
}

String _latinKey(String s) =>
    s.toLowerCase().replaceAll(RegExp(r"[\-'’`ʿʾ\s]"), '');

class QuranPage extends StatefulWidget {
  const QuranPage({super.key});

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  String _query = '';

  /// Surahs list, or the 30 paras.
  bool _paras = false;
  QuranLastRead? _lastRead;

  @override
  void initState() {
    super.initState();
    _lastRead = QuranLastRead.load();
  }

  Future<void> _refresh() async {
    final bloc = context.read<QuranBloc>();
    bloc.add(LoadSurahs(forceRefresh: true));
    await bloc.stream
        .firstWhere((s) => s is QuranLoaded || s is QuranError)
        .timeout(const Duration(seconds: 30), onTimeout: () => bloc.state);
  }

  Future<void> _open(Surah surah, {int? ayah}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SurahDetailPage(surah: surah, initialAyah: ayah),
      ),
    );
    _refreshLastRead();
  }

  void _refreshLastRead() {
    if (mounted) setState(() => _lastRead = QuranLastRead.load());
  }

  /// Translation languages offered, by their own names.
  static const Map<String, String> _translationLanguages = {
    'ur': 'اردو',
    'en': 'English',
    'ar': 'العربية',
    'fa': 'فارسی',
    'tr': 'Türkçe',
  };

  Future<void> _pickTranslationLanguage(BuildContext context) async {
    final l10n = context.l10n;
    final bloc = context.read<QuranBloc>();
    final chosen = bloc.chosenTranslationLanguage;
    final result = await showModalBottomSheet<String>(
      context: context,
      // Let the sheet grow to fit all six options, and scroll on small
      // screens or with large text.
      isScrollControlled: true,
      useSafeArea: true,
      builder:
          (sheet) => SafeArea(
            child: RadioGroup<String>(
              // '' is "Same as app language"; nothing chosen yet is Urdu.
              groupValue: switch (chosen) {
                null => QuranBloc.defaultTranslationLanguage,
                QuranBloc.sameAsApp => '',
                final code => code,
              },
              onChanged: (v) => Navigator.of(sheet).pop(v),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Text(
                        l10n.translate('quran_translation_language'),
                        style: Theme.of(sheet).textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        l10n.translate('quran_translation_audio_note'),
                      ),
                    ),
                    RadioListTile<String>(
                      value: '',
                      title: Text(
                        l10n.translate('quran_translation_same_as_app'),
                      ),
                    ),
                    for (final e in _translationLanguages.entries)
                      RadioListTile<String>(value: e.key, title: Text(e.value)),
                    ..._translatorTiles(sheet, bloc),
                    SizedBox(height: 8.h),
                  ],
                ),
              ),
            ),
          ),
    );
    if (result == null) return;
    if (result.startsWith(_translatorPrefix)) {
      bloc.add(
        SetTranslationEdition(result.substring(_translatorPrefix.length)),
      );
      return;
    }
    bloc.add(SetTranslationLanguage(result.isEmpty ? null : result));
  }

  static const _translatorPrefix = 'edition:';

  /// Translators of the current translation language (Urdu, English), as
  /// a second list in the sheet. Picking one pops `edition:<id>`.
  List<Widget> _translatorTiles(BuildContext sheet, QuranBloc bloc) {
    final options = QuranRepository.translators[bloc.translationLanguage];
    if (options == null || options.length < 2) return const [];
    final current = bloc.translationEdition;
    return [
      const Divider(),
      ListTile(
        title: Text(
          sheet.l10n.translate('quran_translator'),
          style: Theme.of(sheet).textTheme.titleMedium,
        ),
        subtitle: Text(sheet.l10n.translate('quran_translator_note')),
      ),
      for (final (id, name) in options)
        ListTile(
          leading: Icon(
            id == current
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: id == current ? Theme.of(sheet).colorScheme.primary : null,
          ),
          title: Text(name),
          onTap: () => Navigator.of(sheet).pop('$_translatorPrefix$id'),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.quran,
      actions: [
        IconButton(
          tooltip: l10n.translate('quran_search'),
          icon: const Icon(Icons.manage_search_rounded),
          onPressed:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const QuranSearchPage()),
              ),
        ),
        IconButton(
          tooltip: l10n.translate('quran_translation_language'),
          icon: const Icon(Icons.translate_rounded),
          onPressed: () => _pickTranslationLanguage(context),
        ),
      ],
      body: BlocConsumer<QuranBloc, QuranState>(
        listenWhen: (prev, curr) => curr is QuranLoaded && curr.refreshFailed,
        listener: (context, state) {
          showAppSnackBar(
            context,
            context.l10n.quran_load_error,
            type: SnackType.error,
          );
        },
        builder: (context, state) {
          if (state is QuranError) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: StateView.error(
                icon: Icons.cloud_off_rounded,
                message: l10n.quran_load_error,
                onRetry: () => context.read<QuranBloc>().add(LoadSurahs()),
              ),
            );
          }
          if (state is! QuranLoaded) {
            return const SkeletonList(itemCount: 8);
          }
          return Column(
            children: [
              Padding(
                padding: AppSpacing.only(start: 24, end: 24, top: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: false,
                        icon: const Icon(Icons.format_list_numbered_rounded),
                        label: Text(l10n.quran_surahs),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: const Icon(Icons.auto_stories_outlined),
                        label: Text(l10n.quran_paras),
                      ),
                    ],
                    selected: {_paras},
                    onSelectionChanged: (v) => setState(() => _paras = v.first),
                  ),
                ),
              ),
              Expanded(
                child:
                    _paras
                        ? _buildParas(context, state.surahs)
                        : _buildList(context, state.surahs),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildList(BuildContext context, List<Surah> surahs) {
    final l10n = context.l10n;
    final visible = filterSurahs(surahs, _query);
    final saved = _lastRead;
    // Read to the end of a surah: carry on with the next one.
    final lastRead =
        saved == null
            ? null
            : switch (resumePosition(saved.surah, saved.ayah)) {
              (final surah, final ayah) => QuranLastRead(surah, ayah),
            };
    Surah? lastSurah;
    if (lastRead != null && _query.isEmpty) {
      for (final s in surahs) {
        if (s.number == lastRead.surah) {
          lastSurah = s;
          break;
        }
      }
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: AppSpacing.only(start: 24, end: 24, top: 16, bottom: 8),
            sliver: SliverToBoxAdapter(
              child: AppSearchField(
                hint: l10n.search_surahs,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          ),
          if (lastSurah != null)
            SliverPadding(
              padding: AppSpacing.only(start: 24, end: 24, top: 8, bottom: 8),
              sliver: SliverToBoxAdapter(
                child: _ContinueReadingCard(
                  surah: lastSurah,
                  ayah: lastRead!.ayah,
                  onTap: () => _open(lastSurah!, ayah: lastRead.ayah),
                ),
              ),
            ),
          if (_query.isEmpty)
            SliverPadding(
              padding: AppSpacing.only(start: 24, end: 24, top: 8, bottom: 8),
              sliver: SliverToBoxAdapter(
                child: KhatamSection(
                  surahs: surahs,
                  onReturn: _refreshLastRead,
                ),
              ),
            ),
          if (visible.isEmpty)
            SliverToBoxAdapter(
              child: StateView.empty(
                icon: Icons.search_off_rounded,
                message: l10n.no_surahs_found,
              ),
            )
          else
            SliverPadding(
              padding: AppSpacing.only(start: 24, end: 24, top: 8, bottom: 24),
              sliver: SliverList.separated(
                itemCount: visible.length,
                separatorBuilder: (_, _) => SizedBox(height: AppSpacing.vMd),
                itemBuilder: (context, index) {
                  final surah = visible[index];
                  return _SurahTile(surah: surah, onTap: () => _open(surah));
                },
              ),
            ),
        ],
      ),
    );
  }
}

extension on _QuranPageState {
  /// The 30 paras, each opening the reader for the whole para.
  Widget _buildParas(BuildContext context, List<Surah> surahs) {
    final names = {for (final s in surahs) s.number: s.englishName};
    return ListView.separated(
      padding: AppSpacing.only(start: 24, end: 24, top: 16, bottom: 24),
      itemCount: 30,
      separatorBuilder: (_, _) => SizedBox(height: AppSpacing.vMd),
      itemBuilder: (context, i) {
        final juz = i + 1;
        final (surah, ayah) = kJuzStarts[i];
        return _ParaTile(
          juz: juz,
          start: '${names[surah] ?? surah} $ayah',
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SurahDetailPage.juz(juz: juz),
                ),
              ),
        );
      },
    );
  }
}

class _ParaTile extends StatelessWidget {
  const _ParaTile({
    required this.juz,
    required this.start,
    required this.onTap,
  });

  final int juz;

  /// Where the para starts, e.g. "Al-Baqarah 142".
  final String start;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return AppCard(
      onTap: onTap,
      padding: AppSpacing.tile,
      borderRadius: AppRadius.mdAll,
      semanticLabel: l10n.juzN(juz),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
        child: Row(
          children: [
            NumberBadge(juz),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.juzN(juz),
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: AppSpacing.vXs),
                  Text(
                    start,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: AppSpacing.sm),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 130.w),
              child: ArabicText(
                QuranMarks.juzNames[juz - 1],
                fontSize: 20.sp,
                height: 1.4,
                color: AppColors.secondaryGold,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _revelationLabel(BuildContext context, String type) {
  final t = type.toLowerCase();
  if (t.startsWith('mec') || t.startsWith('mak')) return context.l10n.meccan;
  if (t.startsWith('med')) return context.l10n.medinan;
  return type;
}

/// Circular surah/ayah number badge: gold text on a translucent gold fill
/// (never white on gold).
class NumberBadge extends StatelessWidget {
  const NumberBadge(this.number, {super.key, this.size});

  final int number;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final d = size ?? 40.r;
    return Container(
      width: d,
      height: d,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.secondaryGold.withValues(alpha: 0.12),
        border: Border.all(
          color: AppColors.secondaryGold.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(4.r),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$number',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.secondaryGold,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

class _SurahTile extends StatelessWidget {
  const _SurahTile({required this.surah, required this.onTap});

  final Surah surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return AppCard(
      onTap: onTap,
      padding: AppSpacing.tile,
      borderRadius: AppRadius.mdAll,
      semanticLabel: '${surah.number}. ${surah.englishName}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
        child: Row(
          children: [
            NumberBadge(surah.number),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surah.englishName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: AppSpacing.vXs),
                  Text(
                    '${surah.englishNameTranslation} • '
                    '${_revelationLabel(context, surah.revelationType)} • '
                    '${surah.numberOfAyahs} ${l10n.ayahs}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: AppSpacing.sm),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 110.w),
              child: ArabicText(
                surah.name,
                fontSize: 20.sp,
                height: 1.4,
                color: AppColors.secondaryGold,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueReadingCard extends StatelessWidget {
  const _ContinueReadingCard({
    required this.surah,
    required this.ayah,
    required this.onTap,
  });

  final Surah surah;
  final int ayah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return AppCard(
      onTap: onTap,
      blur: true,
      border: Border.all(color: AppColors.brass, width: 1.2),
      semanticLabel:
          '${l10n.continue_reading}: ${surah.englishName}, ${l10n.ayah} $ayah',
      child: Row(
        children: [
          Container(
            width: 44.r,
            height: 44.r,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.secondaryGold.withValues(alpha: 0.15),
            ),
            child: Icon(
              Icons.auto_stories_rounded,
              color: AppColors.secondaryGold,
              size: 22.sp,
            ),
          ),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.continue_reading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.secondaryGold,
                  ),
                ),
                SizedBox(height: AppSpacing.vXs),
                Text(
                  '${surah.englishName} • ${l10n.ayah} $ayah',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded, // mirrors automatically in RTL
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}
