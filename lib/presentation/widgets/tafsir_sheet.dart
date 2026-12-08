import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/app_localizations.dart';
import '../../data/repositories/tafsir_repository.dart';
import '../../injection_container.dart';
import 'widgets.dart';

/// Tafsir of ayah [surah]:[ayah] in a tall bottom sheet, with a choice of
/// tafsir (remembered). [language] picks the default (the translation's).
Future<void> showTafsirSheet(
  BuildContext context, {
  required int surah,
  required int ayah,
  required String title,
  required String language,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder:
      (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder:
            (context, controller) => TafsirView(
              surah: surah,
              ayah: ayah,
              title: title,
              language: language,
              scrollController: controller,
            ),
      ),
);

class TafsirView extends StatefulWidget {
  const TafsirView({
    super.key,
    required this.surah,
    required this.ayah,
    required this.title,
    required this.language,
    this.scrollController,
  });

  final int surah;
  final int ayah;
  final String title;
  final String language;
  final ScrollController? scrollController;

  static const prefKey = 'quran_tafsir_id';

  @override
  State<TafsirView> createState() => _TafsirViewState();
}

class _TafsirViewState extends State<TafsirView> {
  late TafsirSource _source;
  late Future<String> _text;

  SharedPreferences? get _prefs =>
      sl.isRegistered<SharedPreferences>() ? sl<SharedPreferences>() : null;

  @override
  void initState() {
    super.initState();
    final saved = _prefs?.getInt(TafsirView.prefKey);
    _source =
        (saved == null ? null : TafsirRepository.byId(saved)) ??
        TafsirRepository.defaultFor(widget.language);
    _load();
  }

  void _load() {
    _text = sl<TafsirRepository>().tafsir(
      _source.id,
      widget.surah,
      widget.ayah,
    );
  }

  void _select(TafsirSource s) {
    if (s.id == _source.id) return;
    _prefs?.setInt(TafsirView.prefKey, s.id);
    setState(() {
      _source = s;
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final rtl = _source.language != 'en';
    return ListView(
      controller: widget.scrollController,
      padding: AppSpacing.only(start: 20, end: 20, top: 8, bottom: 32),
      children: [
        Text(
          '${l10n.translate('quran_tafsir')} · ${widget.title}',
          style: theme.textTheme.titleMedium,
        ),
        SizedBox(height: AppSpacing.vSm),
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: [
            for (final s in TafsirRepository.sources)
              ChoiceChip(
                label: Text(
                  s.name,
                  style: TextStyle(
                    color: s.id == _source.id ? Colors.white : null,
                  ),
                ),
                selected: s.id == _source.id,
                showCheckmark: false,
                onSelected: (_) => _select(s),
              ),
          ],
        ),
        SizedBox(height: AppSpacing.vMd),
        FutureBuilder<String>(
          future: _text,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 40.h),
                child: const Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return StateView.error(
                icon: Icons.cloud_off_rounded,
                message: l10n.translate('quran_tafsir_error'),
                onRetry: () => setState(_load),
              );
            }
            final text = snapshot.data ?? '';
            return Text(
              text.isEmpty ? l10n.translate('quran_tafsir_empty') : text,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontSize: 16.sp,
                height: rtl ? 2.0 : 1.6,
                color:
                    text.isEmpty ? AppColors.textSecondary : AppColors.textMain,
              ),
            );
          },
        ),
      ],
    );
  }
}
