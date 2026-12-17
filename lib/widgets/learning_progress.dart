import 'package:flutter/material.dart';

import '../models/member_course.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// Completion includes every required assessment; objective performance is separate.
class LearningProgressView extends StatelessWidget {
  const LearningProgressView({super.key, required this.progress});
  final LearningProgress progress;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${progress.completionLabel}% course completed',
          style: AppTextStyles.label,
        ),
        const SizedBox(height: AppSpacing.sm),
        LinearProgressIndicator(
          value: (progress.displayedCompletionPercent / 100).clamp(0, 1),
          minHeight: 16,
          borderRadius: BorderRadius.circular(10),
          backgroundColor: AppPalette.of(context).navyTint,
          semanticsLabel: 'Assessment completion',
          semanticsValue: '${progress.completionLabel}%',
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${progress.attemptedAssessments} of ${progress.requiredAssessments} required assessments · ${progress.completionPending} awaiting grading · ${progress.masteryPercent}% objectives mastered',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Objective quizzes, chapter tests and section tests each contribute one-third.',
          style: AppTextStyles.caption,
        ),
        for (final entry in progress.assessments.entries)
          Text(
            '${switch (entry.key) {
              "objectives" => "Objective quizzes",
              "chapters" => "Chapter tests",
              _ => "Section tests",
            }}: ${entry.value.completed}/${entry.value.required} · ${entry.value.contribution.toStringAsFixed(2)}% of course',
            style: AppTextStyles.caption,
          ),
        const SizedBox(height: AppSpacing.md),
        const Text(
          'Learning objective performance',
          style: AppTextStyles.label,
        ),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          children: [
            Text(
              '${progress.notStarted} Not started',
              style: AppTextStyles.caption,
            ),
            Text(
              '${progress.behind} Behind',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.of(context).error,
              ),
            ),
            Text(
              '${progress.practice} Practice',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.of(context).amberText,
              ),
            ),
            Text(
              '${progress.mastery} Mastery',
              style: AppTextStyles.caption.copyWith(
                color: AppPalette.of(context).accent,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
