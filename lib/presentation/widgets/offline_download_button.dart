import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/offline_audio.dart';
import '../../core/theme/app_colors.dart';
import 'app_snackbar.dart';

/// App bar button that downloads a surah's recitation (and translation
/// voice) for offline listening, shows its progress, and offers to delete
/// it once downloaded.
class OfflineDownloadButton extends StatelessWidget {
  const OfflineDownloadButton({
    super.key,
    required this.downloads,
    required this.surah,
    this.translationLang,
  });

  final OfflineAudio downloads;
  final int surah;
  final String? translationLang;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        if (downloads.isDownloaded(surah, translationLang: translationLang)) {
          return IconButton(
            icon: Icon(
              Icons.download_done_rounded,
              color: AppColors.secondaryGold,
            ),
            tooltip: l10n.translate('offline_downloaded'),
            onPressed: () => _confirmDelete(context),
          );
        }
        if (downloads.isPending(surah)) {
          final active = downloads.currentSurah == surah;
          return IconButton(
            tooltip: l10n.translate(
              active ? 'offline_downloading' : 'offline_waiting',
            ),
            onPressed: null,
            icon: SizedBox(
              width: 20.r,
              height: 20.r,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                value:
                    active && downloads.currentProgress > 0
                        ? downloads.currentProgress
                        : null,
              ),
            ),
          );
        }
        return IconButton(
          icon: const Icon(Icons.download_for_offline_outlined),
          tooltip: l10n.translate('offline_download_surah'),
          onPressed: () => _download(context),
        );
      },
    );
  }

  Future<void> _download(BuildContext context) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await downloads.downloadSurah(surah, translationLang: translationLang);
    if (!context.mounted || messenger == null) return;
    if (downloads.isDownloaded(surah, translationLang: translationLang)) {
      showAppSnackBar(
        context,
        l10n.translate('offline_surah_done'),
        type: SnackType.success,
      );
    } else if (downloads.lastFailed) {
      showAppSnackBar(
        context,
        l10n.translate('offline_failed'),
        type: SnackType.error,
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = context.l10n;
    final delete = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            icon: Icon(
              Icons.download_done_rounded,
              color: AppColors.secondaryGold,
            ),
            title: Text(l10n.translate('offline_downloaded')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(l10n.translate('offline_delete_surah')),
              ),
            ],
          ),
    );
    if (delete == true) await downloads.deleteSurah(surah);
  }
}
