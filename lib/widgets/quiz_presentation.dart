import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

String quizMarks(num value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

class QuizPanel extends StatelessWidget {
  const QuizPanel({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding:
          padding ??
          EdgeInsets.all(MediaQuery.sizeOf(context).width < 400 ? 16 : 24),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class QuizEyebrow extends StatelessWidget {
  const QuizEyebrow(this.text, {super.key, this.onNavy = false});
  final String text;
  final bool onNavy;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 20,
        height: 3,
        decoration: BoxDecoration(
          color: AppColors.amber,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          text,
          style: AppTextStyles.eyebrow.copyWith(
            color: onNavy ? Colors.white70 : AppPalette.of(context).accent,
          ),
        ),
      ),
    ],
  );
}

class QuizBadge extends StatelessWidget {
  const QuizBadge(
    this.text, {
    super.key,
    this.icon,
    this.color,
    this.background,
  });
  final String text;
  final IconData? icon;
  final Color? color, background;
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background ?? palette.elevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (color ?? palette.textMuted).withValues(alpha: .18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: color ?? palette.textSecondary),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color ?? palette.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QuizStat extends StatelessWidget {
  const QuizStat({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    this.color,
  });
  final String value, label;
  final IconData icon;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21, color: color ?? palette.accent),
          const SizedBox(height: 10),
          Text(
            value,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: color ?? palette.accent,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: palette.textMuted),
          ),
        ],
      ),
    );
  }
}

class QuizTimerPanel extends StatelessWidget {
  const QuizTimerPanel({
    super.key,
    required this.remaining,
    required this.duration,
  });
  final int? remaining;
  final int duration;
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final seconds = (remaining ?? duration).clamp(
      0,
      duration > 0 ? duration : 1,
    );
    final expired = remaining != null && remaining! <= 0;
    final urgent = !expired && seconds <= 5;
    final warning = !expired && seconds <= duration * .4;
    final color = expired || urgent
        ? palette.error
        : warning
        ? palette.amberText
        : palette.accent;
    final clock =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: expired || urgent
            ? palette.coralTint
            : warning
            ? palette.amberTint
            : palette.navyTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: SizedBox.square(
              dimension: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: duration > 0 ? seconds / duration : 0,
                    strokeWidth: 3,
                    color: color,
                    backgroundColor: color.withValues(alpha: .15),
                  ),
                  Icon(
                    expired ? Icons.lock_outline : Icons.timer_outlined,
                    color: color,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expired
                      ? 'Answer locked'
                      : remaining == null
                      ? 'Starting timer…'
                      : clock,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: color, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  expired
                      ? 'Time expired — your last saved answer is locked.'
                      : remaining == null
                      ? 'Connecting to the question timer.'
                      : 'Time remaining: $seconds seconds',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class QuizScoreHero extends StatefulWidget {
  const QuizScoreHero({
    super.key,
    required this.percentage,
    required this.earned,
    required this.total,
    this.onRetake,
  });
  final num percentage, earned, total;
  final VoidCallback? onRetake;
  @override
  State<QuizScoreHero> createState() => _QuizScoreHeroState();
}

class _QuizScoreHeroState extends State<QuizScoreHero>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3700),
  );
  AudioPlayer? _audio;
  static bool _muted = false;
  bool _started = false;
  num get percentage => widget.percentage;
  num get earned => widget.earned;
  num get total => widget.total;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 1;
      unawaited(_audio?.stop());
    } else if (!_started) {
      _started = true;
      _motion.forward();
      unawaited(_play());
    }
  }

  Future<void> _play() async {
    if (_muted) return;
    try {
      final player = _audio ??= AudioPlayer();
      await player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.notification,
          ),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ),
      );
      if (!mounted || _muted) return;
      await player.play(
        AssetSource(
          'audio/quiz-${percentage >= 90
              ? 'high'
              : percentage >= 60
              ? 'mid'
              : 'low'}.wav',
        ),
        volume: .5,
      );
    } catch (_) {
      /* Sound must never prevent viewing a result. */
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_audio?.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _motion.dispose();
    unawaited(_audio?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (context, _) => _buildHero(context),
  );
  Widget _buildHero(BuildContext context) {
    final progress = Curves.easeOutCubic.transform(
      (_motion.value * 3700 / 1200).clamp(0, 1),
    );
    final score = percentage.clamp(0, 100) * progress;
    return Stack(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navy, AppColors.navyDark],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: QuizEyebrow('Quiz result', onNavy: true),
                  ),
                  IconButton(
                    tooltip: _muted
                        ? 'Enable result sound'
                        : 'Mute result sound',
                    color: Colors.white,
                    onPressed: () {
                      setState(() => _muted = !_muted);
                      if (_muted) unawaited(_audio?.stop());
                    },
                    icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
                  ),
                ],
              ),
              if (widget.onRetake != null)
                Align(
                  alignment: Alignment.center,
                  child: OutlinedButton.icon(
                    onPressed: widget.onRetake,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white10,
                      side: const BorderSide(color: Colors.white24),
                    ),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retake quiz'),
                  ),
                ),
              const SizedBox(height: 24),
              Semantics(
                label: 'Score ${quizMarks(percentage)} percent',
                child: ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 136,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: score / 100,
                            strokeWidth: 8,
                            strokeCap: StrokeCap.round,
                            color: AppColors.amber,
                            backgroundColor: Colors.white12,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${quizMarks(progress == 1 ? percentage : score.round())}%',
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                percentage >= 90
                    ? 'You mastered it'
                    : percentage >= 60
                    ? 'Solid effort'
                    : 'Needs another pass',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${quizMarks(earned)} / ${quizMarks(total)} marks',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
        if (percentage >= 90 &&
            _motion.value > 1200 / 3700 &&
            _motion.value < 1 &&
            !MediaQuery.disableAnimationsOf(context))
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _QuizConfetti((_motion.value * 3700 - 1200) / 2500),
              ),
            ),
          ),
      ],
    );
  }
}

class _QuizConfetti extends CustomPainter {
  _QuizConfetti(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(86);
    const colors = [AppColors.amber, Colors.white, Color(0xff81a7e0)];
    for (var i = 0; i < 40; i++) {
      final x = random.nextDouble() * size.width;
      final delay = random.nextDouble() * .15;
      final t = ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
      final drift = random.nextDouble() * 50 - 25;
      canvas.save();
      canvas.translate(
        x + math.sin(t * 8) * drift,
        -15 + t * (size.height + 30),
      );
      canvas.rotate(t * (i % 6 + 2));
      canvas.drawRect(
        const Rect.fromLTWH(-3, -5, 6, 10),
        Paint()..color = colors[i % 3].withValues(alpha: 1 - t),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_QuizConfetti old) => old.progress != progress;
}
