import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

String quizMarks(num value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

class QuizPanel extends StatelessWidget {
  const QuizPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: child,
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

class QuizScoreHero extends StatelessWidget {
  const QuizScoreHero({
    super.key,
    required this.percentage,
    required this.earned,
    required this.total,
  });
  final num percentage, earned, total;
  @override
  Widget build(BuildContext context) {
    final score = percentage.clamp(0, 100);
    return Container(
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
          const QuizEyebrow('Quiz result', onNavy: true),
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
                          '${quizMarks(percentage)}%',
                          style: const TextStyle(
                            fontSize: 28,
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
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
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
    );
  }
}
