import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/offline_audio.dart';
import '../../data/repositories/quran_repository.dart';
import '../../domain/entities/surah.dart';
import '../../injection_container.dart';
import '../widgets/widgets.dart';
import 'surah_detail_page.dart';

/// Settings → Offline audio: download the whole Quran recitation (and the
/// translation voice), see the space used, stop, or delete downloads.
/// Single surahs are downloaded from the surah page.
class OfflineAudioPage extends StatefulWidget {
  const OfflineAudioPage({
    super.key,
    required this.downloads,
    this.prefs,
    this.loadSurahs,
  });

  final OfflineAudio downloads;
  final SharedPreferences? prefs;

  /// Surah names for the downloaded list. Defaults to the app's Quran.
  final Future<List<Surah>> Function()? loadSurahs;

  /// Remembers the "include translation voice" switch.
  static const withTranslationKey = 'offline_audio_with_translation';

  @override
  State<OfflineAudioPage> createState() => _OfflineAudioPageState();
}

class _OfflineAudioPageState extends State<OfflineAudioPage> {
  late bool _withTranslation =
      widget.prefs?.getBool(OfflineAudioPage.withTranslationKey) ?? false;
  late Future<int> _size = widget.downloads.sizeBytes();
  late final Future<Map<int, Surah>> _surahs = _loadSurahs();
  final _surahSizes = <int, Future<int>>{};
  bool _wasBusy = false;

  Future<Map<int, Surah>> _loadSurahs() async {
    try {
      final load =
          widget.loadSurahs ??
          (sl.isRegistered<QuranRepository>()
              ? sl<QuranRepository>().getSurahs
              : null);
      final list = await load?.call() ?? const <Surah>[];
      return {for (final s in list) s.number: s};
    } catch (_) {
      return const {};
    }
  }

  Future<int> _surahSize(int surah) =>
      _surahSizes[surah] ??= _downloads.surahSizeBytes(surah);

  OfflineAudio get _downloads => widget.downloads;

  @override
  void initState() {
    super.initState();
    _wasBusy = _downloads.isBusy;
    _downloads.addListener(_onChange);
  }

  @override
  void dispose() {
    _downloads.removeListener(_onChange);
    super.dispose();
  }

  /// Refreshes the space used when a download finishes or stops.
  void _onChange() {
    final busy = _downloads.isBusy;
    if (_wasBusy && !busy && mounted) {
      setState(() {
        _size = _downloads.sizeBytes();
        _surahSizes.clear();
      });
    }
    _wasBusy = busy;
  }

  /// App language, when its translation is read aloud by a person.
  String? _voiceLang(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return QuranRepository.translationAudioUrl(lang, 1) == null ? null : lang;
  }

  static String _formatSize(int bytes) {
    if (bytes >= 1 << 30) {
      return '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';
    }
    return '${(bytes / (1 << 20)).toStringAsFixed(bytes < 10 << 20 ? 1 : 0)} MB';
  }

  Future<void> _downloadAll(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            icon: Icon(Icons.wifi_rounded, color: AppColors.secondaryGold),
            title: Text(l10n.translate('offline_download_all')),
            content: Text(l10n.translate('offline_download_all_warning')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                ),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                style: dialogActionStyle(),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l10n.translate('offline_download')),
              ),
            ],
          ),
    );
    if (ok != true || !context.mounted) return;
    final lang = _withTranslation ? _voiceLang(context) : null;
    await _downloads.downloadAll(translationLang: lang);
    if (!context.mounted) return;
    if (_downloads.lastFailed) {
      showAppSnackBar(
        context,
        l10n.translate('offline_failed'),
        type: SnackType.error,
      );
    }
  }

  Future<void> _deleteAll(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(l10n.translate('offline_delete_all')),
            content: Text(l10n.translate('offline_delete_all_confirm')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(l10n.translate('offline_delete')),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await _downloads.deleteAll();
    if (mounted) setState(() => _size = _downloads.sizeBytes());
  }

  Future<void> _deleteSurah(
    BuildContext context,
    String name,
    int surah,
  ) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(name),
            content: Text(l10n.translate('offline_delete_surah_confirm')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(l10n.translate('offline_delete')),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await _downloads.deleteSurah(surah);
    if (mounted) {
      setState(() {
        _size = _downloads.sizeBytes();
        _surahSizes.remove(surah);
      });
    }
  }

  /// One downloaded surah: tap to open it, or delete it.
  Widget _surahRow(BuildContext context, int number, Surah? surah) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final name = surah?.englishName ?? '$number';
    return AppCard(
      padding: EdgeInsets.zero,
      // Own Material, so the tap ripple shows on the card.
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap:
              surah == null
                  ? null
                  : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SurahDetailPage(surah: surah),
                    ),
                  ),
          leading: CircleAvatar(
            radius: 16.r,
            backgroundColor: AppColors.glassFill,
            child: Text(
              '$number',
              style: text.labelMedium?.copyWith(
                color: AppColors.secondaryGold,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(name, style: text.titleSmall),
          subtitle: FutureBuilder<int>(
            future: _surahSize(number),
            builder:
                (context, snapshot) => Text(
                  [
                    if (surah != null) surah.name,
                    if (snapshot.hasData) _formatSize(snapshot.data!),
                  ].join(' · '),
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
          ),
          trailing: IconButton(
            tooltip: l10n.translate('offline_delete_surah'),
            icon: Icon(Icons.delete_outline_rounded, color: AppColors.error),
            onPressed:
                _downloads.isBusy
                    ? null
                    : () => _deleteSurah(context, name, number),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final voiceLang = _voiceLang(context);
    return AppScaffold(
      title: l10n.translate('offline_audio_title'),
      body: ListenableBuilder(
        listenable: _downloads,
        builder: (context, _) {
          final count = _downloads.downloadedCount;
          final busy = _downloads.isBusy;
          final allDone =
              count == OfflineAudio.totalSurahs &&
              (!_withTranslation ||
                  List.generate(OfflineAudio.totalSurahs, (i) => i + 1).every(
                    (s) =>
                        _downloads.isDownloaded(s, translationLang: voiceLang),
                  ));
          return ListView(
            padding: AppSpacing.page,
            children: [
              AppCard(
                padding: AppSpacing.card,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.download_for_offline_outlined,
                          color: AppColors.secondaryGold,
                          size: 28.sp,
                        ),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            l10n
                                .translate('offline_count')
                                .replaceAll('{n}', '$count'),
                            style: text.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSpacing.vSm),
                    ClipRRect(
                      borderRadius: AppRadius.pillAll,
                      child: LinearProgressIndicator(
                        minHeight: 6,
                        value:
                            busy
                                ? _downloads.jobProgress
                                : count / OfflineAudio.totalSurahs,
                        backgroundColor: AppColors.glassFill,
                      ),
                    ),
                    SizedBox(height: AppSpacing.vSm),
                    if (busy && _downloads.currentSurah != null)
                      Text(
                        l10n
                            .translate('offline_progress')
                            .replaceAll('{surah}', '${_downloads.currentSurah}')
                            .replaceAll(
                              '{percent}',
                              '${(_downloads.currentProgress * 100).round()}',
                            ),
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      FutureBuilder<int>(
                        future: _size,
                        builder:
                            (context, snapshot) => Text(
                              l10n
                                  .translate('offline_storage')
                                  .replaceAll(
                                    '{size}',
                                    _formatSize(snapshot.data ?? 0),
                                  ),
                              style: text.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: AppSpacing.vLg),
              if (voiceLang != null) ...[
                AppCard(
                  padding: EdgeInsets.zero,
                  child: ActionTile(
                    icon: Icons.record_voice_over_outlined,
                    title: l10n.translate('offline_include_translation'),
                    subtitle: l10n.translate(
                      'offline_include_translation_desc',
                    ),
                    enabled: !busy,
                    onTap: () => _setWithTranslation(!_withTranslation),
                    trailing: Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: _withTranslation,
                        onChanged: busy ? null : _setWithTranslation,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: AppSpacing.vLg),
              ],
              if (busy)
                SecondaryButton(
                  label: l10n.stop,
                  icon: Icons.stop_rounded,
                  onPressed: _downloads.cancel,
                )
              else
                PrimaryButton(
                  label: l10n.translate('offline_download_all'),
                  icon: Icons.download_rounded,
                  onPressed: allDone ? null : () => _downloadAll(context),
                ),
              if (count > 0 && !busy) ...[
                SizedBox(height: AppSpacing.vMd),
                Center(
                  child: TextButton.icon(
                    onPressed: () => _deleteAll(context),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(l10n.translate('offline_delete_all')),
                  ),
                ),
              ],
              if (count > 0) ...[
                SizedBox(height: AppSpacing.vLg),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.translate('offline_downloaded_list'),
                    style: text.titleMedium?.copyWith(
                      color: AppColors.secondaryGold,
                    ),
                  ),
                ),
                SizedBox(height: AppSpacing.vSm),
                FutureBuilder<Map<int, Surah>>(
                  future: _surahs,
                  builder: (context, snapshot) {
                    final names = snapshot.data ?? const <int, Surah>{};
                    return Column(
                      children: [
                        for (final n in _downloads.downloadedSurahs)
                          Padding(
                            padding: EdgeInsets.only(bottom: AppSpacing.vSm),
                            child: _surahRow(context, n, names[n]),
                          ),
                      ],
                    );
                  },
                ),
              ],
              SizedBox(height: AppSpacing.vXl),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18.sp,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.translate('offline_tts_note'),
                      style: text.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _setWithTranslation(bool value) {
    setState(() => _withTranslation = value);
    widget.prefs?.setBool(OfflineAudioPage.withTranslationKey, value);
  }
}
