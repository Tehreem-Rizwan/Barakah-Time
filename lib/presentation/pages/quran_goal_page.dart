import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/utils/date_labels.dart';
import '../../data/repositories/quran_reading_repository.dart';
import '../../injection_container.dart';
import '../widgets/widgets.dart';
import 'leaderboard_section.dart';
import 'main_navigation_scope.dart';
import 'quran_page.dart';

QuranReadingRepository? get _repo =>
    sl.isRegistered<QuranReadingRepository>()
        ? sl<QuranReadingRepository>()
        : null;

String _number(BuildContext context, int n) {
  try {
    return NumberFormat.decimalPattern(
      context.l10n.locale.languageCode,
    ).format(n);
  } catch (_) {
    return NumberFormat.decimalPattern('en').format(n);
  }
}

/// "3:07" for 187 seconds; "1:02:05" past an hour.
String readingClock(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

String _minutes(AppLocalizations l10n, int n) =>
    l10n.translate('quran_goal_minutes').replaceAll('{n}', '$n');

void openQuranGoal(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const QuranGoalPage(leaderboard: LeaderboardSection()),
));

/// Today's reading on the Quran screen: time against the goal, ayahs and
/// hasanat. Tap for the goal page.
class QuranTodayBar extends StatelessWidget {
  const QuranTodayBar({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = _repo;
    if (repo == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final day = repo.today;
        final goal = repo.goalMinutes;
        final progress = (day.seconds / (goal * 60)).clamp(0.0, 1.0);
        final done = day.metGoal(goal);
        Widget stat(IconData icon, String text, String label) => Semantics(
          label: label,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15.sp, color: AppColors.secondaryGold),
              SizedBox(width: 4.w),
              Text(
                text,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textMain,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
        return Padding(
          padding: AppSpacing.only(start: 20, end: 20, bottom: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(12.r),
            onTap: () => openQuranGoal(context),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 4.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 14.w,
                    runSpacing: 4.h,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      stat(
                        done
                            ? Icons.check_circle_rounded
                            : Icons.timer_outlined,
                        '${readingClock(day.seconds)} / ${_minutes(l10n, goal)}',
                        l10n.translate('quran_time'),
                      ),
                      stat(
                        Icons.menu_book_outlined,
                        _number(context, day.ayahs.length),
                        l10n.translate('quran_ayahs_read'),
                      ),
                      stat(
                        Icons.auto_awesome_rounded,
                        _number(context, day.hasanat),
                        l10n.translate('quran_hasanat'),
                      ),
                    ],
                  ),
                  SizedBox(height: 5.h),
                  ClipRRect(
                    borderRadius: AppRadius.pillAll,
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4.h,
                      backgroundColor: AppColors.brass.withValues(alpha: 0.25),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Seven circles for the last 7 days: filled when the goal was met,
/// ringed when there was some reading.
class QuranWeekDots extends StatelessWidget {
  const QuranWeekDots({super.key, required this.repo, this.size});

  final QuranReadingRepository repo;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = repo.week(now);
    final labels = lastDaysWeekdayLabels(
      context.l10n.locale.languageCode,
      now: now,
    );
    final goal = repo.goalMinutes;
    final d = size ?? 26.r;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: d,
                height: d,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      days[i].metGoal(goal)
                          ? AppColors.secondaryGold
                          : Colors.transparent,
                  border: Border.all(
                    color:
                        days[i].seconds > 0
                            ? AppColors.secondaryGold
                            : AppColors.glassStrokeStrong,
                    width: i == 6 ? 2 : 1.2,
                  ),
                ),
                child:
                    days[i].metGoal(goal)
                        ? Icon(
                          Icons.check_rounded,
                          size: d * 0.6,
                          color: AppColors.onGold,
                        )
                        : null,
              ),
              SizedBox(height: 3.h),
              Text(
                labels[i],
                style: textTheme.labelSmall?.copyWith(
                  color: i == 6 ? AppColors.textMain : AppColors.textSecondary,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Home card: today's progress, the streak and the week.
class QuranGoalCard extends StatelessWidget {
  const QuranGoalCard({super.key, this.opensGoalPage = true});

  /// False on the goal page itself.
  final bool opensGoalPage;

  @override
  Widget build(BuildContext context) {
    final repo = _repo;
    if (repo == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final now = DateTime.now();
        final day = repo.today;
        final goal = repo.goalMinutes;
        final done = day.metGoal(goal);
        final streak = repo.streak(now);
        final left = math.max(1, goal - day.minutes);
        return AppCard(
          onTap: opensGoalPage ? () => openQuranGoal(context) : null,
          padding: AppSpacing.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 54.r,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: (day.seconds / (goal * 60)).clamp(0.0, 1.0),
                            strokeWidth: 5,
                            backgroundColor: AppColors.brass.withValues(
                              alpha: 0.25,
                            ),
                          ),
                        ),
                        Icon(
                          done ? Icons.check_rounded : Icons.menu_book_rounded,
                          color: AppColors.secondaryGold,
                          size: 22.sp,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.translate('quran_goal_title'),
                          style: textTheme.titleMedium,
                        ),
                        Text(
                          done
                              ? l10n.translate('quran_goal_done')
                              : l10n
                                  .translate('quran_goal_left')
                                  .replaceAll('{n}', '$left'),
                          style: textTheme.bodySmall?.copyWith(
                            color:
                                done
                                    ? AppColors.success
                                    : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (streak > 0)
                    Semantics(
                      label: l10n
                          .translate('quran_streak_days')
                          .replaceAll('{n}', '$streak'),
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            color: AppColors.warning,
                            size: 22.sp,
                          ),
                          Text(
                            _number(context, streak),
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              SizedBox(height: AppSpacing.vMd),
              QuranWeekDots(repo: repo),
              SizedBox(height: AppSpacing.vSm),
              Text(
                '${_number(context, day.hasanat)} '
                '${l10n.translate('quran_hasanat')} · '
                '${_number(context, day.ayahs.length)} '
                '${l10n.translate('quran_ayahs_read')}',
                textAlign: TextAlign.center,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Daily Quran goal: choose the goal, see today, the week, streaks and
/// all-time hasanat.
class QuranGoalPage extends StatelessWidget {
  const QuranGoalPage({super.key, this.leaderboard});

  /// Friends' leaderboard section (shown when available).
  final Widget? leaderboard;

  @override
  Widget build(BuildContext context) {
    final repo = _repo;
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    if (repo == null) {
      return AppScaffold(
        title: l10n.translate('quran_goal_title'),
        body: const SizedBox.shrink(),
      );
    }
    return AppScaffold(
      title: l10n.translate('quran_goal_title'),
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) {
          final now = DateTime.now();
          final day = repo.today;
          final goal = repo.goalMinutes;
          final week = repo.weekTotals(now);
          return ListView(
            padding: AppSpacing.page,
            children: [
              const QuranGoalCard(opensGoalPage: false),
              SizedBox(height: AppSpacing.vLg),
              SectionHeader(
                title: l10n.translate('quran_goal_daily'),
                icon: Icons.flag_outlined,
              ),
              SizedBox(height: AppSpacing.vSm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.vSm,
                children: [
                  for (final g in QuranReadingRepository.goals)
                    ChoiceChip(
                      label: Text(_minutes(l10n, g)),
                      selected: g == goal,
                      onSelected: (_) => repo.setGoal(g),
                    ),
                ],
              ),
              SizedBox(height: AppSpacing.vLg),
              _StatsRow(
                title: l10n.translate('quran_today'),
                time: readingClock(day.seconds),
                ayahs: _number(context, day.ayahs.length),
                hasanat: _number(context, day.hasanat),
              ),
              SizedBox(height: AppSpacing.vMd),
              _StatsRow(
                title: l10n.translate('quran_this_week'),
                time: _minutes(l10n, week.seconds ~/ 60),
                ayahs: _number(context, week.ayahs),
                hasanat: _number(context, week.hasanat),
              ),
              SizedBox(height: AppSpacing.vMd),
              _StatsRow(
                title: l10n.translate('quran_all_time'),
                time: _minutes(l10n, repo.totalSeconds ~/ 60),
                ayahs: _number(context, repo.totalAyahs),
                hasanat: _number(context, repo.totalHasanat),
              ),
              SizedBox(height: AppSpacing.vMd),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      icon: Icons.local_fire_department_rounded,
                      value: _number(context, repo.streak(now)),
                      label:
                          l10n
                              .translate('quran_streak_days')
                              .replaceAll('{n}', '')
                              .trim(),
                    ),
                  ),
                  SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: StatTile(
                      icon: Icons.emoji_events_outlined,
                      value: _number(context, repo.bestStreak()),
                      label: l10n.translate('quran_best_streak'),
                    ),
                  ),
                ],
              ),
              if (leaderboard != null) ...[
                SizedBox(height: AppSpacing.vLg),
                leaderboard!,
              ],
              SizedBox(height: AppSpacing.vLg),
              PrimaryButton(
                label: l10n.translate('quran_read_now'),
                icon: Icons.menu_book_rounded,
                onPressed:
                    () => MainNavigationScope.openTab(
                      context,
                      MainTab.quran,
                      fallback: (_) => const QuranPage(),
                    ),
              ),
              SizedBox(height: AppSpacing.vLg),
              Text(
                l10n.translate('quran_hasanat_hadith'),
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
              SizedBox(height: AppSpacing.vSm),
              Text(
                l10n.translate('quran_goal_how'),
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.title,
    required this.time,
    required this.ayahs,
    required this.hasanat,
  });

  final String title;
  final String time;
  final String ayahs;
  final String hasanat;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    Widget cell(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.secondaryGold,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
    return AppCard(
      padding: AppSpacing.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: textTheme.titleSmall),
          SizedBox(height: AppSpacing.vSm),
          Row(
            children: [
              cell(time, l10n.translate('quran_time')),
              cell(ayahs, l10n.translate('quran_ayahs_read')),
              cell(hasanat, l10n.translate('quran_hasanat')),
            ],
          ),
        ],
      ),
    );
  }
}
