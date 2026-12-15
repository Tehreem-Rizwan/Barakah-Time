import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/audio_service.dart';
import '../../core/utils/hifz.dart';
import '../../domain/entities/ayah.dart';
import '../../injection_container.dart';
import '../widgets/widgets.dart';
import 'mushaf_view.dart' show ayahMarker;

enum HifzMode { memorize, test, listen }

/// Hifz practice for the ayahs of a surah or para.
///
/// * Memorize: the reciter repeats a range of ayahs 3/5/10/∞ times.
/// * Self-test: only the first word shows; the hafiz recites from memory,
///   reveals the ayah and marks themselves right or wrong.
/// * Listener: a second person follows the text while the hafiz recites and
///   taps every word that was wrong; a report lists them at the end.
///
/// No speech recognition: a person always decides what is a mistake, so the
/// app never marks a correct recitation wrong or misses a real mistake.
class HifzPage extends StatefulWidget {
  const HifzPage({
    super.key,
    required this.ayahs,
    required this.title,
    required this.mediaBase,
    this.initialIndex = 0,
  });

  final List<Ayah> ayahs;
  final String title;

  /// Media id prefix of the reader (`surah_n` / `juz_n`).
  final String mediaBase;

  /// Index into [ayahs] the range starts at.
  final int initialIndex;

  @override
  State<HifzPage> createState() => _HifzPageState();
}

class _HifzPageState extends State<HifzPage> {
  static const repeatChoices = [3, 5, 10, 0];

  HifzMode _mode = HifzMode.memorize;
  late int _from;
  late int _to;
  int _repeat = 3;
  HifzTest? _test;

  /// Listener mode: (ayah index, word index) of each marked mistake.
  final Set<(int, int)> _marks = {};
  (int, int)? _lastMark;

  /// Ayahs already added to Weak ayahs in this listening session, so
  /// pressing Finish again doesn't count the same mistakes twice.
  final Set<int> _savedAyahs = {};

  final Map<int, List<String>> _words = {};
  late final HifzStore? _store =
      sl.isRegistered<SharedPreferences>()
          ? HifzStore(sl<SharedPreferences>())
          : null;

  List<Ayah> get _ayahs => widget.ayahs;

  @override
  void initState() {
    super.initState();
    final last = _ayahs.isEmpty ? 0 : _ayahs.length - 1;
    _from = widget.initialIndex.clamp(0, last);
    _to = (_from + 4).clamp(0, last);
  }

  @override
  void dispose() {
    final audio = sl<AudioService>();
    if (audio.status.mediaId?.startsWith('hifz_') ?? false) audio.stop();
    super.dispose();
  }

  /// End-of-ayah marker in the style of the font the ayah is drawn in.
  String _marker(int i) => ayahMarker(
    _ayahs[i].numberInSurah,
    indoPak: quranFontFor(context, _ayahs[i].text) == AppFonts.indoPakFont,
  );

  List<String> _wordsOf(int i) =>
      _words.putIfAbsent(i, () => HifzWords.split(_ayahs[i].text));

  bool get _multiSurah =>
      _ayahs.any((a) => a.surahNumber != _ayahs.first.surahNumber);

  /// "Ayah 5" in a surah; "Al-Mulk 5" in a para.
  String _ref(int i, AppLocalizations l10n) {
    final a = _ayahs[i];
    return _multiSurah
        ? '${a.surahEnglishName ?? ''} ${a.numberInSurah}'
        : '${l10n.ayah} ${a.numberInSurah}';
  }

  String _shortRef(int i) {
    final a = _ayahs[i];
    return _multiSurah
        ? '${a.surahEnglishName ?? ''} ${a.numberInSurah}'
        : '${a.numberInSurah}';
  }

  List<int> get _range => [for (var i = _from; i <= _to; i++) i];

  String get _memorizeId => 'hifz_${widget.mediaBase}_${_from}_${_to}_$_repeat';

  void _setMode(HifzMode mode) {
    if (mode == _mode) return;
    final audio = sl<AudioService>();
    if (audio.status.mediaId == _memorizeId) audio.stop();
    setState(() => _mode = mode);
  }

  void _setRange(int from, int to) {
    // The old range would keep repeating under a "Start" button.
    final audio = sl<AudioService>();
    if (audio.status.mediaId == _memorizeId) audio.stop();
    setState(() {
      _from = from;
      _to = to < from ? from : to;
      _test = null;
      // A new range is a new listening session.
      _marks.clear();
      _lastMark = null;
      _savedAyahs.clear();
    });
  }

  // ---------------------------------------------------------------------------
  // Memorize
  // ---------------------------------------------------------------------------

  List<int> get _playable => [
    for (final i in _range)
      if (_ayahs[i].audio != null) i,
  ];

  void _toggleMemorize() {
    final audio = sl<AudioService>();
    if (audio.status.mediaId == _memorizeId && audio.status.isActive) {
      audio.stop();
      return;
    }
    final urls = [for (final i in _playable) _ayahs[i].audio!];
    if (urls.isEmpty) return;
    audio.playList(
      urls,
      title: '${widget.title} · ${_shortRef(_from)}–${_shortRef(_to)}',
      artist: 'Mishary Rashid Alafasy',
      mediaId: _memorizeId,
      repeat: _repeat,
    );
  }

  // ---------------------------------------------------------------------------
  // Self-test
  // ---------------------------------------------------------------------------

  void _startTest(Iterable<int> items) {
    setState(() {
      _mode = HifzMode.test;
      _test = HifzTest(items);
    });
  }

  Future<void> _grade(bool correct) async {
    final test = _test;
    if (test == null || test.isDone) return;
    final ayah = _ayahs[test.current].number;
    setState(() => test.grade(correct: correct));
    if (correct) {
      await _store?.markLearned([ayah]);
    } else {
      await _store?.addMistakes([ayah]);
    }
    if (mounted) setState(() {});
  }

  void _playAyah(int i) {
    final a = _ayahs[i];
    if (a.audio == null) return;
    sl<AudioService>().playUrl(
      a.audio!,
      title: '${widget.title} · ${_shortRef(i)}',
      mediaId: 'hifz_check_${a.number}',
    );
  }

  // ---------------------------------------------------------------------------
  // Listener
  // ---------------------------------------------------------------------------

  void _toggleMark(int ayah, int word) {
    setState(() {
      final mark = (ayah, word);
      if (_marks.remove(mark)) {
        if (_lastMark == mark) _lastMark = null;
      } else {
        _marks.add(mark);
        _lastMark = mark;
      }
    });
  }

  void _clearMarks() => setState(() {
    _marks.clear();
    _lastMark = null;
    _savedAyahs.clear();
  });

  Future<void> _finishListening() async {
    final l10n = context.l10n;
    final grouped = groupMistakes(_marks);
    final unsaved = grouped.keys.where(_savedAyahs.add).toList();
    if (unsaved.isNotEmpty) {
      await _store?.addMistakes([for (final i in unsaved) _ayahs[i].number]);
      if (mounted) setState(() {});
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cardDark,
      builder:
          (sheet) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheet).height * 0.75,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.vLg,
                ),
                children: [
                  Text(
                    l10n.hifz_report,
                    textAlign: TextAlign.center,
                    style: Theme.of(sheet).textTheme.titleMedium,
                  ),
                  SizedBox(height: AppSpacing.vSm),
                  Text(
                    grouped.isEmpty
                        ? l10n.hifz_no_mistakes
                        : l10n.hifzMistakes(_marks.length),
                    textAlign: TextAlign.center,
                    style: Theme.of(sheet).textTheme.bodyLarge?.copyWith(
                      color:
                          grouped.isEmpty ? AppColors.success : AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final e in grouped.entries) ...[
                    Divider(height: AppSpacing.vLg),
                    Text(
                      _ref(e.key, l10n),
                      style: Theme.of(sheet).textTheme.labelLarge,
                    ),
                    SizedBox(height: AppSpacing.vXs),
                    ArabicText(
                      [
                        for (final w in e.value) _wordsOf(e.key)[w],
                      ].join('  ،  '),
                      fontSize: 22.sp,
                      color: AppColors.error,
                    ),
                  ],
                  if (grouped.isNotEmpty && _store != null) ...[
                    SizedBox(height: AppSpacing.vMd),
                    Text(
                      l10n.hifz_report_saved,
                      textAlign: TextAlign.center,
                      style: Theme.of(sheet).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final headers = <Widget>[
      _modeSelector(l10n),
      SizedBox(height: AppSpacing.vSm),
      Text(
        switch (_mode) {
          HifzMode.memorize => l10n.hifz_memorize_hint,
          HifzMode.test => l10n.hifz_test_hint,
          HifzMode.listen => l10n.hifz_listen_hint,
        },
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
      ),
      SizedBox(height: AppSpacing.vMd),
      _rangeCard(l10n),
      ..._weakCard(l10n),
      SizedBox(height: AppSpacing.vMd),
      ...switch (_mode) {
        HifzMode.memorize => _memorizeControls(l10n),
        HifzMode.test => [_testBody(l10n)],
        HifzMode.listen => const [],
      },
    ];
    // Memorize and listener modes list the ayahs of the range below.
    final showAyahs = _mode != HifzMode.test;
    final range = _range;
    return AppScaffold(
      title: '${l10n.hifz_mode} · ${widget.title}',
      bottomBar: const AudioControlBar(),
      body: Column(
        children: [
          // The listener's counter and the correct word stay in view while
          // they follow the text.
          if (_mode == HifzMode.listen)
            Padding(
              padding: AppSpacing.only(start: 20, end: 20, top: 4),
              child: Column(children: _listenControls(l10n)),
            ),
          Expanded(
            child: ListView.builder(
              padding: AppSpacing.only(start: 20, end: 20, top: 4, bottom: 40),
              itemCount: headers.length + (showAyahs ? range.length : 0),
              itemBuilder: (context, index) {
                if (index < headers.length) return headers[index];
                final i = range[index - headers.length];
                return _mode == HifzMode.listen
                    ? _listenAyah(i)
                    : _memorizeAyah(i, l10n);
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Icon above the name, so the full name fits even on small phones and
  /// in longer languages (a name never gets cut off).
  Widget _modeSelector(AppLocalizations l10n) {
    ButtonSegment<HifzMode> segment(
      HifzMode mode,
      IconData icon,
      String name,
    ) => ButtonSegment(
      value: mode,
      label: Padding(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20.sp),
            SizedBox(height: 6.h),
            Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 2,
              softWrap: true,
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<HifzMode>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
        ),
        segments: [
          segment(HifzMode.memorize, Icons.repeat_rounded, l10n.hifz_memorize),
          segment(HifzMode.test, Icons.fact_check_outlined, l10n.hifz_test),
          segment(HifzMode.listen, Icons.hearing_rounded, l10n.hifz_listen),
        ],
        selected: {_mode},
        onSelectionChanged: (s) => _setMode(s.first),
      ),
    );
  }

  Widget _rangeCard(AppLocalizations l10n) {
    final count = _ayahs.length;
    DropdownButton<int> picker(int value, int first, ValueChanged<int> on) =>
        DropdownButton<int>(
          value: value,
          isExpanded: true,
          menuMaxHeight: 360.h,
          underline: const SizedBox.shrink(),
          items: [
            for (var i = first; i < count; i++)
              DropdownMenuItem(
                value: i,
                child: Text(
                  _shortRef(i),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => v == null ? null : on(v),
        );
    Widget field(String label, Widget picker) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: AppColors.textSecondary),
          ),
          picker,
        ],
      ),
    );
    return AppCard(
      child: Row(
        children: [
          field(l10n.hifz_from, picker(_from, 0, (v) => _setRange(v, _to))),
          SizedBox(width: AppSpacing.lg),
          field(l10n.hifz_to, picker(_to, _from, (v) => _setRange(_from, v))),
        ],
      ),
    );
  }

  List<Widget> _weakCard(AppLocalizations l10n) {
    final weak = _store?.weak ?? const {};
    final here = [
      for (var i = 0; i < _ayahs.length; i++)
        if (weak.containsKey(_ayahs[i].number)) i,
    ];
    if (here.isEmpty) return const [];
    const shownMax = 12;
    return [
      SizedBox(height: AppSpacing.vMd),
      AppCard(
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.flag_outlined,
                  color: AppColors.warning,
                  size: 20.sp,
                ),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.hifz_weak,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: () => _startTest(here),
                  child: Text(l10n.hifz_test_weak),
                ),
              ],
            ),
            Text(
              l10n.hifzWeakDesc(here.length),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            SizedBox(height: AppSpacing.vSm),
            Wrap(
              spacing: 6.w,
              runSpacing: 4.h,
              children: [
                for (final i in here.take(shownMax))
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(_shortRef(i)),
                  ),
                if (here.length > shownMax)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('+${here.length - shownMax}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _memorizeControls(AppLocalizations l10n) {
    final audio = sl<AudioService>();
    return [
      Text(l10n.hifz_repeat, style: Theme.of(context).textTheme.titleSmall),
      SizedBox(height: AppSpacing.vXs),
      Wrap(
        spacing: AppSpacing.sm,
        children: [
          for (final n in repeatChoices)
            ChoiceChip(
              label: Text(n == 0 ? '∞' : '$n×'),
              selected: _repeat == n,
              onSelected: (_) {
                if (audio.status.mediaId == _memorizeId) audio.stop();
                setState(() => _repeat = n);
              },
            ),
        ],
      ),
      SizedBox(height: AppSpacing.vMd),
      StreamBuilder<AudioStatus>(
        stream: audio.statusStream,
        initialData: audio.status,
        builder: (context, snap) {
          final status = snap.data ?? AudioStatus.idle;
          final active = status.mediaId == _memorizeId && status.isActive;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              active
                  ? SecondaryButton(
                    label: l10n.stop,
                    icon: Icons.stop_rounded,
                    onPressed: _toggleMemorize,
                  )
                  : PrimaryButton(
                    label: l10n.hifz_start,
                    icon: Icons.play_arrow_rounded,
                    onPressed: _playable.isEmpty ? null : _toggleMemorize,
                  ),
              if (active)
                StreamBuilder<int>(
                  stream: audio.repeatPassStream,
                  initialData: audio.repeatPass,
                  builder: (context, pass) {
                    final n = pass.data ?? 1;
                    final total = audio.repeatTotal;
                    return Padding(
                      padding: EdgeInsetsDirectional.only(top: AppSpacing.vSm),
                      child: Text(
                        total == 0
                            ? l10n.hifzPassForever(n)
                            : l10n.hifzPass(n, total),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: AppColors.secondaryGold,
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
      SizedBox(height: AppSpacing.vLg),
    ];
  }

  /// An ayah of the memorize range; the one being recited is highlighted.
  Widget _memorizeAyah(int i, AppLocalizations l10n) {
    final audio = sl<AudioService>();
    return StreamBuilder<AudioStatus>(
      stream: audio.statusStream,
      initialData: audio.status,
      builder: (context, statusSnap) {
        final status = statusSnap.data ?? AudioStatus.idle;
        return StreamBuilder<int?>(
          stream: audio.currentIndexStream,
          initialData: audio.currentIndex,
          builder: (context, indexSnap) {
            final playable = _playable;
            final index = indexSnap.data;
            final playing =
                status.mediaId == _memorizeId &&
                status.isActive &&
                index != null &&
                index < playable.length &&
                playable[index] == i;
            return Padding(
              padding: EdgeInsetsDirectional.only(bottom: AppSpacing.vMd),
              child: AppCard(
                border:
                    playing
                        ? Border.all(color: AppColors.secondaryGold, width: 1.5)
                        : null,
                child: ArabicText(
                  '${_ayahs[i].text}${_marker(i)}',
                  fontSize: 24.sp,
                  height: 2.2,
                  color: playing ? AppColors.secondaryGold : null,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _testBody(AppLocalizations l10n) {
    final test = _test;
    final textTheme = Theme.of(context).textTheme;
    if (test == null) {
      return PrimaryButton(
        label: l10n.hifz_start,
        icon: Icons.play_arrow_rounded,
        onPressed: () => _startTest(_range),
      );
    }
    if (test.isDone) {
      final allRight = test.wrong.isEmpty;
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              allRight ? Icons.verified_rounded : Icons.flag_outlined,
              size: 40.sp,
              color: allRight ? AppColors.success : AppColors.warning,
            ),
            SizedBox(height: AppSpacing.vSm),
            Text(
              l10n.hifzResult(test.right.length, test.wrong.length),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            if (test.wrong.isNotEmpty) ...[
              SizedBox(height: AppSpacing.vSm),
              Text(
                test.wrong.map(_shortRef).join(' · '),
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: AppColors.error),
              ),
              SizedBox(height: AppSpacing.vMd),
              PrimaryButton(
                label: l10n.hifz_retry_mistakes,
                icon: Icons.replay_rounded,
                onPressed: () => _startTest(test.wrong),
              ),
            ],
            SizedBox(height: AppSpacing.vSm),
            SecondaryButton(
              label: l10n.hifz_restart,
              icon: Icons.restart_alt_rounded,
              onPressed: () => _startTest(_range),
            ),
          ],
        ),
      );
    }

    final i = test.current;
    final words = _wordsOf(i);
    final shownText =
        test.revealed
            ? '${_ayahs[i].text}${_marker(i)}'
            // A one-word ayah (e.g. طه) would show the whole answer.
            : words.length <= 1
            ? '…'
            : '${words.take(test.shown).join(' ')}  …';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.hifzProgress(test.position + 1, test.total),
          style: textTheme.labelLarge,
        ),
        SizedBox(height: AppSpacing.vXs),
        LinearProgressIndicator(
          value: test.position / test.total,
          color: AppColors.secondaryGold,
          backgroundColor: AppColors.secondaryGold.withValues(alpha: 0.15),
        ),
        SizedBox(height: AppSpacing.vMd),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _ref(i, l10n),
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              SizedBox(height: AppSpacing.vSm),
              ArabicText(shownText, fontSize: 26.sp, height: 2.2),
            ],
          ),
        ),
        SizedBox(height: AppSpacing.vMd),
        if (!test.revealed)
          // Stacked, full width: side by side the labels were cut off
          // ("One more w…") on phone widths.
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(
                label: l10n.hifz_reveal,
                icon: Icons.visibility_outlined,
                onPressed: () => setState(test.reveal),
              ),
              SizedBox(height: AppSpacing.vSm),
              SecondaryButton(
                label: l10n.hifz_next_word,
                icon: Icons.add_rounded,
                onPressed: () => setState(() => test.hint(words.length)),
              ),
            ],
          )
        else ...[
          if (_ayahs[i].audio != null)
            Align(
              child: TextButton.icon(
                onPressed: () => _playAyah(i),
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(l10n.play),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    minimumSize: Size.fromHeight(48.h),
                  ),
                  onPressed: () => _grade(true),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(l10n.hifz_correct, textAlign: TextAlign.center),
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    minimumSize: Size.fromHeight(48.h),
                  ),
                  onPressed: () => _grade(false),
                  icon: const Icon(Icons.close_rounded),
                  label: Text(l10n.hifz_mistake, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _listenControls(AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final last = _lastMark;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.hifzMistakes(_marks.length),
              style: textTheme.titleSmall?.copyWith(
                color:
                    _marks.isEmpty ? AppColors.textSecondary : AppColors.error,
              ),
            ),
          ),
          if (_marks.isNotEmpty)
            IconButton(
              onPressed: _clearMarks,
              tooltip: l10n.hifz_clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          FilledButton(
            onPressed: _finishListening,
            child: Text(l10n.hifz_finish),
          ),
        ],
      ),
      if (last != null) ...[
        SizedBox(height: AppSpacing.vSm),
        AppCard(
          border: Border.all(color: AppColors.error.withValues(alpha: 0.5)),
          child: Column(
            children: [
              Text(
                '${l10n.hifz_correct_word} · ${_ref(last.$1, l10n)}',
                textAlign: TextAlign.center,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              ArabicText(
                _wordsOf(last.$1)[last.$2],
                textAlign: TextAlign.center,
                fontSize: 34.sp,
                height: 1.9,
              ),
            ],
          ),
        ),
      ],
      SizedBox(height: AppSpacing.vSm),
    ];
  }

  /// An ayah of the listener range; every word can be tapped as a mistake.
  Widget _listenAyah(int i) {
    final words = _wordsOf(i);
    final error = AppColors.error;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppSpacing.vMd),
      child: AppCard(
        child: Wrap(
          textDirection: TextDirection.rtl,
          spacing: 2.w,
          runSpacing: 2.h,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var w = 0; w < words.length; w++)
              Semantics(
                button: true,
                child: InkWell(
                  key: ValueKey('hifz_word_${i}_$w'),
                  borderRadius: BorderRadius.circular(8.r),
                  onTap: () => _toggleMark(i, w),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 4.w),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8.r),
                      color:
                          _marks.contains((i, w))
                              ? error.withValues(alpha: 0.15)
                              : null,
                    ),
                    child: ArabicText(
                      words[w],
                      fontSize: 24.sp,
                      height: 2,
                      color: _marks.contains((i, w)) ? error : null,
                    ),
                  ),
                ),
              ),
            ArabicText(
              _marker(i).trim(),
              fontSize: 22.sp,
              height: 2,
              color: AppColors.secondaryGold,
            ),
          ],
        ),
      ),
    );
  }
}
