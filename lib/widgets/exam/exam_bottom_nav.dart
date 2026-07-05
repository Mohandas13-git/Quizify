import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../glow_widgets.dart';

class ExamBottomNav extends StatelessWidget {
  final int currentIndex, totalQ;
  final bool isFlagged, isSubmitting;
  final VoidCallback onPrev, onNext, onFlag, onSubmit;
  const ExamBottomNav({
    super.key,
    required this.currentIndex, required this.totalQ,
    required this.isFlagged, required this.isSubmitting,
    required this.onPrev, required this.onNext,
    required this.onFlag, required this.onSubmit,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.borderSubtle))),
    child: Row(children: [
      if (currentIndex > 0) ...[
        Expanded(child: GlowButton(
            label: 'Prev', isOutlined: true, onTap: onPrev)),
        const SizedBox(width: AppSpacing.sm),
      ],
      Expanded(
        flex: 2,
        child: Row(children: [
          Expanded(
            child: currentIndex < totalQ - 1
                ? GlowButton(label: 'Next', icon: Icons.arrow_forward, onTap: onNext)
                : GlowButton(
                    label: 'Submit Exam',
                    isLoading: isSubmitting,
                    gradient: const LinearGradient(
                        colors: [AppColors.success, AppColors.accentBlue]),
                    onTap: onSubmit,
                  ),
          ),
          const SizedBox(width: AppSpacing.sm),
          GestureDetector(
            onTap: onFlag,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 52, height: 52,
              decoration: BoxDecoration(
                color: isFlagged
                    ? AppColors.warning.withValues(alpha: 0.2)
                    : AppColors.warning.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: isFlagged
                    ? AppColors.warning : AppColors.warning.withValues(alpha: 0.3)),
              ),
              child: Icon(isFlagged ? Icons.flag : Icons.flag_outlined,
                  color: AppColors.warning, size: 20),
            ),
          ),
        ]),
      ),
    ]),
  );
}
