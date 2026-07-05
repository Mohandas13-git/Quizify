import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:io';
import '../../../theme/app_theme.dart';
import '../../../widgets/glow_widgets.dart';

class QuestionFormWidget extends StatelessWidget {
  final TextEditingController questionCtrl;
  final List<TextEditingController> optCtrls;
  final TextEditingController shortAnswerCtrl;
  final int correctIdx, marks, qNumber;
  final String qType;
  final bool isSaving;
  final File? selectedImage;
  final VoidCallback onPickImage;
  final VoidCallback onClearImage;
  final void Function(int) onCorrectChanged;
  final void Function(int) onMarksChanged;
  final void Function(String) onTypeChanged;
  final VoidCallback onSave, onClear;

  const QuestionFormWidget({
    super.key,
    required this.questionCtrl, required this.optCtrls,
    required this.shortAnswerCtrl,
    required this.correctIdx,   required this.marks,
    required this.qType,        required this.qNumber,
    required this.isSaving,
    required this.selectedImage,
    required this.onPickImage, required this.onClearImage,
    required this.onCorrectChanged, required this.onMarksChanged,
    required this.onTypeChanged,
    required this.onSave,           required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isTF = qType == 'true_false';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Q number header
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          gradient: AppColors.primaryButtonGradient,
          borderRadius: BorderRadius.circular(AppRadius.full),
          boxShadow: AppShadows.glowButton,
        ),
        child: Text('Question $qNumber', style: GoogleFonts.poppins(
            fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
      ).animate().fadeIn(),
      const SizedBox(height: AppSpacing.md),

      // Type + marks row
      Row(children: [
        // Type chips
        ...['mcq', 'true_false', 'short_answer'].map((t) {
          final active = qType == t;
          final label = t == 'mcq' ? 'MCQ' : (t == 'true_false' ? 'True/False' : 'Short Answer');
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onTypeChanged(t),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  gradient: active ? AppColors.primaryButtonGradient : null,
                  color: active ? null : AppColors.bgCardLight.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(color: active
                      ? AppColors.accentRoyal : AppColors.borderSubtle),
                  boxShadow: active ? AppShadows.glowButton : [],
                ),
                child: Text(label, style: GoogleFonts.poppins(
                    fontSize: 12, fontWeight: FontWeight.w500,
                    color: active ? Colors.white : AppColors.textSecondary)),
              ),
            ),
          );
        }),
        const Spacer(),
        // Marks stepper
        Text('Marks:', style: GoogleFonts.poppins(
            fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(width: 8),
        _MiniStepper(
          value: marks, min: 1, max: 5,
          onChanged: onMarksChanged,
        ),
      ]),
      const SizedBox(height: AppSpacing.md),

      // Question text
      GlowCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GlowInput(
            label: 'Question Text',
            hint: 'Enter the question...',
            prefixIcon: Icons.help_outline,
            controller: questionCtrl,
            maxLines: 3,
          ),
          const SizedBox(height: AppSpacing.md),
          if (selectedImage != null)
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Image.file(selectedImage!, height: 150, width: double.infinity, fit: BoxFit.cover),
                ),
                Positioned(
                  top: 8, right: 8,
                  child: GestureDetector(
                    onTap: onClearImage,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                      child: const Icon(Icons.close, color: Colors.white, size: 18),
                    ),
                  ),
                ),
              ],
            )
          else
            GestureDetector(
              onTap: onPickImage,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.bgCardLight.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.borderSubtle, style: BorderStyle.solid),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.image_outlined, size: 20, color: AppColors.accentRoyal),
                    const SizedBox(width: 8),
                    Text('Attach Image (Optional)', style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Text('Answers', style: GoogleFonts.poppins(fontSize: 12,
               color: AppColors.textSecondary)),
          const SizedBox(height: 8),

          if (qType == 'short_answer') ...[
            GlowInput(
              label: 'Correct Answer',
              hint: 'e.g. Paris',
              prefixIcon: Icons.check_circle_outline,
              controller: shortAnswerCtrl,
            ),
            const SizedBox(height: 4),
            Text('Answers are matched case-insensitively.',
                style: GoogleFonts.poppins(fontSize: 10, color: AppColors.textMuted, fontStyle: FontStyle.italic)),
          ] else if (isTF) ...[
            // True/False radio
            ...['True', 'False'].asMap().entries.map((e) => _TFOption(
              index:     e.key,
              label:     e.value,
              isCorrect: correctIdx == e.key,
              onTap:     () => onCorrectChanged(e.key),
            )),
          ] else ...[
            // MCQ — 4 text fields
            ...List.generate(4, (i) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(children: [
                // Correct answer radio
                GestureDetector(
                  onTap: () => onCorrectChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 24, height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: correctIdx == i
                          ? AppColors.accentBlue : Colors.transparent,
                      border: Border.all(
                          color: correctIdx == i
                              ? AppColors.accentRoyal : AppColors.borderSubtle,
                          width: 1.5),
                    ),
                    child: correctIdx == i
                        ? const Icon(Icons.check, color: Colors.white, size: 13)
                        : Center(child: Text(String.fromCharCode(65 + i),
                            style: GoogleFonts.poppins(
                                fontSize: 10, color: AppColors.textMuted))),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: GlowInput(
                  hint: 'Option ${String.fromCharCode(65 + i)}',
                  controller: optCtrls[i],
                )),
              ]),
            )),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                const Icon(Icons.info_outline,
                    color: AppColors.textMuted, size: 13),
                const SizedBox(width: 5),
                Text('Tap the circle to mark the correct answer.',
                    style: GoogleFonts.poppins(
                        fontSize: 10, color: AppColors.textMuted)),
              ]),
            ),
          ],

          const SizedBox(height: AppSpacing.lg),
          Row(children: [
            Expanded(child: GlowButton(
                label: 'Clear', isOutlined: true,
                height: 46, onTap: onClear)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(flex: 2, child: GlowButton(
                label: isSaving && selectedImage != null ? 'Uploading...' : 'Save Question',
                icon:  Icons.save_outlined,
                height: 46,
                isLoading: isSaving,
                onTap: onSave)),
          ]),
        ]),
      ).animate(delay: 100.ms).fadeIn().slideY(begin: 0.1, end: 0),
    ]);
  }
}

class _TFOption extends StatelessWidget {
  final int index; final String label;
  final bool isCorrect; final VoidCallback onTap;
  const _TFOption({required this.index, required this.label,
      required this.isCorrect, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: isCorrect ? AppColors.primaryButtonGradient : null,
        color: isCorrect ? null : AppColors.bgCardLight.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
            color: isCorrect ? AppColors.accentRoyal : AppColors.borderSubtle,
            width: isCorrect ? 1.5 : 1),
        boxShadow: isCorrect ? AppShadows.glowButton : [],
      ),
      child: Row(children: [
        Text(label, style: GoogleFonts.poppins(
            fontSize: 14, fontWeight: FontWeight.w600,
            color: isCorrect ? Colors.white : AppColors.textPrimary)),
        const Spacer(),
        if (isCorrect)
          const Icon(Icons.check_circle, color: Colors.white, size: 18),
      ]),
    ),
  );
}

class _MiniStepper extends StatelessWidget {
  final int value, min, max;
  final void Function(int) onChanged;
  const _MiniStepper({required this.value, required this.min,
      required this.max, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
    height: 32,
    decoration: BoxDecoration(
      color: AppColors.bgCardLight.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      border: Border.all(color: AppColors.borderSubtle),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        onTap: () { if (value > min) onChanged(value - 1); },
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.remove,
                size: 14, color: value > min
                    ? AppColors.textSecondary : AppColors.textMuted)),
      ),
      Text('$value', style: GoogleFonts.poppins(
          fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      GestureDetector(
        onTap: () { if (value < max) onChanged(value + 1); },
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.add,
                size: 14, color: value < max
                    ? AppColors.textSecondary : AppColors.textMuted)),
      ),
    ]),
  );
}
