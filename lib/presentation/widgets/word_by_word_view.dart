import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/theme/app_colors.dart';
import '../../data/repositories/word_by_word_repository.dart';
import 'arabic_text.dart';

/// An ayah as word cells, right to left: each Arabic word with its meaning
/// underneath (lafzi / word-by-word translation).
class WordByWordView extends StatelessWidget {
  const WordByWordView({
    super.key,
    required this.words,
    required this.fontSize,
    required this.meaningIsLtr,
  });

  final List<QuranWord> words;

  /// Size of the Arabic words (pass an `.sp` value).
  final double fontSize;

  /// English / Turkish meanings read left to right.
  final bool meaningIsLtr;

  @override
  Widget build(BuildContext context) {
    final meaningStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontSize: 12.sp,
      height: 1.35,
      color: AppColors.textSecondary,
    );
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 6.w,
          runSpacing: 10.h,
          children: [
            for (final w in words)
              ConstrainedBox(
                // Long meanings wrap instead of stretching one cell across
                // the line.
                constraints: BoxConstraints(maxWidth: 120.w),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryGold.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ArabicText(
                        w.arabic,
                        fontSize: fontSize,
                        height: 1.8,
                        textAlign: TextAlign.center,
                      ),
                      if (w.meaning.isNotEmpty)
                        Text(
                          w.meaning,
                          textAlign: TextAlign.center,
                          textDirection:
                              meaningIsLtr
                                  ? TextDirection.ltr
                                  : TextDirection.rtl,
                          style: meaningStyle,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
