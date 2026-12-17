import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/entry_route.dart';
import '../widgets/widgets.dart';
import '../blocs/auth_bloc.dart';
import 'first_run_prompts.dart';
import 'main_navigation_page.dart';
import 'onboarding_illustrations.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.nextPage});

  /// Page opened after onboarding (the app itself). Overridable in tests.
  @visibleForTesting
  final WidgetBuilder? nextPage;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _finishing = false;

  static const int _pageCount = 4;

  @override
  void initState() {
    super.initState();
    // The location dialog appears over onboarding on first launch; ask for
    // notifications (adhan) right after it instead of later on Home.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(FirstRunPrompts.run(context));
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<OnboardingData> _pages(AppLocalizations l10n) => [
    OnboardingData(
      title: l10n.onboarding_prayer_title,
      description: l10n.onboarding_prayer_desc,
      art: OnboardingArt.prayer,
    ),
    OnboardingData(
      title: l10n.translate('onboarding_quran_title'),
      description: l10n.translate('onboarding_quran_desc'),
      art: OnboardingArt.quran,
    ),
    OnboardingData(
      title: l10n.onboarding_inspiration_title,
      description: l10n.onboarding_inspiration_desc,
      art: OnboardingArt.dhikr,
    ),
    OnboardingData(
      title: l10n.translate('onboarding_privacy_title'),
      description: l10n.translate('onboarding_privacy_desc'),
      art: OnboardingArt.privacy,
    ),
  ];

  /// Marks onboarding as seen (read by `resolveEntryRoute`) and opens the
  /// app. No sign-in step: an account is optional (Profile → Sign in).
  Future<void> _finishOnboarding() async {
    if (_finishing) return;
    _finishing = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(EntryPrefsKeys.hasSeenOnboarding, true);
    } catch (_) {
      // Non-fatal: worst case onboarding is shown again next launch.
    }
    if (!mounted) return;
    context.read<AuthBloc>().add(ContinueAsGuest());
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: widget.nextPage ?? (_) => const MainNavigationPage(),
      ),
    );
  }

  void _next() {
    if (_currentPage == _pageCount - 1) {
      _finishOnboarding();
    } else {
      _pageController.nextPage(
        duration: AppDurations.slow,
        curve: AppDurations.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pages = _pages(l10n);
    final isLast = _currentPage == pages.length - 1;

    return AppScaffold(
      gradientBackground: true,
      body: Column(
        children: [
          // Fixed-height row so the layout doesn't jump on the last page.
          SizedBox(
            height: AppSizes.minTapTarget,
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  SizedBox(width: AppSpacing.sm),
                  ExcludeSemantics(
                    child: Image.asset(
                      'assets/images/brand_mark.png',
                      width: 28.r,
                      height: 28.r,
                      errorBuilder: (_, _, _) => SizedBox(width: 28.r),
                    ),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.app_name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.secondaryGold,
                      ),
                    ),
                  ),
                  if (!isLast)
                    TextButton(
                      onPressed: _finishOnboarding,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                      ),
                      child: Text(l10n.skip),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) => setState(() => _currentPage = index),
              itemCount: pages.length,
              itemBuilder:
                  (context, index) => _OnboardingBody(data: pages[index]),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl,
              AppSpacing.vMd,
              AppSpacing.xl,
              AppSpacing.vXl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: '${_currentPage + 1} / ${pages.length}',
                  child: ExcludeSemantics(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < pages.length; i++)
                          _Indicator(isActive: _currentPage == i),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: AppSpacing.vXl),
                PrimaryButton(
                  label:
                      isLast
                          ? l10n.onboarding_get_started
                          : l10n.onboarding_next,
                  icon: isLast ? null : Icons.arrow_forward_rounded,
                  onPressed: _next,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingBody extends StatelessWidget {
  final OnboardingData data;
  const _OnboardingBody({required this.data});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // The picture takes about half the height; smaller on short
        // screens, landscape and large text so the words still fit.
        final maxWidth = constraints.maxWidth - 2 * AppSpacing.xxl;
        final height = math.max(
          120.0,
          math.min(380.h, constraints.maxHeight * 0.6),
        );
        final width = math.min(maxWidth, height * 0.82);
        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.vLg,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(
                0,
                constraints.maxHeight - 2 * AppSpacing.vLg,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OnboardingIllustration(
                  art: data.art,
                  width: width,
                  height: height,
                ),
                SizedBox(height: AppSpacing.vXxl),
                Semantics(
                  header: true,
                  child: Text(
                    data.title,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SizedBox(height: AppSpacing.vLg),
                Text(
                  data.description,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Indicator extends StatelessWidget {
  final bool isActive;
  const _Indicator({required this.isActive});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppDurations.medium,
      margin: EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.xs),
      height: 8.r,
      width: isActive ? 24.r : 8.r,
      decoration: BoxDecoration(
        color: isActive ? AppColors.secondaryGold : AppColors.glassStrokeStrong,
        borderRadius: AppRadius.pillAll,
      ),
    );
  }
}

class OnboardingData {
  final String title;
  final String description;
  final OnboardingArt art;
  const OnboardingData({
    required this.title,
    required this.description,
    required this.art,
  });
}
