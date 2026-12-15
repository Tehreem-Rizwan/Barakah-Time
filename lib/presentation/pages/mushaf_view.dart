import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/audio_service.dart';
import '../../core/utils/arabic_text.dart' as arabic_utils;
import '../../core/utils/quran_marks.dart';
import '../../domain/entities/ayah.dart';
import '../../injection_container.dart';
import '../widgets/widgets.dart';

/// Arabic-Indic digits (١٢٣) for ayah markers.
String arabicDigits(int n) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((d) => digits[int.parse(d)]).join();
}

/// End-of-ayah marker, e.g. ﴿١٢﴾. U+FD3F / U+FD3E are not mirrored, so
/// in right-to-left text the "﴿" comes first to sit on the right. A no-break
/// space keeps the marker on the same line as the ayah's last word.
///
/// With [indoPak], the IndoPak mushaf marker instead: U+06DD followed by
/// the number, which the IndoPak font draws as a circle round the digits.
String ayahMarker(int numberInSurah, {bool indoPak = false}) =>
    indoPak
        ? ' ۝${arabicDigits(numberInSurah)}'
        : ' ﴿${arabicDigits(numberInSurah)}﴾';

/// One printed-mushaf page worth of a surah's ayahs.
class MushafPage {
  const MushafPage({
    required this.page,
    required this.juz,
    required this.start,
    required this.end,
  });

  /// Page number in the standard Madani mushaf (1–604).
  final int page;
  final int juz;

  /// Index range in the surah's ayah list: [start, end).
  final int start;
  final int end;

  bool contains(int index) => index >= start && index < end;
}

/// Splits [ayahs] into pages using each ayah's mushaf page number, so the
/// page breaks match the printed Madani mushaf.
List<MushafPage> groupAyahsByPage(List<Ayah> ayahs) {
  final pages = <MushafPage>[];
  var start = 0;
  for (var i = 1; i <= ayahs.length; i++) {
    if (i == ayahs.length || ayahs[i].page != ayahs[start].page) {
      pages.add(
        MushafPage(
          page: ayahs[start].page,
          juz: ayahs[start].juz,
          start: start,
          end: i,
        ),
      );
      start = i;
    }
  }
  return pages;
}

/// Index of the ayah being recited, or null.
///
/// Mushaf playback uses media id [base] (`surah_<n>` / `juz_<n>`, the whole
/// surah or para) or `<base>_from_<i>` (from ayah index i); the player's
/// current index is relative to where playback started.
int? playingAyahIndex(AudioStatus status, int? playerIndex, String base) {
  final id = status.mediaId;
  if (id == null || playerIndex == null || !status.isActive) return null;
  if (id == base) return playerIndex;
  final prefix = '${base}_from_';
  if (id.startsWith(prefix)) {
    final offset = int.tryParse(id.substring(prefix.length));
    if (offset != null) return offset + playerIndex;
  }
  return null;
}

/// Arabic-only reading view laid out in mushaf pages.
class MushafView extends StatefulWidget {
  const MushafView({
    super.key,
    required this.mediaBase,
    required this.ayahs,
    required this.header,
    required this.fontSize,
    required this.onAyahTap,
    this.initialAyah,
    this.scrollController,
    this.showSurahStarts = false,
  });

  /// Media id of whole-surah/para playback (see [playingAyahIndex]).
  final String mediaBase;
  final List<Ayah> ayahs;

  /// Para view: show each surah's name (and bismillah) where it starts.
  final bool showSurahStarts;

  /// Shown above the first page (surah name, bismillah).
  final Widget header;
  final double fontSize;

  /// Called with the tapped ayah's index in [ayahs].
  final ValueChanged<int> onAyahTap;

  /// Ayah (1-based, within the surah) to scroll to and mark when opened.
  final int? initialAyah;
  final ScrollController? scrollController;

  @override
  State<MushafView> createState() => MushafViewState();
}

/// Whether most of [box] is inside [viewport] (global coordinates): 60% of
/// it, or half the viewport when it is taller than that.
bool isMostlyVisible(RenderBox box, Rect viewport) {
  if (!box.attached || !box.hasSize) return false;
  final rect = box.localToGlobal(Offset.zero) & box.size;
  final overlap = rect.intersect(viewport);
  if (overlap.height <= 0 || overlap.width <= 0) return false;
  return overlap.height >= rect.height * 0.6 ||
      overlap.height >= viewport.height * 0.5;
}

class MushafViewState extends State<MushafView> {
  late List<MushafPage> _pages = groupAyahsByPage(widget.ayahs);
  final Map<int, GlobalKey> _pageKeys = {};
  int? _followedPage;
  bool _scrolledToInitial = false;

  AudioService? get _audio =>
      sl.isRegistered<AudioService>() ? sl<AudioService>() : null;

  @override
  void didUpdateWidget(MushafView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.ayahs, widget.ayahs)) {
      _pages = groupAyahsByPage(widget.ayahs);
    }
  }

  /// Keyed by position in [_pages] (always unique), not the page number.
  GlobalKey _keyFor(int index) => _pageKeys.putIfAbsent(index, GlobalKey.new);

  /// Indexes (in [MushafView.ayahs]) of the ayahs on the pages that are
  /// mostly visible in [viewport] (global coordinates).
  List<int> visibleAyahIndexes(Rect viewport) => [
    for (final e in _pageKeys.entries)
      if (e.key < _pages.length &&
          e.value.currentContext?.findRenderObject() is RenderBox &&
          isMostlyVisible(
            e.value.currentContext!.findRenderObject()! as RenderBox,
            viewport,
          ))
        for (var i = _pages[e.key].start; i < _pages[e.key].end; i++) i,
  ];

  int _pageIndexOf(int ayahIndex) =>
      _pages.indexWhere((p) => p.contains(ayahIndex));

  void _ensurePageVisible(int pageIndex, [int attempt = 0]) {
    if (!mounted || pageIndex < 0 || attempt > 6) return;
    final ctx = _pageKeys[pageIndex]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: AppDurations.medium,
        curve: AppDurations.curve,
        alignment: 0.02,
      );
      return;
    }
    // Not built yet: jump close to it, then retry.
    final controller = widget.scrollController;
    if (controller != null && controller.hasClients) {
      final pos = controller.position;
      final estimate =
          pos.maxScrollExtent * (pageIndex + 1) / (_pages.length + 1);
      controller.jumpTo(estimate.clamp(0, pos.maxScrollExtent));
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _ensurePageVisible(pageIndex, attempt + 1),
    );
  }

  /// Keeps the page being recited on screen.
  void _follow(int? playing) {
    if (playing == null) return;
    final pageIndex = _pageIndexOf(playing);
    if (pageIndex < 0 || pageIndex == _followedPage) return;
    _followedPage = pageIndex;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _ensurePageVisible(pageIndex),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initialAyah;
    if (!_scrolledToInitial && initial != null && initial > 1) {
      _scrolledToInitial = true;
      final pageIndex = _pageIndexOf(initial - 1);
      if (pageIndex > 0) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _ensurePageVisible(pageIndex),
        );
      }
    }
    final audio = _audio;
    if (audio == null) return _buildList(context, null);
    return StreamBuilder<AudioStatus>(
      stream: audio.statusStream,
      initialData: audio.status,
      builder:
          (context, status) => StreamBuilder<int?>(
            stream: audio.currentIndexStream,
            initialData: audio.currentIndex,
            builder: (context, index) {
              final playing = playingAyahIndex(
                status.data ?? AudioStatus.idle,
                index.data,
                widget.mediaBase,
              );
              _follow(playing);
              return _buildList(context, playing);
            },
          ),
    );
  }

  Widget _buildList(BuildContext context, int? playing) {
    final markIndex =
        playing ??
        (widget.initialAyah == null ? null : widget.initialAyah! - 1);
    return ListView.builder(
      controller: widget.scrollController,
      padding: AppSpacing.only(start: 16, end: 16, top: 8, bottom: 40),
      itemCount: _pages.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.header,
              Padding(
                padding: EdgeInsetsDirectional.only(bottom: AppSpacing.vMd),
                child: Text(
                  context.l10n.mushaf_tap_hint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          );
        }
        final page = _pages[i - 1];
        return Padding(
          key: _keyFor(i - 1),
          padding: EdgeInsetsDirectional.only(bottom: AppSpacing.vMd),
          child: _MushafPageCard(
            page: page,
            ayahs: widget.ayahs,
            fontSize: widget.fontSize,
            markedIndex:
                markIndex != null && page.contains(markIndex)
                    ? markIndex
                    : null,
            isPlaying: playing != null,
            onAyahTap: widget.onAyahTap,
            showSurahStarts: widget.showSurahStarts,
          ),
        );
      },
    );
  }
}

class _MushafPageCard extends StatefulWidget {
  const _MushafPageCard({
    required this.page,
    required this.ayahs,
    required this.fontSize,
    required this.markedIndex,
    required this.isPlaying,
    required this.onAyahTap,
    this.showSurahStarts = false,
  });

  final MushafPage page;
  final List<Ayah> ayahs;
  final double fontSize;

  /// Ayah to highlight (being recited, or the one the user came to read).
  final int? markedIndex;
  final bool isPlaying;
  final ValueChanged<int> onAyahTap;
  final bool showSurahStarts;

  @override
  State<_MushafPageCard> createState() => _MushafPageCardState();
}

class _MushafPageCardState extends State<_MushafPageCard> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _buildRecognizers();
  }

  @override
  void didUpdateWidget(_MushafPageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.start != widget.page.start ||
        oldWidget.page.end != widget.page.end ||
        oldWidget.onAyahTap != widget.onAyahTap) {
      _disposeRecognizers();
      _buildRecognizers();
    }
  }

  void _buildRecognizers() {
    for (var i = widget.page.start; i < widget.page.end; i++) {
      _recognizers.add(
        TapGestureRecognizer()..onTap = () => widget.onAyahTap(i),
      );
    }
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final page = widget.page;
    final highlight = AppColors.secondaryGold.withValues(
      alpha: widget.isPlaying ? 0.18 : 0.10,
    );
    final gold = AppColors.secondaryGold;
    // IndoPak only when this page's text is in IndoPak script (it is
    // Uthmani until reopened after switching fonts in Settings).
    final pageFont = quranFontFor(
      context,
      widget.ayahs.sublist(page.start, page.end).map((a) => a.text).join(' '),
    );
    final textStyle = AppFonts.quran(
      pageFont,
      TextStyle(
        fontSize: widget.fontSize,
        height: 2.2,
        color: AppColors.textMain,
      ),
    );

    // Small gold label in the text, e.g. الربع or الجزء ٣.
    InlineSpan label(String text) => WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 4.w),
        padding: EdgeInsets.symmetric(horizontal: 6.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6.r),
          border: Border.all(color: gold.withValues(alpha: 0.7)),
        ),
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          style: AppFonts.quran(
            pageFont,
            TextStyle(
              fontSize: widget.fontSize * 0.5,
              height: 1.6,
              color: gold,
            ),
          ),
        ),
      ),
    );

    // Paragraphs of the page; a new one starts where a surah starts.
    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      blocks.add(
        Text.rich(
          TextSpan(children: spans),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.justify,
          locale: const Locale('ar'),
          style: textStyle,
        ),
      );
      spans = <InlineSpan>[];
    }

    for (var i = page.start; i < page.end; i++) {
      final ayah = widget.ayahs[i];
      final recognizer = _recognizers[i - page.start];
      final marked = widget.markedIndex == i;
      final marks = QuranMarks.of(ayah.number);
      if (widget.showSurahStarts && ayah.numberInSurah == 1) {
        flush();
        blocks.add(SurahStartBanner(ayah: ayah, fontSize: widget.fontSize));
      }
      final quarter = marks.quarter;
      // In a para the header already names it; in a surah, show it even
      // when the para starts at ayah 1 (e.g. Al-Mulk).
      if (marks.juzStart != null && (!widget.showSurahStarts || i > 0)) {
        spans.add(label('الجزء ${arabicDigits(marks.juzStart!)}'));
      } else if (quarter != null) {
        spans.add(
          label(switch (quarter) {
            JuzQuarter.quarter => 'الربع',
            JuzQuarter.half => 'النصف',
            JuzQuarter.threeQuarters => 'الثلاثة',
          }),
        );
      }
      spans
        ..add(
          TextSpan(
            text: ayah.text,
            recognizer: recognizer,
            style: marked ? TextStyle(backgroundColor: highlight) : null,
          ),
        )
        ..add(
          TextSpan(
            text: ayahMarker(
              ayah.numberInSurah,
              indoPak: pageFont == AppFonts.indoPakFont,
            ),
            recognizer: recognizer,
            style: TextStyle(
              color: gold,
              backgroundColor: marked ? highlight : null,
            ),
          ),
        );
      if (marks.sajda) {
        spans.add(TextSpan(text: ' ۩', style: TextStyle(color: gold)));
      }
      if (marks.rukuEnd) {
        spans.add(
          TextSpan(
            text: ' ع',
            style: TextStyle(color: gold, fontSize: widget.fontSize * 0.7),
          ),
        );
      }
      if (i < page.end - 1) spans.add(const TextSpan(text: ' '));
    }
    flush();

    return Container(
      padding: AppSpacing.only(start: 18, end: 18, top: 18, bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: AppColors.brass.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...blocks,
          Divider(
            height: AppSpacing.vLg,
            color: AppColors.brass.withValues(alpha: 0.35),
          ),
          Text(
            '${l10n.juzN(page.juz)}  ·  ${l10n.pageN(page.page)}',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Surah name (and bismillah) where a surah starts inside a para.
class SurahStartBanner extends StatelessWidget {
  const SurahStartBanner({required this.ayah, required this.fontSize});

  final Ayah ayah;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final surah = ayah.surahNumber;
    final bismillah =
        surah != null && arabic_utils.ArabicText.surahHasBismillahPrefix(surah);
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(vertical: 8.h),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 4.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: AppColors.brass, width: 1.2),
              color: AppColors.secondaryGold.withValues(alpha: 0.06),
            ),
            child: ArabicText(
              ayah.surahName ?? '',
              textAlign: TextAlign.center,
              fontSize: fontSize * 0.8,
              height: 1.8,
              color: AppColors.secondaryGold,
            ),
          ),
          if (bismillah)
            ArabicText(
              bismillahOf(context),
              textAlign: TextAlign.center,
              fontSize: fontSize * 0.85,
              height: 2,
            ),
        ],
      ),
    );
  }
}
