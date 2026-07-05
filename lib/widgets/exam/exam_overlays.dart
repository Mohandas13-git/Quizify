import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../glow_widgets.dart';

class ExamAutoSubmitOverlay extends StatelessWidget {
  final String reason;
  const ExamAutoSubmitOverlay({super.key, required this.reason});
  @override
  Widget build(BuildContext context) => GlowScaffold(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 90, height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.error.withValues(alpha: 0.12),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
            ),
            child: const Icon(Icons.assignment_turned_in_outlined,
                color: AppColors.error, size: 44),
          ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
          const SizedBox(height: AppSpacing.lg),
          Text('Auto-Submitting...', style: GoogleFonts.poppins(
              fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.error))
              .animate(delay: 200.ms).fadeIn(),
          const SizedBox(height: 8),
          Text(reason, textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14,
                  color: AppColors.textSecondary))
              .animate(delay: 300.ms).fadeIn(),
          const SizedBox(height: AppSpacing.xl),
          const CircularProgressIndicator(color: AppColors.error, strokeWidth: 2)
              .animate(delay: 400.ms).fadeIn(),
        ]),
      ),
    ),
  );
}

class ExamLoadingView extends StatelessWidget {
  const ExamLoadingView({super.key});
  @override
  Widget build(BuildContext context) => const GlowScaffold(
    child: Center(child: CircularProgressIndicator(
        color: AppColors.accentRoyal)),
  );
}

class ExamErrorView extends StatelessWidget {
  final String message;
  const ExamErrorView({super.key, required this.message});
  @override
  Widget build(BuildContext context) => GlowScaffold(
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 48),
            const SizedBox(height: AppSpacing.md),
            Text('Error Loading Exam', style: GoogleFonts.poppins(
                fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center,
                style: GoogleFonts.poppins(color: AppColors.textSecondary)),
            const SizedBox(height: AppSpacing.xl),
            GlowButton(label: 'Go Back', isOutlined: true,
                onTap: () => Navigator.pop(context)),
          ],
        ),
      ),
    ),
  );
}
