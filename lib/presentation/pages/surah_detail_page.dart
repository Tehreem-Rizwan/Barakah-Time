import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/audio_service.dart';
import '../../core/utils/arabic_text.dart' as arabic_utils;
import '../../data/repositories/quran_repository.dart';
import '../../data/repositories/word_by_word_repository.dart';
import '../../domain/entities/ayah.dart';
import '../../domain/entities/saved_verse.dart';
import '../../domain/entities/spiritual_activity.dart';
import '../../domain/entities/surah.dart';
import '../../injection_container.dart';
import '../blocs/pulse_bloc.dart';
import '../blocs/quran_bloc.dart';
import '../blocs/settings_bloc.dart';
import '../widgets/widgets.dart';
import '../widgets/tafsir_sheet.dart';
import '../widgets/word_by_word_view.dart';
import 'hifz_page.dart';
import 'mushaf_view.dart';
import '../../core/utils/quran_marks.dart';
import 'quran_page.dart' show NumberBadge;

/// "Continue reading" position, stored in SharedPreferences.
class QuranLastRead {
  static const surahKey = 'last_read_surah';
  static const ayahKey = 'last_read_ayah';

  final int surah;
  final int ayah;
  const QuranLastRead(this.surah, this.ayah);

  static SharedPreferences? get _prefs =>
      sl.isRegistered<SharedPreferences>() ? sl<SharedPreferences>() : null;

  static QuranLastRead? load() {
    final prefs = _prefs;
    final surah = prefs?.getInt(surahKey);
    if (surah == null || surah < 1 || surah > 114) return null;
    final ayah = prefs?.getInt(ayahKey) ?? 1;
    return QuranLastRead(surah, ayah < 1 ? 1 : ayah);
  }

  static Future<void> save(int surah, int ayah) async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setInt(surahKey, surah);
    await prefs.setInt(ayahKey, ayah);
  }
}

/// Language code of an alquran.cloud edition id (`en.asad` → `en`).
String translationLanguageOf(String edition) {
  final code = edition.split('.').first.toLowerCase();
  return code.isEmpty ? 'en' : code;
}

/// Whether translation text in [languageCode] is written left-to-right.
bool isLtrLanguage(String languageCode) =>
    const {'en', 'tr'}.contains(languageCode);

/// Quran reader for one surah, or for a whole para ([SurahDetailPage.juz]).
class SurahDetailPage extends StatefulWidget {
  /// The surah being read (null in para mode).
  final Surah? surah;

  /// The para (1..30) being read (null in surah mode).
  final int? juz;

  /// Optional ayah (1-based, within the surah) to scroll to when opened.
  final int? initialAyah;

  const SurahDetailPage({
    super.key,
    required Surah this.surah,
    this.initialAyah,
  }) : juz = null;

  /// Reads para [juz] from start to end, across surahs.
  const SurahDetailPage.juz({super.key, required int this.juz})
    : surah = null,
      initialAyah = null;

  @override
  State<SurahDetailPage> createState() => _SurahDetailPageState();
}

class _SurahDetailPageState extends State<SurahDetailPage> {
  late Future<List<Ayah>> _ayahsFuture;
  late String _edition;
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _ayahKeys = {};
  bool _scrolledToInitial = false;

  /// Ids logged during this page session (covers the window before
  /// PulseBloc reloads its state).
  final Set<String> _loggedIds = {};

  /// Word-by-word (lafzi) meanings under each Arabic word, translation mode
  /// only. Remembered across surahs.
  static const wordByWordKey = 'quran_word_by_word';
  bool _wordByWord = false;
  Future<Map<int, List<QuranWord>>>? _wordsFuture;

  SharedPreferences? get _prefs =>
      sl.isRegistered<SharedPreferences>() ? sl<SharedPreferences>() : null;

  @override
  void initState() {
    super.initState();
    _edition = _readEdition();
    _load();
    _wordByWord = _prefs?.getBool(wordByWordKey) ?? false;
    if (_wordByWord) _loadWords();
    final surah = widget.surah;
    if (surah != null) {
      QuranLastRead.save(surah.number, widget.initialAyah ?? 1);
    }
  }

  bool get _isJuz => widget.juz != null;

  /// Surah number / English name of [ayah] (para mode mixes surahs).
  int _surahNo(Ayah ayah) => widget.surah?.number ?? ayah.surahNumber ?? 0;
  String _surahName(Ayah ayah) =>
      widget.surah?.englishName ?? ayah.surahEnglishName ?? '';

  /// Reader title: the surah's name, or "Para n".
  String _heading(AppLocalizations l10n) =>
      widget.surah?.englishName ?? l10n.juzN(widget.juz!);

  String get _arabicHeading =>
      widget.surah?.name ?? QuranMarks.juzNames[widget.juz! - 1];

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _readEdition() {
    try {
      return context.read<QuranBloc>().translationEdition;
    } catch (_) {
      return QuranRepository.defaultTranslationEdition;
    }
  }

  String get _translationLang => translationLanguageOf(_edition);

  void _load({bool forceRefresh = false}) {
    final repo = sl<QuranRepository>();
    _ayahsFuture =
        _isJuz
            ? repo.getJuz(
              widget.juz!,
              translationEdition: _edition,
              forceRefresh: forceRefresh,
            )
            : repo.getSurahWithTranslation(
              widget.surah!.number,
              translationEdition: _edition,
              forceRefresh: forceRefresh,
            );
  }

  void _loadWords() {
    if (!sl.isRegistered<WordByWordRepository>()) return;
    final repo = sl<WordByWordRepository>();
    final future =
        _isJuz
            ? repo.juz(widget.juz!, _translationLang)
            : repo.surah(widget.surah!.number, _translationLang);
    // Errors are shown by the toggle row; don't leave them unhandled.
    future.ignore();
    _wordsFuture = future;
  }

  void _setWordByWord(bool on) {
    setState(() {
      _wordByWord = on;
      if (on && _wordsFuture == null) _loadWords();
    });
    _prefs?.setBool(wordByWordKey, on);
  }

  GlobalKey _keyFor(int ayah) => _ayahKeys.putIfAbsent(ayah, GlobalKey.new);

  /// Scrolls to [widget.initialAyah]. Items far down the list are not built
  /// yet, so jump to an estimated offset first and retry a few frames.
  void _scrollToInitial(int itemCount, int index, [int attempt = 0]) {
    if (!mounted || attempt > 60) return;
    final surah = widget.surah;
    final initial = widget.initialAyah;
    if (surah == null || initial == null) return;
    final target = QuranMarks.globalAyah(surah.number, initial);
    final ctx = _ayahKeys[target]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: AppDurations.medium,
        curve: AppDurations.curve,
        alignment: 0.05,
      );
      return;
    }
    if (_scrollController.hasClients) {
      final pos = _scrollController.position;
      // Ayahs built around the current position.
      final built = [
        for (final e in _ayahKeys.entries)
          if (e.value.currentContext != null) e.key,
      ];
      if (attempt == 0 || built.isEmpty) {
        // First guess: proportional (items vary in height, e.g. with
        // word-by-word on, so this can land a few ayahs off).
        final estimate = pos.maxScrollExtent * index / itemCount;
        _scrollController.jumpTo(estimate.clamp(0, pos.maxScrollExtent));
      } else {
        // Then walk towards the target: big steps when far, a screen
        // at a time when close.
        final up = built.every((n) => n > target);
        final distance = built
            .map((n) => (n - target).abs())
            .reduce((a, b) => a < b ? a : b);
        final step = pos.viewportDimension * (distance * 0.5).clamp(0.8, 30.0);
        _scrollController.jumpTo(
          (pos.pixels + (up ? -step : step)).clamp(0, pos.maxScrollExtent),
        );
      }
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToInitial(itemCount, index, attempt + 1),
    );
  }

  String get _readActivityId {
    final now = DateTime.now();
    final day =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    return '${_surahMediaId}_$day';
  }

  bool _alreadyLoggedToday(String id) {
    if (_loggedIds.contains(id)) return true;
    final state = context.read<PulseBloc>().state;
    if (state is PulseLoaded) {
      return state.pulse.recentActivities.any((a) => a.id == id);
    }
    return false;
  }

  void _markAsRead() {
    final l10n = context.l10n;
    final id = _readActivityId;
    if (_alreadyLoggedToday(id)) {
      showAppSnackBar(
        context,
        l10n.surah_already_logged_today,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    _loggedIds.add(id);
    final surah = widget.surah;
    if (surah != null) {
      // Finished this surah: "Continue reading" points at the next one.
      QuranLastRead.save(surah.number < 114 ? surah.number + 1 : 1, 1);
    }
    final activity = SpiritualActivity(
      id: id,
      type: 'quran',
      subType: _heading(l10n),
      timestamp: DateTime.now(),
      // 20 points for a surah, 40 for a whole para.
      points: _isJuz ? 40 : 20,
    );
    context.read<PulseBloc>().add(LogActivity(activity));
    showAppSnackBar(
      context,
      l10n.surah_logged.replaceAll('{name}', _heading(l10n)),
      type: SnackType.success,
      duration: const Duration(seconds: 2),
    );
  }

  void _toggleSave(Ayah ayah, bool isSaved) {
    final verseId = '${_surahNo(ayah)}:${ayah.numberInSurah}';
    context.read<PulseBloc>().add(
      ToggleSaveVerse(
        SavedVerse(
          id: verseId,
          surahNumber: _surahNo(ayah),
          ayahNumber: ayah.numberInSurah,
          text: ayah.text,
          translation: ayah.translation,
          surahName: _surahName(ayah),
          timestamp: DateTime.now(),
        ),
      ),
    );
    QuranLastRead.save(_surahNo(ayah), ayah.numberInSurah);
    showAppSnackBar(
      context,
      isSaved ? context.l10n.verse_removed : context.l10n.verse_saved,
      type: isSaved ? SnackType.info : SnackType.success,
      duration: const Duration(seconds: 2),
    );
  }

  void _share(Ayah ayah) {
    final l10n = context.l10n;
    final heading = l10n.share_ayah_heading
        .replaceAll('{ayah}', '${ayah.numberInSurah}')
        .replaceAll('{surah}', _surahName(ayah));
    final buffer = StringBuffer('📖 $heading\n\n${ayah.text}\n');
    if ((ayah.translation ?? '').isNotEmpty) {
      buffer.write('\n${ayah.translation}\n');
    }
    buffer.write('\n${l10n.shared_from_app} ✨');
    Share.share(buffer.toString());
  }

  /// Media id of whole-surah/para playback (`surah_<n>` / `juz_<n>`).
  String get _surahMediaId =>
      _isJuz ? 'juz_${widget.juz}' : 'surah_${widget.surah!.number}';

  /// Whole-surah playback for the current mode. Mushaf: Arabic only.
  /// Translation: each ayah followed by its recorded translation, when one
  /// exists for the language (otherwise Arabic only).
  ({List<String> urls, String mediaId}) _surahPlaylist(
    List<Ayah> ayahs,
    bool mushaf,
  ) {
    if (mushaf) {
      return (
        urls: ayahs.map((a) => a.audio).whereType<String>().toList(),
        mediaId: _surahMediaId,
      );
    }
    final urls = <String>[];
    for (final a in ayahs) {
      if (a.audio != null) urls.add(a.audio!);
      final tr = QuranRepository.translationAudioUrl(
        _translationLang,
        a.number,
      );
      if (tr != null) urls.add(tr);
    }
    return (urls: urls, mediaId: '${_surahMediaId}_tr');
  }

  /// Whether [status] belongs to this surah's playback in the given mode
  /// (including "play from here" in mushaf mode).
  bool _isSurahMedia(AudioStatus status, bool mushaf) {
    final id = status.mediaId;
    if (id == null) return false;
    if (!mushaf) return id == '${_surahMediaId}_tr';
    return id == _surahMediaId || id.startsWith('${_surahMediaId}_from_');
  }

  void _toggleSurahPlayback(List<Ayah> ayahs, bool mushaf) {
    final audio = sl<AudioService>();
    final status = audio.status;
    if (_isSurahMedia(status, mushaf)) {
      if (status.isPlaying) {
        audio.pause();
        return;
      }
      if (status.isPaused) {
        audio.resume();
        return;
      }
    }
    final list = _surahPlaylist(ayahs, mushaf);
    audio.playList(
      list.urls,
      title: _heading(context.l10n),
      artist: 'Mishary Rashid Alafasy',
      mediaId: list.mediaId,
    );
  }

  /// Mushaf mode: recite from ayah [index] to the end of the surah.
  void _playFrom(List<Ayah> ayahs, int index) {
    final urls =
        ayahs.skip(index).map((a) => a.audio).whereType<String>().toList();
    if (urls.isEmpty) return;
    QuranLastRead.save(_surahNo(ayahs[index]), ayahs[index].numberInSurah);
    sl<AudioService>().playList(
      urls,
      title: _heading(context.l10n),
      artist: 'Mishary Rashid Alafasy',
      mediaId: index == 0 ? _surahMediaId : '${_surahMediaId}_from_$index',
    );
  }

  void _openHifz(List<Ayah> ayahs, [int index = 0]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => HifzPage(
              ayahs: ayahs,
              title: _heading(context.l10n),
              mediaBase: _surahMediaId,
              initialIndex: index,
            ),
      ),
    );
  }

  void _openTafsir(Ayah ayah) => showTafsirSheet(
    context,
    surah: _surahNo(ayah),
    ayah: ayah.numberInSurah,
    title: '${_surahName(ayah)} · ${context.l10n.ayah} ${ayah.numberInSurah}',
    language: _translationLang,
  );

  void _setMode(String mode) {
    context.read<SettingsBloc>().add(UpdateQuranMode(mode));
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  /// Mushaf mode: tapping an ayah shows its translation and actions.
  void _showAyahSheet(List<Ayah> ayahs, int index) {
    final ayah = ayahs[index];
    final l10n = context.l10n;
    final verseId = '${_surahNo(ayah)}:${ayah.numberInSurah}';
    final lang = _translationLang;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cardDark,
      builder:
          (sheetContext) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.vLg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${_surahName(ayah)} · ${l10n.ayah} ${ayah.numberInSurah}',
                      textAlign: TextAlign.center,
                      style: Theme.of(sheetContext).textTheme.titleMedium,
                    ),
                    SizedBox(height: AppSpacing.vMd),
                    ArabicText(
                      ayah.text,
                      textAlign: TextAlign.center,
                      fontSize:
                          context.read<SettingsBloc>().state.quranFontSize.sp,
                      height: 2.2,
                    ),
                    if ((ayah.translation ?? '').isNotEmpty) ...[
                      SizedBox(height: AppSpacing.vMd),
                      TranslationText(
                        ayah.translation!,
                        isLtr: isLtrLanguage(lang),
                      ),
                    ],
                    SizedBox(height: AppSpacing.vLg),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.vSm,
                      children: [
                        FilledButton.icon(
                          style: dialogActionStyle(
                            background: AppColors.secondaryGold,
                            foreground: AppColors.onGold,
                          ),
                          onPressed:
                              ayah.audio == null
                                  ? null
                                  : () {
                                    Navigator.pop(sheetContext);
                                    _playFrom(ayahs, index);
                                  },
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(l10n.play_from_here),
                        ),
                        BlocBuilder<PulseBloc, PulseState>(
                          bloc: context.read<PulseBloc>(),
                          builder: (_, state) {
                            final isSaved =
                                state is PulseLoaded &&
                                state.savedVerses.any((v) => v.id == verseId);
                            return OutlinedButton.icon(
                              style: dialogActionStyle(),
                              onPressed: () => _toggleSave(ayah, isSaved),
                              icon: Icon(
                                isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                              ),
                              label: Text(
                                isSaved
                                    ? l10n.remove_saved_verse
                                    : l10n.save_verse,
                              ),
                            );
                          },
                        ),
                        OutlinedButton.icon(
                          style: dialogActionStyle(),
                          onPressed: () => _share(ayah),
                          icon: const Icon(Icons.share_outlined),
                          label: Text(l10n.share),
                        ),
                        OutlinedButton.icon(
                          style: dialogActionStyle(),
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _openTafsir(ayah);
                          },
                          icon: const Icon(Icons.auto_stories_outlined),
                          label: Text(l10n.translate('quran_tafsir')),
                        ),
                        OutlinedButton.icon(
                          style: dialogActionStyle(),
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _openHifz(ayahs, index);
                          },
                          icon: const Icon(Icons.school_outlined),
                          label: Text(l10n.hifz_from_here),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final audioService = sl<AudioService>();
    final mushaf = context.select<SettingsBloc, bool>(
      (b) => b.state.quranMode == 'mushaf',
    );
    return AppScaffold(
      bottomBar: const AudioControlBar(),
      titleWidget: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _heading(l10n),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          // Room for the Arabic diacritics so they don't touch the line above.
          SizedBox(height: 4.h),
          ArabicText(
            _arabicHeading,
            fontSize: 13.sp,
            height: 1.6,
            color: AppColors.secondaryGold,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      actions: [
        BlocBuilder<PulseBloc, PulseState>(
          builder: (context, state) {
            final logged = _alreadyLoggedToday(_readActivityId);
            return IconButton(
              icon: Icon(
                logged
                    ? Icons.check_circle_rounded
                    : Icons.check_circle_outline_rounded,
              ),
              onPressed: _markAsRead,
              tooltip:
                  logged ? l10n.surah_already_logged_today : l10n.mark_as_read,
            );
          },
        ),
        FutureBuilder<List<Ayah>>(
          future: _ayahsFuture,
          builder: (context, snapshot) {
            final ayahs = snapshot.data;
            if (ayahs == null || ayahs.isEmpty) return const SizedBox.shrink();
            return IconButton(
              icon: const Icon(Icons.school_outlined),
              tooltip: l10n.hifz_mode,
              onPressed: () => _openHifz(ayahs),
            );
          },
        ),
        FutureBuilder<List<Ayah>>(
          future: _ayahsFuture,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox.shrink();
            return StreamBuilder<AudioStatus>(
              stream: audioService.statusStream,
              initialData: audioService.status,
              builder: (context, statusSnapshot) {
                final status = statusSnapshot.data ?? AudioStatus.idle;
                final isPlaying =
                    status.isPlaying && _isSurahMedia(status, mushaf);
                return IconButton(
                  icon: Icon(
                    isPlaying
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_fill_rounded,
                  ),
                  onPressed: () => _toggleSurahPlayback(snapshot.data!, mushaf),
                  tooltip: isPlaying ? l10n.pause : l10n.play_surah,
                );
              },
            );
          },
        ),
        SizedBox(width: AppSpacing.xs),
      ],
      body: FutureBuilder<List<Ayah>>(
        future: _ayahsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return SkeletonList(
              itemCount: 4,
              itemHeight: 160.h,
              showLeading: false,
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return StateView.error(
              icon: Icons.cloud_off_rounded,
              message: l10n.surah_load_error,
              onRetry: () => setState(() => _load(forceRefresh: true)),
            );
          }

          final ayahs = snapshot.data!;
          final surah = widget.surah;
          final Widget header =
              surah == null
                  ? _JuzHeader(juz: widget.juz!, ayahs: ayahs)
                  : _SurahHeader(
                    surah: surah,
                    showBismillah: arabic_utils
                        .ArabicText.surahHasBismillahPrefix(surah.number),
                    textTheme: textTheme,
                  );
          return Column(
            children: [
              Padding(
                padding: AppSpacing.only(start: 20, end: 20, top: 4, bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 'mushaf',
                        icon: const Icon(Icons.menu_book_rounded),
                        label: Text(l10n.mushaf),
                      ),
                      ButtonSegment(
                        value: 'translation',
                        icon: const Icon(Icons.translate_rounded),
                        label: Text(l10n.translation),
                      ),
                    ],
                    selected: {mushaf ? 'mushaf' : 'translation'},
                    onSelectionChanged: (s) => _setMode(s.first),
                  ),
                ),
              ),
              if (!mushaf) _wordByWordToggle(context),
              Expanded(
                child:
                    mushaf
                        ? BlocBuilder<SettingsBloc, SettingsState>(
                          buildWhen:
                              (p, c) => p.quranFontSize != c.quranFontSize,
                          builder:
                              (context, settings) => MushafView(
                                mediaBase: _surahMediaId,
                                showSurahStarts: _isJuz,
                                ayahs: ayahs,
                                header: header,
                                fontSize: settings.quranFontSize.sp,
                                initialAyah: widget.initialAyah,
                                scrollController: _scrollController,
                                onAyahTap: (i) => _showAyahSheet(ayahs, i),
                              ),
                        )
                        : _wordByWord && _wordsFuture != null
                        ? FutureBuilder<Map<int, List<QuranWord>>>(
                          future: _wordsFuture,
                          builder:
                              (context, words) => _buildTranslationList(
                                ayahs,
                                header,
                                words.data,
                                // Scroll to the ayah once the (taller) word
                                // cells are in, or failed to load.
                                settled:
                                    words.connectionState ==
                                    ConnectionState.done,
                              ),
                        )
                        : _buildTranslationList(ayahs, header, null),
              ),
            ],
          );
        },
      ),
    );
  }

  /// "Word by word" switch, with loading / error state of the meanings.
  Widget _wordByWordToggle(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: AppSpacing.only(start: 20, end: 20, bottom: 4),
      child: FutureBuilder<Map<int, List<QuranWord>>>(
        future: _wordByWord ? _wordsFuture : null,
        builder: (context, snapshot) {
          final loading =
              _wordByWord &&
              snapshot.connectionState == ConnectionState.waiting;
          final failed = _wordByWord && snapshot.hasError;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  FilterChip(
                    avatar: Icon(
                      Icons.text_fields_rounded,
                      size: 18.sp,
                      color: _wordByWord ? Colors.white : null,
                    ),
                    // White on the selected (dark) chip, readable in both
                    // themes.
                    label: Text(
                      l10n.translate('quran_word_by_word'),
                      style: TextStyle(
                        color: _wordByWord ? Colors.white : null,
                      ),
                    ),
                    selected: _wordByWord,
                    showCheckmark: false,
                    onSelected: _setWordByWord,
                  ),
                  if (loading) ...[
                    SizedBox(width: 12.w),
                    SizedBox.square(
                      dimension: 18.r,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
              if (failed)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.translate('quran_word_by_word_error'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(_loadWords),
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTranslationList(
    List<Ayah> ayahs,
    Widget header,
    Map<int, List<QuranWord>>? words, {
    bool settled = true,
  }) {
    final headerCount = 1;
    final target = widget.initialAyah;
    if (!_scrolledToInitial &&
        settled &&
        target != null &&
        target > 1 &&
        target <= ayahs.length) {
      _scrolledToInitial = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollToInitial(
          ayahs.length + headerCount,
          target - 1 + headerCount,
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: AppSpacing.only(start: 20, end: 20, top: 8, bottom: 40),
      itemCount: ayahs.length + headerCount,
      itemBuilder: (context, index) {
        if (index == 0) return header;
        final ayah = ayahs[index - headerCount];
        // Keyed by the global ayah number: unique even in a para, where
        // several surahs each have an ayah 1.
        return Padding(
          key: _keyFor(ayah.number),
          padding: EdgeInsetsDirectional.only(bottom: AppSpacing.vLg),
          child:
              _isJuz && ayah.numberInSurah == 1
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BlocBuilder<SettingsBloc, SettingsState>(
                        buildWhen: (p, c) => p.quranFontSize != c.quranFontSize,
                        builder:
                            (context, settings) => SurahStartBanner(
                              ayah: ayah,
                              fontSize: settings.quranFontSize.sp,
                            ),
                      ),
                      SizedBox(height: AppSpacing.vSm),
                      _buildAyah(context, ayah, words?[ayah.number]),
                    ],
                  )
                  : _buildAyah(context, ayah, words?[ayah.number]),
        );
      },
    );
  }

  Widget _buildAyah(BuildContext context, Ayah ayah, List<QuranWord>? words) {
    final l10n = context.l10n;
    final audioService = sl<AudioService>();
    final ayahMediaId = 'ayah_${_surahNo(ayah)}_${ayah.numberInSurah}';
    final transMediaId = 'trans_${_surahNo(ayah)}_${ayah.numberInSurah}';
    final verseId = '${_surahNo(ayah)}:${ayah.numberInSurah}';
    final highlighted = widget.initialAyah == ayah.numberInSurah;
    final lang = _translationLang;

    return AppCard(
      border:
          highlighted
              ? Border.all(
                color: AppColors.secondaryGold.withValues(alpha: 0.6),
              )
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              NumberBadge(ayah.numberInSurah, size: 34.r),
              const Spacer(),
              BlocBuilder<PulseBloc, PulseState>(
                builder: (context, state) {
                  final isSaved =
                      state is PulseLoaded &&
                      state.savedVerses.any((v) => v.id == verseId);
                  return IconButton(
                    tooltip:
                        isSaved ? l10n.remove_saved_verse : l10n.save_verse,
                    icon: Icon(
                      isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color:
                          isSaved
                              ? AppColors.secondaryGold
                              : AppColors.textSecondary,
                      size: 22.sp,
                    ),
                    onPressed: () => _toggleSave(ayah, isSaved),
                  );
                },
              ),
              StreamBuilder<AudioStatus>(
                stream: audioService.statusStream,
                initialData: audioService.status,
                builder: (context, snapshot) {
                  final status = snapshot.data ?? AudioStatus.idle;
                  final isPlaying = status.isPlayingMedia(ayahMediaId);
                  final isTransPlaying = status.isPlayingMedia(transMediaId);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: AppColors.secondaryGold,
                          size: 24.sp,
                        ),
                        tooltip: isPlaying ? l10n.pause : l10n.play,
                        onPressed:
                            ayah.audio == null
                                ? null
                                : () {
                                  QuranLastRead.save(
                                    _surahNo(ayah),
                                    ayah.numberInSurah,
                                  );
                                  audioService.playUrl(
                                    ayah.audio!,
                                    title:
                                        '${_surahName(ayah)} : ${l10n.ayah} ${ayah.numberInSurah}',
                                    mediaId: ayahMediaId,
                                  );
                                },
                      ),
                      IconButton(
                        icon: Icon(
                          isTransPlaying
                              ? Icons.stop_circle_outlined
                              : Icons.record_voice_over_outlined,
                          color:
                              isTransPlaying
                                  ? AppColors.secondaryGold
                                  : AppColors.textSecondary,
                          size: 22.sp,
                        ),
                        tooltip:
                            isTransPlaying
                                ? l10n.stop
                                : l10n.listen_translation,
                        onPressed:
                            (ayah.translation ?? '').isEmpty
                                ? null
                                : () {
                                  if (isTransPlaying) {
                                    audioService.stop();
                                    return;
                                  }
                                  final title =
                                      '${l10n.translation}: ${l10n.ayah} ${ayah.numberInSurah}';
                                  // Prefer a person reading the translation
                                  // (e.g. Urdu by Shamshad Ali Khan); fall back
                                  // to the phone's text-to-speech.
                                  final url =
                                      QuranRepository.translationAudioUrl(
                                        lang,
                                        ayah.number,
                                      );
                                  if (url != null) {
                                    audioService.playUrl(
                                      url,
                                      title: title,
                                      artist:
                                          QuranRepository.translationReciter(
                                            lang,
                                          ),
                                      mediaId: transMediaId,
                                    );
                                  } else {
                                    audioService.playTts(
                                      ayah.translation!,
                                      title: title,
                                      mediaId: transMediaId,
                                      languageCode: lang,
                                    );
                                  }
                                },
                      ),
                    ],
                  );
                },
              ),
              IconButton(
                tooltip: l10n.translate('quran_tafsir'),
                onPressed: () => _openTafsir(ayah),
                icon: Icon(
                  Icons.auto_stories_outlined,
                  color: AppColors.textSecondary,
                  size: 22.sp,
                ),
              ),
              IconButton(
                tooltip: l10n.share,
                onPressed: () => _share(ayah),
                icon: Icon(
                  Icons.share_outlined,
                  color: AppColors.textSecondary,
                  size: 22.sp,
                ),
              ),
            ],
          ),
          ..._topMarks(context, ayah),
          SizedBox(height: AppSpacing.vMd),
          BlocBuilder<SettingsBloc, SettingsState>(
            buildWhen: (p, c) => p.quranFontSize != c.quranFontSize,
            builder:
                (context, settingsState) =>
                    words != null && words.isNotEmpty
                        ? WordByWordView(
                          words: words,
                          // A little smaller than running text: each word
                          // sits in its own cell.
                          fontSize: settingsState.quranFontSize.sp * 0.85,
                          meaningIsLtr: isLtrLanguage(
                            WordByWordRepository.languageFor(lang),
                          ),
                        )
                        : ArabicText(
                          ayah.text,
                          fontSize: settingsState.quranFontSize.sp,
                          height: 2.2,
                        ),
          ),
          if ((ayah.translation ?? '').isNotEmpty) ...[
            SizedBox(height: AppSpacing.vMd),
            TranslationText(ayah.translation!, isLtr: isLtrLanguage(lang)),
          ],
          if (QuranMarks.of(ayah.number).rukuEnd) _rukuEnd(context),
        ],
      ),
    );
  }

  /// Chips above an ayah: para start, para quarter and sajda.
  List<Widget> _topMarks(BuildContext context, Ayah ayah) {
    final l10n = context.l10n;
    final marks = QuranMarks.of(ayah.number);
    final juz = marks.juzStart;
    final chips = <Widget>[
      // In para mode the header already says which para this is.
      if (juz != null && !_isJuz)
        _markChip(Icons.bookmark_outline, l10n.juzN(juz)),
      if (marks.quarter != null)
        _markChip(Icons.pie_chart_outline_rounded, switch (marks.quarter!) {
          JuzQuarter.quarter => l10n.mark_quarter,
          JuzQuarter.half => l10n.mark_half,
          JuzQuarter.threeQuarters => l10n.mark_three_quarters,
        }),
      if (marks.sajda) _markChip(null, '۩  ${l10n.mark_sajda}'),
    ];
    if (chips.isEmpty) return const [];
    return [
      SizedBox(height: AppSpacing.vSm),
      Wrap(spacing: 6.w, runSpacing: 4.h, children: chips),
    ];
  }

  Widget _markChip(IconData? icon, String label) {
    final gold = AppColors.secondaryGold;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: gold.withValues(alpha: 0.6)),
        color: gold.withValues(alpha: 0.08),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14.sp, color: gold),
            SizedBox(width: 4.w),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: gold,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// "ع End of ruku" line under the last ayah of a ruku.
  Widget _rukuEnd(BuildContext context) {
    final gold = AppColors.secondaryGold;
    return Padding(
      padding: EdgeInsetsDirectional.only(top: AppSpacing.vSm),
      child: Row(
        children: [
          Expanded(child: Divider(color: gold.withValues(alpha: 0.35))),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8.w),
            child: Text(
              'ع  ${context.l10n.mark_ruku_end}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: gold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(child: Divider(color: gold.withValues(alpha: 0.35))),
        ],
      ),
    );
  }
}

/// Top card of a para: its number, Arabic name, range and ayah count.
class _JuzHeader extends StatelessWidget {
  const _JuzHeader({required this.juz, required this.ayahs});

  final int juz;
  final List<Ayah> ayahs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    String ref(Ayah a) => '${a.surahEnglishName ?? ''} ${a.numberInSurah}';
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppSpacing.vLg),
      child: AppCard(
        blur: true,
        border: Border.all(color: AppColors.brass, width: 1.2),
        child: Column(
          children: [
            ArabicText(
              QuranMarks.juzNames[juz - 1],
              textAlign: TextAlign.center,
              fontSize: 26.sp,
              color: AppColors.secondaryGold,
            ),
            Text(
              l10n.juzN(juz),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            if (ayahs.isNotEmpty) ...[
              SizedBox(height: AppSpacing.vXs),
              Text(
                '${l10n.paraRange(ref(ayahs.first), ref(ayahs.last))} • '
                '${l10n.ayahsCount(ayahs.length)}',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({
    required this.surah,
    required this.showBismillah,
    required this.textTheme,
  });

  final Surah surah;
  final bool showBismillah;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = surah.revelationType.toLowerCase();
    final revelation = type.startsWith('med') ? l10n.medinan : l10n.meccan;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppSpacing.vLg),
      child: AppCard(
        blur: true,
        border: Border.all(color: AppColors.brass, width: 1.2),
        child: Column(
          children: [
            Text(
              surah.englishNameTranslation,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            SizedBox(height: AppSpacing.vXs),
            Text(
              '$revelation • ${surah.numberOfAyahs} ${l10n.ayahs}',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (showBismillah) ...[
              Divider(height: AppSpacing.vXl),
              ArabicText(
                'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                textAlign: TextAlign.center,
                fontSize: 24.sp,
                color: AppColors.secondaryGold,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
