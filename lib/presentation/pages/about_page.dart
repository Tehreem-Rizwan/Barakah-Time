import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/app_localizations.dart';
import '../widgets/widgets.dart';
import 'support_actions.dart';

/// External links shown in Settings / About.
///
/// [privacyPolicy] and [terms] are hosted on GitHub Pages from the
/// `barakah-time-legal` repository.
abstract final class AppLinks {
  static const String privacyPolicy =
      'https://tehreem-rizwan.github.io/barakah-time-legal/privacy.html';
  static const String terms =
      'https://tehreem-rizwan.github.io/barakah-time-legal/terms.html';

  static const String quranApi = 'https://alquran.cloud';
  static const String tanzil = 'https://tanzil.net';
  static const String digitalKhatt = 'https://digitalkhatt.org';
  static const String quranCom = 'https://quran.com';
  static const String hadithApi = 'https://github.com/fawazahmed0/hadith-api';
  static const String osmCopyright = 'https://www.openstreetmap.org/copyright';
}

Future<String?>? _versionFuture;

/// [appVersion]'s result once known.
String? _version;

/// "1.2.3 (45)" from the platform, or null when unavailable. Cached.
Future<String?> appVersion() =>
    _versionFuture ??= () async {
      try {
        final info = await PackageInfo.fromPlatform();
        if (info.version.isEmpty) return null;
        return _version =
            info.buildNumber.isEmpty
                ? info.version
                : '${info.version} (${info.buildNumber})';
      } catch (_) {
        return null;
      }
    }();

/// Opens [url] externally; shows a snackbar if that fails.
Future<void> openExternalLink(BuildContext context, String url) async {
  final message = context.l10n.about_link_failed;
  bool opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    showAppSnackBar(context, message, type: SnackType.error);
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    String t(String key) => l10n.translate(key);
    return AppScaffold(
      title: l10n.about_title,
      body: ListView(
        padding: AppSpacing.page,
        children: [
          SizedBox(height: AppSpacing.vMd),
          Center(
            child: Semantics(
              label: l10n.app_name,
              excludeSemantics: true,
              child: Image.asset(
                'assets/images/brand_mark.png',
                width: 96.r,
                height: 96.r,
                errorBuilder:
                    (_, _, _) => Icon(
                      Icons.mosque_outlined,
                      size: 64.sp,
                      color: AppColors.secondaryGold,
                    ),
              ),
            ),
          ),
          SizedBox(height: AppSpacing.vMd),
          Text(
            l10n.app_name,
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: AppSpacing.vXs),
          Text(
            t('about_tagline'),
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(
              color: AppColors.secondaryGold,
            ),
          ),
          FutureBuilder<String?>(
            future: appVersion(),
            builder: (context, snapshot) {
              final version = snapshot.data;
              if (version == null) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsetsDirectional.only(top: AppSpacing.vXs),
                child: Text(
                  l10n.settingsVersion(version),
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              );
            },
          ),
          SizedBox(height: AppSpacing.vLg),
          Text(
            l10n.about_description,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          SizedBox(height: AppSpacing.vXl),
          SectionHeader(
            title: t('about_features_title'),
            icon: Icons.auto_awesome_outlined,
          ),
          SizedBox(height: AppSpacing.vMd),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, (icon, key)) in const [
                  (Icons.access_time_rounded, 'about_f_prayer'),
                  (Icons.menu_book_rounded, 'about_f_quran'),
                  (Icons.flag_outlined, 'about_f_goal'),
                  (Icons.touch_app_outlined, 'about_f_dhikr'),
                  (Icons.groups_outlined, 'about_f_together'),
                  (Icons.calendar_month_outlined, 'about_f_more'),
                ].indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  ActionTile(
                    icon: icon,
                    title: t(key),
                    subtitle: t('${key}_desc'),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: AppSpacing.vXl),
          const PrivacyPromiseCard(),
          SizedBox(height: AppSpacing.vXl),
          SectionHeader(
            title: l10n.about_credits,
            icon: Icons.volunteer_activism_outlined,
          ),
          SizedBox(height: AppSpacing.vMd),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, (icon, title, subtitle, url)) in [
                  (
                    Icons.menu_book_outlined,
                    l10n.about_quran_data,
                    t('about_quran_source'),
                    AppLinks.tanzil,
                  ),
                  (
                    Icons.font_download_outlined,
                    t('about_indopak'),
                    t('about_indopak_source'),
                    AppLinks.digitalKhatt,
                  ),
                  (
                    Icons.headphones_outlined,
                    t('about_recitation'),
                    t('about_recitation_source'),
                    AppLinks.quranApi,
                  ),
                  (
                    Icons.translate_rounded,
                    t('about_wbw'),
                    'Quran.com',
                    AppLinks.quranCom,
                  ),
                  (
                    Icons.format_quote_outlined,
                    t('about_hadith'),
                    t('about_hadith_source'),
                    AppLinks.hadithApi,
                  ),
                  (
                    Icons.map_outlined,
                    l10n.about_map_data,
                    l10n.about_map_license,
                    AppLinks.osmCopyright,
                  ),
                ].indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  ActionTile(
                    icon: icon,
                    title: title,
                    subtitle: subtitle,
                    trailing: const _ExternalIcon(),
                    onTap: () => openExternalLink(context, url),
                  ),
                ],
                const Divider(height: 1),
                ActionTile(
                  icon: Icons.schedule_outlined,
                  title: l10n.about_prayer_calc,
                  // Credit only: the library page is for developers.
                  subtitle: l10n.about_prayer_calc_source,
                ),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.vLg),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ActionTile(
                  icon: Icons.mail_outline_rounded,
                  title: l10n.send_feedback,
                  subtitle: l10n.send_feedback_desc,
                  onTap: () => sendFeedback(context),
                ),
                const Divider(height: 1),
                ActionTile(
                  icon: Icons.privacy_tip_outlined,
                  title: l10n.about_privacy,
                  trailing: const _ExternalIcon(),
                  onTap:
                      () => openExternalLink(context, AppLinks.privacyPolicy),
                ),
                const Divider(height: 1),
                ActionTile(
                  icon: Icons.description_outlined,
                  title: l10n.about_terms,
                  trailing: const _ExternalIcon(),
                  onTap: () => openExternalLink(context, AppLinks.terms),
                ),
                const Divider(height: 1),
                ActionTile(
                  icon: Icons.code_rounded,
                  title: l10n.translate('about_licenses'),
                  onTap: () => _showLicenses(context),
                ),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.vXl),
          Text(
            t('about_dua'),
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          SizedBox(height: AppSpacing.vSm),
          Text(
            l10n.about_made_with_love,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryGold,
              fontStyle: FontStyle.italic,
            ),
          ),
          SizedBox(height: AppSpacing.vLg),
        ],
      ),
    );
  }

  void _showLicenses(BuildContext context) {
    showLicensePage(
      context: context,
      applicationName: context.l10n.app_name,
      applicationVersion: _version,
      applicationIcon: Padding(
        padding: EdgeInsets.all(8.r),
        child: Image.asset(
          'assets/images/brand_mark.png',
          width: 64.r,
          height: 64.r,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _ExternalIcon extends StatelessWidget {
  const _ExternalIcon();

  @override
  Widget build(BuildContext context) => Icon(
    Icons.open_in_new_rounded,
    size: 18.sp,
    color: AppColors.textSecondary,
  );
}
