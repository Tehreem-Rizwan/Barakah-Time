import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/localization/app_localizations.dart';
import 'widgets.dart';

/// Languages a guide can be read in, with their own names.
const guideLangNames = {
  'ur': 'اردو',
  'en': 'English',
  'fa': 'فارسی',
  'tr': 'Türkçe',
};

/// Chips to pick the language of a guide (Namaz, Hajj): Urdu, English,
/// Persian, Turkish.
class GuideLangPicker extends StatelessWidget {
  const GuideLangPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.translate('namaz_translation_lang'),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.vSm,
        children: [
          for (final e in guideLangNames.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: e.key == selected,
              onSelected: (_) => onSelected(e.key),
            ),
        ],
      ),
    );
  }
}

/// A tinted box: an icon and heading, then one bullet per line.
class GuideInfoBox extends StatelessWidget {
  const GuideInfoBox({
    super.key,
    required this.icon,
    required this.label,
    required this.lines,
  });

  final IconData icon;
  final String label;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.glassFill,
        borderRadius: AppRadius.mdAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18.sp, color: AppColors.secondaryGold),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: text.titleSmall?.copyWith(
                    color: AppColors.secondaryGold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.vSm),
          for (final line in lines)
            Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.vXs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: text.bodyMedium),
                  Expanded(
                    child: Text(
                      line,
                      style: text.bodyMedium?.copyWith(height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
