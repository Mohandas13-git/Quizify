import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../models/app_models.dart';

class ExamOverviewPanel extends StatelessWidget {
  final List<Question> questions;
  final List<dynamic> answers;
  final Set<int> flagged;
  final int currentIndex;
  final void Function(int) onTap;
  final VoidCallback onClose;
  const ExamOverviewPanel({
    super.key,
    required this.questions, required this.answers,
    required this.flagged,   required this.currentIndex,
    required this.onTap,     required this.onClose,
  });
  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: GestureDetector(
      onTap: onClose,
      child: Container(
        color: Colors.black.withValues(alpha: 0.6),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {}, // stop propagation to overlay
            child: Container(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.55),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.xl)),
                border: Border.all(color: AppColors.borderGlow),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
                  child: Row(children: [
                    Text('Question Overview', style: GoogleFonts.poppins(
                        fontSize: 15, fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                    const Spacer(),
                    GestureDetector(onTap: onClose,
                        child: const Icon(Icons.close,
                            color: AppColors.textSecondary, size: 20)),
                  ]),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.md, vertical: 10),
                  child: Row(children: [
                    ExamLeg(AppColors.success,      'Answered'),
                    SizedBox(width: 14),
                    ExamLeg(AppColors.warning,      'Flagged'),
                    SizedBox(width: 14),
                    ExamLeg(AppColors.bgCardLight,  'Skipped'),
                  ]),
                ),
                Flexible(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 6,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: questions.length,
                    itemBuilder: (_, i) {
                      final answered = answers[i] != null;
                      final isF      = flagged.contains(i);
                      final isCur    = i == currentIndex;
                      Color bg = answered
                          ? AppColors.success.withValues(alpha: 0.2)
                          : AppColors.bgCardLight;
                      Color bd = answered
                          ? AppColors.success : AppColors.borderSubtle;
                      if (isF)  { bg = AppColors.warning.withValues(alpha: 0.2); bd = AppColors.warning; }
                      if (isCur){ bg = AppColors.accentBlue.withValues(alpha: 0.3); bd = AppColors.accentRoyal; }
                      return GestureDetector(
                        onTap: () => onTap(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: bd),
                          ),
                          child: Center(child: Text('${i + 1}',
                              style: GoogleFonts.poppins(fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isCur
                                      ? AppColors.accentRoyal : AppColors.textPrimary))),
                        ),
                      );
                    },
                  ),
                ),
              ]),
            ).animate().slideY(begin: 0.3, end: 0,
                duration: 250.ms, curve: Curves.easeOut),
          ),
        ),
      ),
    ),
  );
}

class ExamLeg extends StatelessWidget {
  final Color color; final String label;
  const ExamLeg(this.color, this.label, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 10, height: 10,
        decoration: BoxDecoration(color: color,
            borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 5),
    Text(label, style: GoogleFonts.poppins(
        fontSize: 10, color: AppColors.textSecondary)),
  ]);
}
