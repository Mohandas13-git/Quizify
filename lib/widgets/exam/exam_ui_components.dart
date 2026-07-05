import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';

class ExamQBadge extends StatelessWidget {
  final int index;
  const ExamQBadge({super.key, required this.index});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.accentBlue.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(AppRadius.xs),
    ),
    child: Text('Q${index + 1}', style: GoogleFonts.poppins(
        fontSize: 11, fontWeight: FontWeight.w700,
        color: AppColors.accentRoyal)),
  );
}

class ExamOptionCircle extends StatelessWidget {
  final String letter; final bool selected;
  const ExamOptionCircle({super.key, required this.letter, required this.selected});
  @override
  Widget build(BuildContext context) => Container(
    width: 30, height: 30,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: selected ? AppColors.accentBlue : AppColors.bgCard,
      border: Border.all(
          color: selected ? AppColors.accentRoyal : AppColors.borderSubtle),
    ),
    child: Center(child: Text(letter, style: GoogleFonts.poppins(
        fontSize: 12, fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppColors.textMuted))),
  );
}

class ExamDStat extends StatelessWidget {
  final String label, value; final Color color;
  const ExamDStat(this.label, this.value, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
    Text('$label: ', style: GoogleFonts.poppins(
        fontSize: 13, color: AppColors.textSecondary)),
    Text(value, style: GoogleFonts.poppins(
        fontSize: 13, fontWeight: FontWeight.w700, color: color)),
  ]);
}
