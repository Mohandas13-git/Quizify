import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';

class ExamTopBar extends StatelessWidget {
  final String title, timeStr;
  final int currentQ, totalQ, answeredCount;
  final Color timerColor;
  final VoidCallback onOverview;
  const ExamTopBar({
    super.key,
    required this.title, required this.currentQ, required this.totalQ,
    required this.timeStr, required this.timerColor,
    required this.answeredCount, required this.onOverview,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
        AppSpacing.md, AppSpacing.md, AppSpacing.md, 6),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: GoogleFonts.poppins(fontSize: 13,
            fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            overflow: TextOverflow.ellipsis),
        Text('Q$currentQ of $totalQ', style: GoogleFonts.poppins(
            fontSize: 11, color: AppColors.textSecondary)),
      ])),
      // Overview grid button
      GestureDetector(
        onTap: onOverview,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.bgCardLight.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.grid_view_rounded,
                color: AppColors.textSecondary, size: 13),
            const SizedBox(width: 5),
            Text('$answeredCount/$totalQ', style: GoogleFonts.poppins(
                fontSize: 11, color: AppColors.textSecondary)),
          ]),
        ),
      ),
      const SizedBox(width: 8),
      // Timer
      AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: timerColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: timerColor.withValues(alpha: 0.45)),
          boxShadow: [BoxShadow(
              color: timerColor.withValues(alpha: 0.2), blurRadius: 10)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.timer_outlined, color: timerColor, size: 13),
          const SizedBox(width: 5),
          Text(timeStr, style: GoogleFonts.poppins(
              fontSize: 15, fontWeight: FontWeight.w800, color: timerColor)),
        ]),
      ),
    ]),
  ).animate().fadeIn(duration: 400.ms);
}
