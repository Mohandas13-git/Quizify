import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/glow_widgets.dart';
import '../../../config/exam_policy.dart';

class ExamActivationCard extends StatelessWidget {
  final int passingMarks;
  final bool isSaving;
  final Function(int) onChanged;
  final VoidCallback onSave;

  const ExamActivationCard({
    super.key,
    required this.passingMarks,
    required this.isSaving,
    required this.onChanged,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Passing threshold', style: GoogleFonts.poppins(
              fontSize: 12, fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
          Text('$passingMarks%', style: GoogleFonts.poppins(
              fontSize: 13, fontWeight: FontWeight.w700,
              color: AppColors.accentRoyal)),
        ]),
        Slider(
          value: passingMarks.toDouble(),
          min: ExamPolicy.minPassingPercent.toDouble(),
          max: ExamPolicy.maxPassingPercent.toDouble(),
          divisions: (ExamPolicy.maxPassingPercent - ExamPolicy.minPassingPercent) ~/ 5,
          onChanged: (v) => onChanged(ExamPolicy.clampPassing(v.toInt())),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: isSaving ? null : onSave,
            child: Text(
              isSaving ? 'Saving…' : 'Save threshold',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.accentRoyal,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
