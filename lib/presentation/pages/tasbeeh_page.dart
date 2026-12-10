import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/app_localizations.dart';
import '../../data/repositories/tasbeeh_repository.dart';
import '../../domain/entities/spiritual_activity.dart';
import '../../injection_container.dart';
import '../blocs/pulse_bloc.dart';
import '../widgets/widgets.dart';

/// Pure counter math for a tasbeeh with a per-round [target].
class TasbeehProgress {
  final int count;
  final int target;

  const TasbeehProgress(this.count, int target)
    : target = target < 1 ? 1 : target;

  /// Count within the current round (1..target; 0 only before the first
  /// tap). Reaching the target shows a full round until the next tap.
  int get inRound => count <= 0 ? 0 : ((count - 1) % target) + 1;

  /// 1-based round number.
  int get round => count <= 0 ? 1 : ((count - 1) ~/ target) + 1;

  int get completedRounds => count <= 0 ? 0 : count ~/ target;

  /// 0.0 – 1.0 progress of the current round.
  double get fraction => inRound / target;

  /// True exactly when [count] completes a round.
  bool get isTargetReached => count > 0 && count % target == 0;
}

class Dhikr {
  final String l10nKey;
  final String arabic;
  final String transliteration;
  const Dhikr(this.l10nKey, this.arabic, this.transliteration);
}

const List<Dhikr> kDhikrs = [
  Dhikr('subhanallah', 'سُبْحَانَ ٱللَّٰهِ', 'SubhanAllah'),
  Dhikr('alhamdulillah', 'ٱلْحَمْدُ لِلَّٰهِ', 'Alhamdulillah'),
  Dhikr('allahu_akbar', 'ٱللَّٰهُ أَكْبَرُ', 'Allahu Akbar'),
  Dhikr('astaghfirullah', 'أَسْتَغْفِرُ ٱللَّٰهَ', 'Astaghfirullah'),
  Dhikr(
    'la_ilaha_illallah',
    'لَا إِلَٰهَ إِلَّا ٱللَّٰهُ',
    'La ilaha illallah',
  ),
];

const List<int> kTasbeehPresetTargets = [33, 99, 100];

class TasbeehPage extends StatefulWidget {
  const TasbeehPage({super.key});

  @override
  State<TasbeehPage> createState() => _TasbeehPageState();
}

class _TasbeehPageState extends State<TasbeehPage> {
  static const _targetKey = 'tasbeeh_target';
  static const _dhikrKey = 'tasbeeh_dhikr_index';
  static const _tapAnywhereKey = 'tasbeeh_tap_anywhere';

  final TasbeehRepository _repo = sl<TasbeehRepository>();
  SharedPreferences? get _prefs =>
      sl.isRegistered<SharedPreferences>() ? sl<SharedPreferences>() : null;
  PulseBloc? _pulseBloc;

  int _counter = 0;

  /// Part of [_counter] that has already been logged to Spiritual Pulse.
  int _loggedCount = 0;
  int _target = 33;
  int _dhikrIndex = 0;

  /// When on, a tap anywhere on the page counts (not just the circle).
  bool _tapAnywhere = false;

  @override
  void initState() {
    super.initState();
    final saved = _repo.load();
    _counter = saved.count;
    _loggedCount = saved.loggedCount;
    final prefs = _prefs;
    final t = prefs?.getInt(_targetKey);
    if (t != null && t >= 1 && t <= 9999) _target = t;
    final d = prefs?.getInt(_dhikrKey);
    if (d != null && d >= 0 && d < kDhikrs.length) _dhikrIndex = d;
    _tapAnywhere = prefs?.getBool(_tapAnywhereKey) ?? false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      _pulseBloc = context.read<PulseBloc>();
    } catch (_) {
      _pulseBloc = null;
    }
  }

  @override
  void dispose() {
    // Leaving the page: save any dhikr not yet logged, then push to cloud.
    _logPending();
    _repo.flush();
    super.dispose();
  }

  static int _pointsFor(int count) => (count ~/ 33) * 5; // 5 points per 33

  void _increment() {
    setState(() => _counter++);
    _repo.save(_counter, _loggedCount);
    if (TasbeehProgress(_counter, _target).isTargetReached) {
      HapticFeedback.mediumImpact();
      showAppSnackBar(
        context,
        context.l10n.tasbeeh_target_reached,
        type: SnackType.success,
        duration: const Duration(seconds: 2),
      );
    } else {
      HapticFeedback.lightImpact();
    }
  }

  /// Logs dhikr counted since the last log. Returns the number logged.
  int _logPending() {
    final pending = _counter - _loggedCount;
    if (pending <= 0) return 0;
    final points = _pointsFor(_counter) - _pointsFor(_loggedCount);
    // Under 33 new dhikr earns no points: keep it pending instead of adding
    // an empty "+0" entry (which would also extend the streak).
    if (points <= 0) return 0;
    _pulseBloc?.add(
      LogActivity(
        SpiritualActivity(
          id: 'dhikr_${DateTime.now().microsecondsSinceEpoch}',
          type: 'dhikr',
          subType: 'tasbeeh',
          timestamp: DateTime.now(),
          points: points,
        ),
      ),
    );
    _loggedCount = _counter;
    _repo.save(_counter, _loggedCount);
    return pending;
  }

  Future<void> _confirmReset() async {
    if (_counter == 0) return;
    final l10n = context.l10n;
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.reset_counter_title,
      message: l10n.reset_counter_message,
      confirmLabel: l10n.reset,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final total = _logPending();
    setState(() {
      _counter = 0;
      _loggedCount = 0;
    });
    _repo.save(0, 0);
    if (total > 0) {
      showAppSnackBar(
        context,
        '$total ${l10n.tasbeeh_dhikr_logged}',
        type: SnackType.success,
        duration: const Duration(seconds: 2),
      );
    }
  }

  void _setTarget(int target) {
    setState(() => _target = target);
    _prefs?.setInt(_targetKey, target);
  }

  void _setDhikr(int index) {
    setState(() => _dhikrIndex = index);
    _prefs?.setInt(_dhikrKey, index);
  }

  void _setTapAnywhere(bool value) {
    setState(() => _tapAnywhere = value);
    _prefs?.setBool(_tapAnywhereKey, value);
  }

  Future<void> _pickCustomTarget() async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _CustomTargetDialog(initial: _target),
    );
    if (result != null && mounted) _setTarget(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final dhikr = kDhikrs[_dhikrIndex];
    final progress = TasbeehProgress(_counter, _target);
    final isCustom = !kTasbeehPresetTargets.contains(_target);

    return AppScaffold(
      title: l10n.tasbeeh,
      actions: [
        IconButton(
          icon: const Icon(Icons.restart_alt_rounded),
          tooltip: l10n.reset,
          onPressed: _counter == 0 ? null : _confirmReset,
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final circle = math
              .min(constraints.maxWidth * 0.7, constraints.maxHeight * 0.45)
              .clamp(140.0, 300.0);
          return GestureDetector(
            // Taps on chips, buttons and the switch are claimed by them;
            // only taps on empty space reach this.
            behavior: HitTestBehavior.opaque,
            onTap: _tapAnywhere ? _increment : null,
            child: SingleChildScrollView(
              padding: AppSpacing.page,
              child: Column(
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < kDhikrs.length; i++)
                          Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: AppSpacing.sm,
                            ),
                            child: ChoiceChip(
                              label: Text(l10n.translate(kDhikrs[i].l10nKey)),
                              selected: i == _dhikrIndex,
                              onSelected: (_) => _setDhikr(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppSpacing.vXl),
                  ArabicText(
                    dhikr.arabic,
                    textAlign: TextAlign.center,
                    fontSize: 30.sp,
                    height: 1.6,
                    color: AppColors.secondaryGold,
                  ),
                  TranslationText(
                    dhikr.transliteration,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.textMain,
                    ),
                  ),
                  SizedBox(height: AppSpacing.vXl),
                  _CounterButton(
                    size: circle,
                    progress: progress,
                    onTap: _increment,
                  ),
                  SizedBox(height: AppSpacing.vLg),
                  Text(
                    '${l10n.tasbeeh_round.replaceAll('{n}', '${progress.round}')}'
                    '  •  '
                    '${l10n.tasbeeh_total.replaceAll('{n}', '$_counter')}',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: AppSpacing.vXl),
                  SectionHeader(
                    title: l10n.tasbeeh_target,
                    icon: Icons.flag_outlined,
                  ),
                  SizedBox(height: AppSpacing.vSm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.vSm,
                    children: [
                      for (final t in kTasbeehPresetTargets)
                        ChoiceChip(
                          label: Text('$t'),
                          selected: _target == t,
                          onSelected: (_) => _setTarget(t),
                        ),
                      ChoiceChip(
                        label: Text(
                          isCustom
                              ? '${l10n.tasbeeh_custom} ($_target)'
                              : l10n.tasbeeh_custom,
                        ),
                        selected: isCustom,
                        onSelected: (_) => _pickCustomTarget(),
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.vSm),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _tapAnywhere,
                    onChanged: _setTapAnywhere,
                    secondary: const Icon(Icons.touch_app_outlined),
                    title: Text(l10n.tasbeeh_tap_anywhere),
                  ),
                  SizedBox(height: AppSpacing.vSm),
                  Text(
                    l10n.tasbeeh_tap_hint,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Which beads of the tasbeeh ring are lit for a given count.
///
/// The ring shows one bead per dhikr up to [maxBeads]; longer targets
/// (99, 100…) go round the same ring again. Bead `k` (0-based, fixed on
/// the string) has been counted when it is among the last [lit] beads
/// that passed the top marker.
class TasbeehBeads {
  static const int maxBeads = 33;

  final int count;
  final int beads;

  /// Beads counted in the current pass round the ring.
  final int lit;

  factory TasbeehBeads(TasbeehProgress progress) {
    final beads = math.min(progress.target, maxBeads);
    final inRound = progress.inRound;
    final lit = inRound <= 0 ? 0 : ((inRound - 1) % beads) + 1;
    return TasbeehBeads._(progress.count, beads, lit);
  }

  const TasbeehBeads._(this.count, this.beads, this.lit);

  /// Bead sitting at the top marker (the next one to pull).
  int get topBead => count % beads;

  bool isLit(int bead) {
    if (lit == 0) return false;
    // Steps since this bead passed the top: 1 = the bead just counted.
    final passed = (count - bead) % beads;
    final steps = passed == 0 ? beads : passed;
    return steps <= lit;
  }
}

class _CounterButton extends StatelessWidget {
  const _CounterButton({
    required this.size,
    required this.progress,
    required this.onTap,
  });

  final double size;
  final TasbeehProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final beads = TasbeehBeads(progress);
    final ringRadius = size / 2;
    // Bead size from the gap between neighbours, kept within sane limits.
    final beadRadius = (math.pi * ringRadius / beads.beads * 0.78).clamp(
      size * 0.022,
      size * 0.06,
    );
    // Ring sits inside the box with room for the marker and swollen bead.
    final inset = beadRadius * 4.1 + size * 0.02;
    // Room under the ring for the imam bead and tassel.
    final tail = beadRadius * 7.4;
    return Semantics(
      button: true,
      label: l10n.tasbeeh_counter_semantics.replaceAll(
        '{count}',
        '${progress.inRound} / ${progress.target}',
      ),
      excludeSemantics: true,
      child: GestureDetector(
        // Pulling a bead: a quick swipe down (or up) counts like a tap.
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0).abs() > 150) onTap();
        },
        child: SizedBox(
          width: size,
          height: size + tail,
          child: Stack(
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: progress.count.toDouble()),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutBack,
                  builder:
                      (context, value, _) => CustomPaint(
                        painter: _BeadRingPainter(
                          beads: beads,
                          position: value,
                          beadRadius: beadRadius,
                        ),
                      ),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                width: size,
                height: size,
                child: Padding(
                  padding: EdgeInsets.all(inset),
                  child: Material(
                    type: MaterialType.transparency,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.cardDark,
                        border: Border.all(color: AppColors.glassStroke),
                      ),
                      child: InkWell(
                        onTap: onTap,
                        customBorder: const CircleBorder(),
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.all(size * 0.1),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${progress.inRound}',
                                    style: textTheme.displayMedium?.copyWith(
                                      color: AppColors.secondaryGold,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '/ ${progress.target}',
                                    style: textTheme.titleMedium?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A closed string of beads that turns one bead per count, held by the
/// imam bead and tassel at the bottom. The bead just above the imam bead
/// is the next one to pull; counted beads glow in the accent colour.
class _BeadRingPainter extends CustomPainter {
  _BeadRingPainter({
    required this.beads,
    required this.position,
    required this.beadRadius,
  });

  final TasbeehBeads beads;

  /// Animated count: the ring's rotation in beads.
  final double position;
  final double beadRadius;

  static const double _swell = 0.22;

  void _bead(Canvas canvas, Offset c, double rx, double ry, Color base) {
    final rect = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      rect.shift(Offset(0, ry * 0.18)),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: [
            Color.lerp(base, Colors.white, 0.55)!,
            base,
            Color.lerp(base, Colors.black, 0.3)!,
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final br = beadRadius;
    final center = Offset(size.width / 2, size.width / 2);
    final radius = size.width / 2 - br * (1 + _swell) - 1;
    final step = 2 * math.pi / beads.beads;
    final string =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, br * 0.18)
          ..color = AppColors.brassDeep.withValues(alpha: 0.7);

    canvas.drawCircle(center, radius, string);

    // Imam bead and tassel hang under the ring and do not turn.
    final ringBottom = center.dy + radius;
    final imamRx = br * 1.05;
    final imamRy = br * 1.45;
    final imamTop = ringBottom + br * (1 + _swell) + br * 0.15;
    final imamCenter = Offset(center.dx, imamTop + imamRy);
    canvas.drawLine(
      Offset(center.dx, ringBottom),
      Offset(center.dx, imamTop + 1),
      string,
    );

    final capTop = imamCenter.dy + imamRy - br * 0.1;
    final capH = br * 0.7;
    final tasselLen = br * 3.2;
    final threads =
        Paint()
          ..strokeWidth = math.max(1.0, br * 0.14)
          ..strokeCap = StrokeCap.round
          ..color = AppColors.brass;
    for (var k = -3; k <= 3; k++) {
      final spread = k * br * 0.22;
      canvas.drawLine(
        Offset(center.dx + spread * 0.3, capTop + capH * 0.6),
        Offset(center.dx + spread, capTop + capH + tasselLen),
        threads,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, capTop + capH / 2),
          width: br * 0.9,
          height: capH,
        ),
        Radius.circular(br * 0.2),
      ),
      Paint()..color = AppColors.brassDeep,
    );
    _bead(canvas, imamCenter, imamRx, imamRy, AppColors.brassDeep);

    for (var i = 0; i < beads.beads; i++) {
      // Bead i sits at the bottom (by the imam bead) when position ≡ i;
      // counted beads move on round the ring.
      final angle = math.pi / 2 + (i - position) * step;
      final offset = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      // The bead under the thumb swells slightly.
      final d = (i - position) % beads.beads;
      final near = (1 - math.min(d, beads.beads - d)).clamp(0.0, 1.0);
      final r = br * (1 + _swell * near);
      _bead(
        canvas,
        offset,
        r,
        r,
        beads.isLit(i) ? AppColors.secondaryGold : AppColors.brass,
      );
    }
  }

  @override
  bool shouldRepaint(_BeadRingPainter old) =>
      old.position != position ||
      old.beads.lit != beads.lit ||
      old.beads.beads != beads.beads ||
      old.beadRadius != beadRadius;
}

class _CustomTargetDialog extends StatefulWidget {
  const _CustomTargetDialog({required this.initial});

  final int initial;

  @override
  State<_CustomTargetDialog> createState() => _CustomTargetDialogState();
}

class _CustomTargetDialogState extends State<_CustomTargetDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.initial}',
  );
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 1 || value > 9999) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.tasbeeh_custom_target),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_invalid) setState(() => _invalid = false);
        },
        decoration: InputDecoration(
          labelText: l10n.tasbeeh_target,
          errorText: _invalid ? l10n.tasbeeh_target_invalid : null,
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
