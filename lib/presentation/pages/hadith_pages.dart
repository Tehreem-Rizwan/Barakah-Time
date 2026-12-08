import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/hadith_books.dart';
import '../../core/localization/app_localizations.dart';
import '../../data/repositories/hadith_repository.dart';
import '../../injection_container.dart';
import '../blocs/quran_bloc.dart';
import '../widgets/widgets.dart';
import 'quran_page.dart' show NumberBadge;

/// Translation language for hadith: Urdu when the Quran translation is
/// Urdu (the default), otherwise English.
String _preferredLanguage(BuildContext context) {
  try {
    return context.read<QuranBloc>().translationLanguage == 'ur' ? 'ur' : 'en';
  } catch (_) {
    return 'ur';
  }
}

/// Name of [book] in the reader's language.
String _bookName(HadithBook book, String lang) =>
    lang == 'ur' ? book.urduName : book.englishName;

/// The hadith collections (Sihah Sitta, Muwatta, forty-hadith books).
class HadithBooksPage extends StatelessWidget {
  const HadithBooksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lang = _preferredLanguage(context);
    final theme = Theme.of(context);
    return AppScaffold(
      title: l10n.translate('hadith_title'),
      body: ListView.separated(
        padding: AppSpacing.only(start: 20, end: 20, top: 8, bottom: 32),
        itemCount: kHadithBooks.length + 1,
        separatorBuilder: (_, _) => SizedBox(height: AppSpacing.vSm),
        itemBuilder: (context, i) {
          if (i == 0) {
            return Text(
              l10n.translate('hadith_intro'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            );
          }
          final book = kHadithBooks[i - 1];
          return AppCard(
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HadithChaptersPage(book: book),
                  ),
                ),
            child: Row(
              children: [
                NumberBadge(i, size: 38.r),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _bookName(book, lang),
                        style: theme.textTheme.titleMedium,
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        l10n
                            .translate('hadith_book_meta')
                            .replaceAll('{chapters}', '${book.sections.length}')
                            .replaceAll('{hadiths}', '${book.hadithCount}'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (lang == 'ur' && !book.hasUrdu)
                        Text(
                          l10n.translate('hadith_english_only'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.secondaryGold,
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Chapters of one collection, filterable by name or number.
class HadithChaptersPage extends StatefulWidget {
  const HadithChaptersPage({super.key, required this.book});

  final HadithBook book;

  @override
  State<HadithChaptersPage> createState() => _HadithChaptersPageState();
}

class _HadithChaptersPageState extends State<HadithChaptersPage> {
  String _query = '';

  List<HadithSection> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.book.sections;
    return [
      for (final s in widget.book.sections)
        if ('${s.number}' == q || s.name.toLowerCase().contains(q)) s,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final lang = _preferredLanguage(context);
    final sections = _filtered;
    return AppScaffold(
      title: _bookName(widget.book, lang),
      body: Column(
        children: [
          Padding(
            padding: AppSpacing.only(start: 20, end: 20, top: 8, bottom: 8),
            child: AppSearchField(
              hint: l10n.translate('hadith_search_chapters'),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child:
                sections.isEmpty
                    ? StateView.empty(
                      icon: Icons.search_off_rounded,
                      message: l10n.translate('hadith_no_chapters'),
                    )
                    : ListView.separated(
                      padding: AppSpacing.only(
                        start: 20,
                        end: 20,
                        top: 4,
                        bottom: 32,
                      ),
                      itemCount: sections.length,
                      separatorBuilder:
                          (_, _) => SizedBox(height: AppSpacing.vSm),
                      itemBuilder: (context, i) {
                        final s = sections[i];
                        return AppCard(
                          onTap:
                              () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => HadithChapterPage(
                                        book: widget.book,
                                        section: s,
                                      ),
                                ),
                              ),
                          child: Row(
                            children: [
                              NumberBadge(s.number, size: 34.r),
                              SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.name,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      l10n
                                          .translate('hadith_count')
                                          .replaceAll('{n}', '${s.count}'),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: AppColors.textSecondary,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}

/// The hadiths of one chapter: Arabic, translation and grades.
class HadithChapterPage extends StatefulWidget {
  const HadithChapterPage({
    super.key,
    required this.book,
    required this.section,
  });

  final HadithBook book;
  final HadithSection section;

  @override
  State<HadithChapterPage> createState() => _HadithChapterPageState();
}

class _HadithChapterPageState extends State<HadithChapterPage> {
  late Future<List<Hadith>> _hadiths;
  late String _lang;

  @override
  void initState() {
    super.initState();
    _lang = _preferredLanguage(context);
    _load();
  }

  void _load() {
    _hadiths = sl<HadithRepository>().section(
      widget.book,
      widget.section.number,
      _lang,
    );
  }

  bool get _urdu => HadithRepository.languageFor(widget.book, _lang) == 'urd';

  String _reference(Hadith h) =>
      '${_bookName(widget.book, _lang)} · ${h.numberLabel}';

  void _share(Hadith h) {
    final b = StringBuffer('📜 ${_reference(h)}\n\n');
    if (h.arabic.isNotEmpty) b.write('${h.arabic}\n\n');
    if (h.translation.isNotEmpty) b.write('${h.translation}\n\n');
    b.write('${context.l10n.shared_from_app} ✨');
    Share.share(b.toString());
  }

  void _copy(Hadith h) {
    Clipboard.setData(
      ClipboardData(
        text: '${_reference(h)}\n\n${h.arabic}\n\n${h.translation}'.trim(),
      ),
    );
    showAppSnackBar(
      context,
      context.l10n.translate('hadith_copied'),
      type: SnackType.success,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: widget.section.name,
      body: FutureBuilder<List<Hadith>>(
        future: _hadiths,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return SkeletonList(
              itemCount: 4,
              itemHeight: 180.h,
              showLeading: false,
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return StateView.error(
              icon: Icons.cloud_off_rounded,
              message: l10n.translate('hadith_load_error'),
              onRetry: () => setState(_load),
            );
          }
          final hadiths = snapshot.data!;
          return ListView.separated(
            padding: AppSpacing.only(start: 20, end: 20, top: 8, bottom: 40),
            itemCount: hadiths.length,
            separatorBuilder: (_, _) => SizedBox(height: AppSpacing.vMd),
            itemBuilder: (context, i) => _card(context, hadiths[i]),
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, Hadith h) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  // Number 0 is a book's introduction text, not a hadith.
                  h.number == 0
                      ? widget.section.name
                      : '${l10n.translate('hadith_number')} ${h.numberLabel}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.secondaryGold,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.translate('hadith_copy'),
                onPressed: () => _copy(h),
                icon: Icon(
                  Icons.copy_rounded,
                  size: 20.sp,
                  color: AppColors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: l10n.share,
                onPressed: () => _share(h),
                icon: Icon(
                  Icons.share_outlined,
                  size: 20.sp,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          if (h.grades.isNotEmpty) ...[
            Wrap(
              spacing: 6.w,
              runSpacing: 4.h,
              children: [
                for (final g in h.grades.take(3))
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 3.h,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: AppColors.secondaryGold.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      g,
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
            SizedBox(height: AppSpacing.vSm),
          ],
          if (h.arabic.isNotEmpty)
            ArabicText(h.arabic, fontSize: 19.sp, height: 2.0),
          if (h.arabic.isNotEmpty && h.translation.isNotEmpty)
            SizedBox(height: AppSpacing.vMd),
          if (h.translation.isNotEmpty)
            TranslationText(
              h.translation,
              isLtr: !_urdu,
              style: TextStyle(
                fontSize: 15.sp,
                height: _urdu ? 2.0 : 1.6,
                color: AppColors.textMain,
              ),
            ),
        ],
      ),
    );
  }
}
