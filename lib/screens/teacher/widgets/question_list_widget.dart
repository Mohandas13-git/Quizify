import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/glow_widgets.dart';
import '../../../models/app_models.dart';

class QuestionListWidget extends StatelessWidget {
  final List<Question> questions;
  final Function(String) onDelete;
  const QuestionListWidget({super.key, required this.questions, required this.onDelete});

  void _showBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.85,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(
              top: BorderSide(color: AppColors.borderGlow, width: 1.5),
              left: BorderSide(color: AppColors.borderSubtle),
              right: BorderSide(color: AppColors.borderSubtle),
            ),
          ),
          child: Column(children: [
            // Drag handle
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: 8),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentRoyal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Icon(Icons.list_alt_outlined,
                      color: AppColors.accentRoyal, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Saved Questions',
                        style: GoogleFonts.poppins(fontSize: 15,
                            fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    Text('${questions.length} question${questions.length != 1 ? "s" : ""} added',
                        style: GoogleFonts.poppins(fontSize: 11,
                            color: AppColors.textSecondary)),
                  ],
                )),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 32, height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.bgCardLight.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: const Icon(Icons.close,
                        color: AppColors.textSecondary, size: 16),
                  ),
                ),
              ]),
            ),
            const Divider(color: AppColors.borderSubtle, height: 1),
            // Question list
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: questions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final q = questions[i];
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.bgCardLight.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(children: [
                      Container(
                        width: 28, height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Center(child: Text('${i + 1}',
                            style: GoogleFonts.poppins(
                                fontSize: 11, fontWeight: FontWeight.w700,
                                color: AppColors.success))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(q.questionText,
                              style: GoogleFonts.poppins(
                                  fontSize: 12, color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w500),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Row(children: [
                            Text(q.type.toUpperCase(),
                                style: GoogleFonts.poppins(
                                    fontSize: 9, fontWeight: FontWeight.w600,
                                    color: AppColors.accentRoyal)),
                            if (q.imageUrl != null && q.imageUrl!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.image_outlined,
                                  color: AppColors.accentCyan, size: 12),
                            ],
                          ]),
                        ],
                      )),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          onDelete(q.id);
                          if (questions.length <= 1) Navigator.pop(context);
                        },
                        child: Container(
                          width: 30, height: 30,
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Icon(Icons.delete_outline,
                              color: AppColors.error.withValues(alpha: 0.7), size: 16),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.check_circle,
                          color: AppColors.success, size: 16),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
    child: GestureDetector(
      onTap: () => _showBottomSheet(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 22, height: 22,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Center(child: Text('${questions.length}',
                style: GoogleFonts.poppins(
                    fontSize: 10, fontWeight: FontWeight.w800,
                    color: AppColors.success))),
          ),
          const SizedBox(width: 8),
          Text('Saved Questions',
              style: GoogleFonts.poppins(fontSize: 12,
                  fontWeight: FontWeight.w600, color: AppColors.success)),
          const SizedBox(width: 6),
          Icon(Icons.expand_less_rounded,
              color: AppColors.success.withValues(alpha: 0.7), size: 18),
        ]),
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0),
  );
}

class DoneStateWidget extends StatelessWidget {
  final int count;
  final bool isActivating;
  final VoidCallback onActivate, onDone;
  
  const DoneStateWidget({
    super.key, 
    required this.count, 
    required this.isActivating,
    required this.onActivate, 
    required this.onDone
  });
  
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: AppSpacing.lg),
      Container(
        width: 80, height: 80,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.success.withValues(alpha: 0.12),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
        ),
        child: const Icon(Icons.check_circle_outline,
            color: AppColors.success, size: 42),
      ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
      const SizedBox(height: AppSpacing.lg),
      Text('All $count Questions Added!', style: GoogleFonts.poppins(
          fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          textAlign: TextAlign.center).animate(delay: 200.ms).fadeIn(),
      const SizedBox(height: 8),
      Text('Activate the exam to let students join,\nor save and activate later.',
          style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary,
              height: 1.5),
          textAlign: TextAlign.center).animate(delay: 300.ms).fadeIn(),
      const SizedBox(height: AppSpacing.xl),
      GlowButton(
        label: 'Activate Exam Now',
        icon: Icons.rocket_launch_outlined,
        gradient: const LinearGradient(
            colors: [AppColors.success, AppColors.accentBlue]),
        isLoading: isActivating,
        onTap: onActivate,
      ).animate(delay: 400.ms).fadeIn(),
      const SizedBox(height: AppSpacing.sm),
      GlowButton(
        label: 'Go to Dashboard',
        isOutlined: true,
        onTap: onDone,
      ).animate(delay: 500.ms).fadeIn(),
    ],
  );
}
