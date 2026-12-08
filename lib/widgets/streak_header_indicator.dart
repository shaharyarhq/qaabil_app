import 'package:flutter/material.dart';

import '../auth/member_session.dart';
import '../screens/streak_screen.dart';
import '../theme/app_colors.dart';

/// Small feedback indicator; no network request is started during build.
class StreakHeaderIndicator extends StatelessWidget {
  const StreakHeaderIndicator({super.key});
  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final days = session.currentStreak?.current;
    final palette = AppPalette.of(context);
    final label = days == null
        ? 'View your learning streak'
        : '$days-day streak. View streak and reminders';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            if (context.findAncestorWidgetOfExactType<StreakScreen>() != null) {
              return;
            }
            await Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const StreakScreen()));
            await session.refreshStreak();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 44,
                    color: days != null && days > 0
                        ? AppColors.amber
                        : palette.textMuted.withValues(alpha: .24),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      days == null ? '–' : (days > 999 ? '999+' : '$days'),
                      style: TextStyle(
                        fontSize: days != null && days > 999 ? 9 : 11,
                        fontWeight: FontWeight.w900,
                        color: AppColors.navyDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
