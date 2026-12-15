import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/localization/app_localizations.dart';
import '../../data/repositories/khatam_repository.dart';
import '../../domain/entities/surah.dart';
import '../../injection_container.dart';
import '../widgets/widgets.dart';
import 'surah_detail_page.dart';

/// The user's khatams on the Quran screen: each keeps its own place, e.g.
/// regular reading in para 18 and a Ramadan khatam from the beginning.
class KhatamSection extends StatelessWidget {
  const KhatamSection({super.key, required this.surahs, this.onReturn});

  final List<Surah> surahs;

  /// Called after coming back from reading (the last-read card refreshes).
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    if (!sl.isRegistered<KhatamRepository>() || surahs.isEmpty) {
      return const SizedBox.shrink();
    }
    final repo = sl<KhatamRepository>();
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final l10n = context.l10n;
        final khatams = repo.all;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: SectionHeader(
                    title: l10n.translate('khatam_title'),
                    icon: Icons.bookmarks_outlined,
                  ),
                ),
                if (repo.canAdd)
                  TextButton.icon(
                    onPressed: () => _add(context, repo),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(l10n.translate('khatam_new')),
                  ),
              ],
            ),
            if (khatams.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 2.h, bottom: 4.h),
                child: Text(
                  l10n.translate('khatam_empty'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            for (final k in khatams) ...[
              SizedBox(height: AppSpacing.vSm),
              _KhatamCard(
                khatam: k,
                surahName: _surahName(k.surah),
                onTap: () => _continue(context, repo, k),
                onRename: () => _rename(context, repo, k),
                onDelete: () => _delete(context, repo, k),
              ),
            ],
          ],
        );
      },
    );
  }

  Surah? _surah(int number) {
    for (final s in surahs) {
      if (s.number == number) return s;
    }
    return null;
  }

  String _surahName(int number) =>
      _surah(number)?.englishName ?? '$number';

  Future<void> _continue(
    BuildContext context,
    KhatamRepository repo,
    Khatam k,
  ) async {
    final place = await repo.resume(k.id);
    if (place == null || !context.mounted) return;
    final (number, ayah) = place;
    final surah = _surah(number);
    if (surah == null) return;
    if (k.finished) {
      showAppSnackBar(
        context,
        context.l10n.translate('khatam_completed'),
        type: SnackType.success,
      );
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => SurahDetailPage(
              surah: surah,
              initialAyah: ayah,
              khatamId: k.id,
            ),
      ),
    );
    onReturn?.call();
  }

  Future<void> _add(BuildContext context, KhatamRepository repo) async {
    final last = QuranLastRead.load();
    final result = await showDialog<(String, bool)>(
      context: context,
      builder:
          (_) => _KhatamDialog(
            title: context.l10n.translate('khatam_new'),
            initialName: '',
            lastRead:
                last == null
                    ? null
                    : '${_surahName(last.surah)}, '
                        '${context.l10n.ayah} ${last.ayah}',
          ),
    );
    if (result == null) return;
    final (name, fromLastRead) = result;
    if (fromLastRead && last != null) {
      await repo.add(name, surah: last.surah, ayah: last.ayah);
    } else {
      await repo.add(name);
    }
  }

  Future<void> _rename(
    BuildContext context,
    KhatamRepository repo,
    Khatam k,
  ) async {
    final result = await showDialog<(String, bool)>(
      context: context,
      builder:
          (_) => _KhatamDialog(
            title: context.l10n.translate('khatam_rename'),
            initialName: k.name,
          ),
    );
    if (result != null) await repo.rename(k.id, result.$1);
  }

  Future<void> _delete(
    BuildContext context,
    KhatamRepository repo,
    Khatam k,
  ) async {
    final l10n = context.l10n;
    final ok = await showConfirmDialog(
      context,
      title: l10n.translate('khatam_delete_title'),
      message: l10n
          .translate('khatam_delete_message')
          .replaceAll('{name}', k.name),
      confirmLabel: l10n.translate('khatam_delete'),
      destructive: true,
    );
    if (ok) await repo.remove(k.id);
  }
}

class _KhatamCard extends StatelessWidget {
  const _KhatamCard({
    required this.khatam,
    required this.surahName,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  final Khatam khatam;
  final String surahName;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final percent = (khatam.progress * 100).floor();
    final place =
        khatam.finished
            ? l10n.translate('khatam_finished')
            : '${l10n.juzN(khatam.juz)} • $surahName, '
                '${l10n.ayah} ${khatam.ayah}';
    return AppCard(
      onTap: onTap,
      padding: AppSpacing.all(14),
      semanticLabel: '${khatam.name}: $place, $percent%',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.bookmark_rounded,
                color: AppColors.secondaryGold,
                size: 20.sp,
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  khatam.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (khatam.completed > 0)
                Padding(
                  padding: EdgeInsetsDirectional.only(end: 4.w),
                  child: Text(
                    l10n
                        .translate('khatam_completed_count')
                        .replaceAll('{n}', '${khatam.completed}'),
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryGold,
                    ),
                  ),
                ),
              SizedBox(
                width: 32.r,
                height: 32.r,
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  iconSize: 20.sp,
                  tooltip: l10n.translate('khatam_options'),
                  onSelected:
                      (v) => v == 'rename' ? onRename() : onDelete(),
                  itemBuilder:
                      (_) => [
                        PopupMenuItem(
                          value: 'rename',
                          child: Text(l10n.translate('khatam_rename')),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(l10n.translate('khatam_delete')),
                        ),
                      ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.vXs),
          Text(
            place,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: AppSpacing.vSm),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4.r),
                  child: LinearProgressIndicator(
                    value: khatam.progress,
                    minHeight: 6.h,
                    color: AppColors.secondaryGold,
                    backgroundColor: AppColors.secondaryGold.withValues(
                      alpha: 0.15,
                    ),
                  ),
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              Text(
                '$percent%',
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.secondaryGold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Name (and, for a new khatam, where to start). Pops (name, fromLastRead).
class _KhatamDialog extends StatefulWidget {
  const _KhatamDialog({
    required this.title,
    required this.initialName,
    this.lastRead,
  });

  final String title;
  final String initialName;

  /// "Al-Kahf, Ayah 10": offered as a starting point (new khatams only).
  final String? lastRead;

  @override
  State<_KhatamDialog> createState() => _KhatamDialogState();
}

class _KhatamDialogState extends State<_KhatamDialog> {
  late final _controller = TextEditingController(text: widget.initialName);
  bool _fromLastRead = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = KhatamRepository.cleanName(_controller.text);
    if (name.isEmpty) return;
    Navigator.of(context).pop((name, _fromLastRead));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lastRead = widget.lastRead;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: KhatamRepository.maxNameLength,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: l10n.translate('khatam_name_hint'),
              ),
            ),
            if (lastRead != null)
              RadioGroup<bool>(
                groupValue: _fromLastRead,
                onChanged: (v) => setState(() => _fromLastRead = v ?? false),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: false,
                      title: Text(l10n.translate('khatam_start_beginning')),
                    ),
                    RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: Text(l10n.translate('khatam_start_last_read')),
                      subtitle: Text(lastRead),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: dialogActionStyle(),
          onPressed: _submit,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
