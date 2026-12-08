import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_card.dart';
import '../widgets/qaabil_app_bar.dart';

/// Public explanation of available member features.
class GetAccessScreen extends StatelessWidget {
  const GetAccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const QaabilAppBar(),
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: double.infinity,
          child: ListView(
            padding: EdgeInsets.all(AppSpacing.screenFor(context)),
            children: [
              const Text('GET ACCESS', style: AppTextStyles.eyebrow),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Learn. Practise. Share.',
                style: AppTextStyles.heading,
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Explore course outlines for free. Qaabil is built around students sharing educational videos and learning from one another.',
                style: AppTextStyles.body,
              ),
              const SizedBox(height: AppSpacing.xxl),
              for (final step in const [
                (
                  title: '1. Explore courses',
                  text: 'Browse the course content and find a learning objective.',
                ),
                (
                  title: '2. Practise and progress',
                  text: 'Sign in to attempt quizzes and keep track of your learning.',
                ),
                (
                  title: '3. Share your knowledge',
                  text: 'Eligible members can submit educational videos for moderator review.',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(step.title, style: AppTextStyles.title),
                        const SizedBox(height: AppSpacing.sm),
                        Text(step.text, style: AppTextStyles.body),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Member accounts are available from age 13. Sharing, playback, AI grading and reminders may have additional age or consent restrictions.',
                style: AppTextStyles.body,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
