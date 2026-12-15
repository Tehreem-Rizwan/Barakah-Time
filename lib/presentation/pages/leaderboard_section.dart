import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_config.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/services/leaderboard_service.dart';
import '../../data/repositories/quran_reading_repository.dart';
import '../../injection_container.dart';
import '../blocs/auth_bloc.dart';
import '../widgets/widgets.dart';
import 'auth/sign_in_page.dart';

/// Family & friends: this week's Quran reading of the people the user
/// exchanged invite codes with.
class LeaderboardSection extends StatelessWidget {
  const LeaderboardSection({super.key});

  @override
  Widget build(BuildContext context) {
    if (!sl.isRegistered<Leaderboard>() ||
        !sl.isRegistered<QuranReadingRepository>()) {
      return const SizedBox.shrink();
    }
    AuthState auth;
    try {
      auth = context.watch<AuthBloc>().state;
    } catch (_) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.translate('leaderboard_title'),
          icon: Icons.groups_rounded,
        ),
        SizedBox(height: AppSpacing.vSm),
        if (auth is Authenticated)
          _Board(
            key: ValueKey(auth.user.id),
            uid: auth.user.id,
            name: auth.user
                .displayNameOr(l10n.default_user_name)
                .trim()
                .split(RegExp(r'\s+'))
                .first,
          )
        else
          AppCard(
            padding: AppSpacing.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.translate('leaderboard_sign_in'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                SizedBox(height: AppSpacing.vMd),
                SecondaryButton(
                  label: l10n.auth_sign_in,
                  icon: Icons.login_rounded,
                  onPressed:
                      () => signInAndReturn(context),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Board extends StatefulWidget {
  const _Board({super.key, required this.uid, required this.name});

  final String uid;
  final String name;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  Leaderboard get _board => sl<Leaderboard>();
  QuranReadingRepository get _reading => sl<QuranReadingRepository>();

  String? _code;
  List<LeaderboardEntry>? _entries;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final now = DateTime.now();
    final week = _reading.weekTotals(now);
    final code = await _board.myCode(widget.uid);
    await _board.publish(
      widget.uid,
      name: widget.name,
      now: now,
      seconds: week.seconds,
      ayahs: week.ayahs,
      hasanat: week.hasanat,
    );
    final entries = await _board.entries(widget.uid, now: now);
    if (!mounted) return;
    setState(() {
      _code = code;
      _entries = entries?..sort(LeaderboardEntry.compare);
      _failed = entries == null;
      _loading = false;
    });
  }

  void _invite() {
    final code = _code;
    if (code == null) return;
    final l10n = context.l10n;
    Share.share(
      l10n
          .translate('leaderboard_invite_text')
          .replaceAll('{code}', code)
          .replaceAll('{link}', AppConfig.playStoreUrl),
    );
  }

  Future<void> _addFriend() async {
    final l10n = context.l10n;
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _AddFriendDialog(),
    );
    if (code == null || !mounted) return;
    final result = await _board.addFriend(widget.uid, code);
    if (!mounted) return;
    final (key, type) = switch (result) {
      AddFriendResult.added => ('leaderboard_added', SnackType.success),
      AddFriendResult.notFound => ('leaderboard_not_found', SnackType.error),
      AddFriendResult.yourOwnCode => ('leaderboard_own_code', SnackType.info),
      AddFriendResult.failed => ('leaderboard_failed', SnackType.error),
    };
    showAppSnackBar(context, l10n.translate(key), type: type);
    if (result == AddFriendResult.added) await _load();
  }

  Future<void> _remove(LeaderboardEntry e) async {
    final l10n = context.l10n;
    final ok = await showConfirmDialog(
      context,
      title: l10n.translate('leaderboard_remove_title'),
      message: l10n
          .translate('leaderboard_remove_message')
          .replaceAll('{name}', e.name),
      confirmLabel: l10n.translate('leaderboard_remove'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _board.removeFriend(widget.uid, e.uid);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final entries = _entries;
    return AppCard(
      padding: AppSpacing.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_loading && entries == null)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16.h),
              child: const Center(child: CircularProgressIndicator()),
            )
          else if (_failed)
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.translate('leaderboard_offline'),
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                TextButton(onPressed: _load, child: Text(l10n.retry)),
              ],
            )
          else ...[
            for (var i = 0; i < entries!.length; i++)
              _Row(
                rank: i + 1,
                entry: entries[i],
                youLabel: l10n.translate('leaderboard_you'),
                onLongPress:
                    entries[i].isMe ? null : () => _remove(entries[i]),
              ),
            if (entries.length <= 1)
              Padding(
                padding: EdgeInsets.only(top: 6.h),
                child: Text(
                  l10n.translate('leaderboard_empty'),
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
          SizedBox(height: AppSpacing.vMd),
          if (_code != null)
            Text(
              l10n
                  .translate('leaderboard_your_code')
                  .replaceAll('{code}', _code!),
              textAlign: TextAlign.center,
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.secondaryGold,
                letterSpacing: 1.5,
              ),
            ),
          SizedBox(height: AppSpacing.vSm),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: l10n.translate('leaderboard_invite'),
                  icon: Icons.share_outlined,
                  onPressed: _code == null ? null : _invite,
                ),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: PrimaryButton(
                  label: l10n.translate('leaderboard_add'),
                  icon: Icons.person_add_alt_1_rounded,
                  onPressed: _addFriend,
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.vSm),
          Text(
            l10n.translate('leaderboard_privacy'),
            textAlign: TextAlign.center,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

String _formatted(BuildContext context, int n) {
  try {
    return NumberFormat.decimalPattern(
      context.l10n.locale.languageCode,
    ).format(n);
  } catch (_) {
    return NumberFormat.decimalPattern('en').format(n);
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.rank,
    required this.entry,
    required this.youLabel,
    this.onLongPress,
  });

  final int rank;
  final LeaderboardEntry entry;
  final String youLabel;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final name =
        entry.isMe
            ? '$youLabel${entry.name.isEmpty ? '' : ' (${entry.name})'}'
            : entry.name;
    return InkWell(
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
        decoration:
            entry.isMe
                ? BoxDecoration(
                  color: AppColors.secondaryGold.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10.r),
                )
                : null,
        child: Row(
          children: [
            SizedBox(
              width: 28.w,
              child: Text(
                '$rank',
                style: textTheme.titleSmall?.copyWith(
                  color:
                      rank == 1 ? AppColors.warning : AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: entry.isMe ? FontWeight.w600 : null,
                ),
              ),
            ),
            Text(
              l10n
                  .translate('quran_goal_minutes')
                  .replaceAll('{n}', '${entry.seconds ~/ 60}'),
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.secondaryGold,
              ),
            ),
            SizedBox(width: 10.w),
            Icon(
              Icons.auto_awesome_rounded,
              size: 13.sp,
              color: AppColors.textSecondary,
            ),
            SizedBox(width: 2.w),
            Text(
              _formatted(context, entry.hasanat),
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddFriendDialog extends StatefulWidget {
  const _AddFriendDialog();

  @override
  State<_AddFriendDialog> createState() => _AddFriendDialogState();
}

class _AddFriendDialogState extends State<_AddFriendDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final code = FirestoreLeaderboard.normalizeCode(_controller.text);
    if (code.length != FirestoreLeaderboard.codeLength) return;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.translate('leaderboard_add_title')),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        maxLength: FirestoreLeaderboard.codeLength,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
        ],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: l10n.translate('leaderboard_code_hint'),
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
          child: Text(l10n.translate('leaderboard_add')),
        ),
      ],
    );
  }
}
