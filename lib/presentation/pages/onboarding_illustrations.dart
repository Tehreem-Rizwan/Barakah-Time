import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_fonts.dart';
import '../widgets/islamic_ornament.dart';

/// The picture at the top of each onboarding slide: a small preview of the
/// feature (not a screenshot, so it follows the theme and language), set in
/// a turquoise mihrab arch with the star pattern used on Home.
enum OnboardingArt { prayer, quran, dhikr, privacy }

/// Decorative only: hidden from screen readers (the slide text says it all).
class OnboardingIllustration extends StatelessWidget {
  const OnboardingIllustration({
    super.key,
    required this.art,
    required this.width,
    required this.height,
  });

  final OnboardingArt art;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final radius = archRadius(
      width: width,
      archHeight: width * 0.42,
      bottom: 28,
    );
    // Previews are laid out at a fixed design size and scaled to fit, so
    // they look the same on every screen and text size.
    final Widget preview = switch (art) {
      OnboardingArt.prayer => const _PrayerPreview(),
      OnboardingArt.quran => const _QuranPreview(),
      OnboardingArt.dhikr => const _DhikrPreview(),
      OnboardingArt.privacy => const _PrivacyPreview(),
    };
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: AppColors.brass.withValues(alpha: 0.7),
              width: 1.5,
            ),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.emeraldDeep, AppColors.primaryEmerald],
            ),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const CustomPaint(
                  painter: IslamicPatternPainter(opacity: 0.16, cell: 34),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    width * 0.09,
                    width * 0.3,
                    width * 0.09,
                    width * 0.09,
                  ),
                  child: FittedBox(child: preview),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ivory card floating on the arch.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.width = 230});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.cardDark,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.brass.withValues(alpha: 0.5)),
      boxShadow: const [
        BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8)),
      ],
    ),
    child: child,
  );
}

/// Grey line standing in for text.
class _Line extends StatelessWidget {
  const _Line({required this.widthFactor});
  final double widthFactor;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: widthFactor,
    child: Container(
      height: 7,
      decoration: BoxDecoration(
        color: AppColors.textTertiary.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  );
}

class _PrayerPreview extends StatelessWidget {
  const _PrayerPreview();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final rows = [
      (l10n.fajr, '05:12', false),
      (l10n.dhuhr, '12:30', false),
      (l10n.asr, '15:45', true),
      (l10n.maghrib, '18:20', false),
      (l10n.isha, '19:45', false),
    ];
    return _Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_active_rounded,
                size: 16,
                color: AppColors.secondaryGold,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.next_prayer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final (name, time, active) in rows)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: active ? AppColors.secondaryGold : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: active ? AppColors.onGold : AppColors.textMain,
                        fontWeight: active ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                  if (active) ...[
                    Icon(
                      Icons.volume_up_rounded,
                      size: 16,
                      color: AppColors.onGold,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    time,
                    textDirection: TextDirection.ltr,
                    style: text.bodyMedium?.copyWith(
                      color:
                          active ? AppColors.onGold : AppColors.textSecondary,
                      fontWeight: active ? FontWeight.w700 : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

class _QuranPreview extends StatelessWidget {
  const _QuranPreview();

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppFonts.amiri(
              TextStyle(
                fontSize: 22,
                height: 1.9,
                color: AppColors.textMain,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _Line(widthFactor: 1),
          const SizedBox(height: 6),
          const _Line(widthFactor: 0.7),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.secondaryGold,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: AppColors.onGold,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: 0.4,
                    minHeight: 4,
                    color: AppColors.secondaryGold,
                    backgroundColor: AppColors.glassFill,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _GoalRing(value: 0.7, label: '7'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Daily-goal ring with the streak count and a flame.
class _GoalRing extends StatelessWidget {
  const _GoalRing({required this.value, required this.label});
  final double value;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 42,
    height: 42,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox.expand(
          child: CircularProgressIndicator(
            value: value,
            strokeWidth: 4,
            strokeCap: StrokeCap.round,
            color: AppColors.brass,
            backgroundColor: AppColors.glassFill,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_fire_department_rounded,
              size: 13,
              color: AppColors.brassDeep,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textMain,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _DhikrPreview extends StatelessWidget {
  const _DhikrPreview();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _Card(
      width: 210,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: 33 / 99,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    color: AppColors.secondaryGold,
                    backgroundColor: AppColors.glassFill,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '33',
                      style: text.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMain,
                      ),
                    ),
                    Text(
                      '/ 99',
                      textDirection: TextDirection.ltr,
                      style: text.labelSmall?.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'سُبْحَانَ ٱللَّٰهِ',
            textDirection: TextDirection.rtl,
            style: AppFonts.amiri(
              TextStyle(fontSize: 20, height: 1.7, color: AppColors.textMain),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final icon in const [
                Icons.wb_sunny_outlined,
                Icons.auto_awesome_outlined,
                Icons.volunteer_activism_outlined,
              ])
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.glassFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 18, color: AppColors.secondaryGold),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrivacyPreview extends StatelessWidget {
  const _PrivacyPreview();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            color: AppColors.cardDark,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.brass, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            Icons.verified_user_rounded,
            size: 60,
            color: AppColors.secondaryGold,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final icon in const [
              Icons.person_off_outlined,
              Icons.lock_outline_rounded,
              Icons.location_on_outlined,
            ])
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardDark,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.brass.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: AppColors.secondaryGold),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppColors.success,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
