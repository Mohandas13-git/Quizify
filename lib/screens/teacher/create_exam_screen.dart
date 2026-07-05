// lib/screens/teacher/create_exam_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/exam_policy.dart';
import '../../config/passing_threshold.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';
import 'question_editor_screen.dart';

class CreateExamScreen extends StatefulWidget {
  const CreateExamScreen({super.key});
  @override
  State<CreateExamScreen> createState() => _CreateExamScreenState();
}

class _CreateExamScreenState extends State<CreateExamScreen> {
  final _formKey      = GlobalKey<FormState>();
  final _titleCtrl    = TextEditingController();
  final _courseCtrl   = TextEditingController(); // free-text, no dropdown
  final _instrCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController(); // optional exam password
  
  DateTime? _startAt;
  DateTime? _endAt;

  int     _duration  = ExamPolicy.defaultDurationMinutes;
  int     _totalQ    = ExamPolicy.defaultTotalQuestions;
  int     _passing   = PassingThreshold.defaultPassingMarks;
  String  _qType     = 'multiple_choice';
  bool    _isLoading = false;
  bool    _showPass  = false; // toggle password visibility

  @override
  void initState() {
    super.initState();
    _loadDefaultPassingFromTeacher();
  }

  /// Pre-fill slider from the teacher's most recent exam (dynamic setting).
  Future<void> _loadDefaultPassingFromTeacher() async {
    try {
      final state = context.read<AppState>();
      final tid   = state.currentUser?.id;
      if (tid == null) return;
      final exams = await state.examService.getTeacherExams(tid);
      if (!mounted || exams.isEmpty) return;
      setState(() => _passing = exams.first.passingMarks);
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleCtrl.dispose(); _courseCtrl.dispose();
    _instrCtrl.dispose(); _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final state = context.read<AppState>();
      final exam = await state.examService.createExam(
        title:           _titleCtrl.text.trim(),
        course:          _courseCtrl.text.trim(),
        durationMinutes: _duration,
        totalQuestions:  _totalQ,
        passingMarks:    _passing,
        createdBy:       state.currentUser?.id ?? '',
        instructions:    _instrCtrl.text.trim().isNotEmpty
            ? _instrCtrl.text.trim() : null,
        examPassword:    _passwordCtrl.text.trim().isNotEmpty
            ? _passwordCtrl.text.trim() : null,
        questionType: _qType,
        startAt: _startAt,
        endAt: _endAt,
      );
      if (mounted) {
        setState(() => _isLoading = false);
        Navigator.push(context, MaterialPageRoute(
            builder: (_) => QuestionEditorScreen(exam: exam)));
      }
    } on AppException catch (e) {
      if (mounted) { setState(() => _isLoading = false); _snack(e.message); }
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins(color: Colors.white)),
      backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
    ));
  }

  Future<void> _pickDateTime(bool isStart) async {
    final now = DateTime.now();
    final initialDate = (isStart ? _startAt : _endAt) ?? now;
    
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate.isBefore(now) ? now : initialDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.accentRoyal,
            onPrimary: Colors.white,
            surface: AppColors.bgCard,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );

    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(initialDate),
        builder: (context, child) => Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.accentRoyal,
              onPrimary: Colors.white,
              surface: AppColors.bgCard,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        ),
      );

      if (time != null && mounted) {
        setState(() {
          final dt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
          if (isStart) {
            _startAt = dt;
          } else {
            _endAt = dt;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlowScaffold(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const AppLogo(size: 28, showText: true),
                  const Spacer(),
                  Text('Create Exam', style: GoogleFonts.poppins(
                      fontSize: 11, color: AppColors.textSecondary)),
                ]).animate().fadeIn(duration: 400.ms),
                const SizedBox(height: AppSpacing.md),
                Text('Create New Exam', style: GoogleFonts.poppins(
                    fontSize: 26, fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary))
                    .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                const SizedBox(height: AppSpacing.xl),

                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      GlowInput(
                        label: 'Exam Title', hint: 'e.g. Data Structures Mid-Sem',
                        prefixIcon: Icons.title_outlined, controller: _titleCtrl,
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Course — free text, type anything
                      GlowInput(
                        label: 'Subject / Course',
                        hint: 'e.g. Data Structures & Algorithms',
                        prefixIcon: Icons.book_outlined,
                        controller: _courseCtrl,
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Duration
                      Row(children: [
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _FL('Duration (min)'),
                            const SizedBox(height: 6),
                            _GlowDrop<int>(
                              value: _duration,
                              items: ExamPolicy.allowedDurationsMinutes.map((d) => DropdownMenuItem(
                                  value: d, child: _DI('$d min'))).toList(),
                              onChanged: (v) => setState(() => _duration = v ?? ExamPolicy.defaultDurationMinutes),
                            ),
                          ],
                        )),
                      ]),
                      const SizedBox(height: AppSpacing.md),

                      // Passing marks slider
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        const _FL('Passing Marks'),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accentBlue.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                          child: Text('$_passing%', style: GoogleFonts.poppins(
                              fontSize: 13, fontWeight: FontWeight.w700,
                              color: AppColors.accentRoyal)),
                        ),
                      ]),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor:   AppColors.accentRoyal,
                          inactiveTrackColor: AppColors.bgCardLight,
                          thumbColor:         AppColors.accentRoyal,
                          overlayColor:       AppColors.accentBlue.withValues(alpha: 0.2),
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                          trackHeight: 4,
                        ),
                        child: Slider(
                          value: _passing.toDouble(),
                          min: ExamPolicy.minPassingPercent.toDouble(),
                          max: ExamPolicy.maxPassingPercent.toDouble(),
                          divisions: (ExamPolicy.maxPassingPercent - ExamPolicy.minPassingPercent) ~/ 5,
                          onChanged: (v) => setState(
                              () => _passing = ExamPolicy.clampPassing(v.toInt())),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Instructions
                      GlowInput(
                        label: 'Instructions (optional)',
                        hint: 'Any instructions for students...',
                        prefixIcon: Icons.info_outline,
                        controller: _instrCtrl, maxLines: 3,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Exam Password ──────────────────────────────────
                      const _FL('Exam Password (optional)'),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.info.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.info.withValues(alpha: 0.3)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.lock_outlined,
                              color: AppColors.info, size: 14),
                          const SizedBox(width: 8),
                          Expanded(child: Text(
                            'If set, students join by typing this password instead of the exam code.',
                            style: GoogleFonts.poppins(
                                fontSize: 11, color: AppColors.info, height: 1.4),
                          )),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: !_showPass,
                        style: GoogleFonts.poppins(
                            color: AppColors.textPrimary, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'e.g. DSA2024@BMSCE (leave blank to use code only)',
                          hintStyle: GoogleFonts.poppins(
                              color: AppColors.textMuted, fontSize: 12),
                          prefixIcon: const Icon(Icons.password_outlined,
                              color: AppColors.textMuted, size: 18),
                          suffixIcon: GestureDetector(
                            onTap: () => setState(() => _showPass = !_showPass),
                            child: Icon(
                              _showPass
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: AppColors.textMuted, size: 18,
                            ),
                          ),
                          filled: true,
                          fillColor: AppColors.bgCardLight.withValues(alpha: 0.7),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: const BorderSide(color: AppColors.borderSubtle),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: const BorderSide(
                                color: AppColors.accentRoyal, width: 1.5),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Scheduling (Phase 4) ───────────────────────────
                      const _FL('Schedule Time Window (Optional)'),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: _TimePickerField(
                          label: 'Active From',
                          value: _startAt,
                          onTap: () => _pickDateTime(true),
                        )),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _TimePickerField(
                          label: 'Active Until',
                          value: _endAt,
                          onTap: () => _pickDateTime(false),
                        )),
                      ]),
                      if (_startAt != null || _endAt != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: GestureDetector(
                            onTap: () => setState(() { _startAt = null; _endAt = null; }),
                            child: Text('Clear times', style: GoogleFonts.poppins(
                                fontSize: 11, color: AppColors.error, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),


                      // Question type
                      const _FL('Question Type'),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        _TC('multiple_choice', 'Multiple Choice', _qType,
                            (t) => setState(() => _qType = t)),
                        _TC('true_false', 'True / False', _qType,
                            (t) => setState(() => _qType = t)),
                        _TC('short_answer', 'Short Answer', _qType,
                            (t) => setState(() => _qType = t)),
                        _TC('mixed', 'Mixed', _qType,
                            (t) => setState(() => _qType = t)),
                      ]),
                      const SizedBox(height: AppSpacing.lg),

                      // Info
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.accentBlue.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                              color: AppColors.accentBlue.withValues(alpha: 0.3)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.info_outline,
                              color: AppColors.accentRoyal, size: 14),
                          const SizedBox(width: 8),
                          Expanded(child: Text(
                            'After creating the exam you\'ll add all $_totalQ questions.',
                            style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: AppColors.accentRoyal,
                                height: 1.4),
                          )),
                        ]),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      GlowButton(
                        label: 'Create Exam & Add Questions',
                        icon: Icons.arrow_forward,
                        isLoading: _isLoading,
                        onTap: _create,
                      ),
                    ],
                  ),
                ).animate(delay: 200.ms).fadeIn(duration: 500.ms)
                    .slideY(begin: 0.15, end: 0),
                const SizedBox(height: AppSpacing.xxl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimePickerField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  const _TimePickerField({required this.label, this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.bgCardLight.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: GoogleFonts.poppins(fontSize: 10, color: AppColors.textMuted)),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.accentRoyal),
              const SizedBox(width: 8),
              Expanded(child: Text(
                value != null 
                    ? '${value!.day}/${value!.month} ${value!.hour.toString().padLeft(2, '0')}:${value!.minute.toString().padLeft(2, '0')}'
                    : 'Set timing',
                style: GoogleFonts.poppins(
                    fontSize: 12, 
                    color: value != null ? AppColors.textPrimary : AppColors.textMuted,
                    fontWeight: value != null ? FontWeight.w600 : FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              )),
            ]),
          ],
        ),
      ),
    );
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────
class _FL extends StatelessWidget {
  final String text;
  const _FL(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: GoogleFonts.poppins(fontSize: 12,
          fontWeight: FontWeight.w500, color: AppColors.textSecondary));
}

class _GlowDrop<T> extends StatelessWidget {
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final void Function(T?)? onChanged;
  const _GlowDrop({this.value, required this.items, this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    decoration: BoxDecoration(
      color: AppColors.bgCardLight.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(AppRadius.md),
      border: Border.all(color: AppColors.borderSubtle),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value, isExpanded: true,
        dropdownColor: AppColors.bgCard,
        borderRadius: BorderRadius.circular(AppRadius.md),
        icon: const Padding(padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.keyboard_arrow_down,
                color: AppColors.textSecondary, size: 18)),
        items: items, onChanged: onChanged,
      ),
    ),
  );
}

class _DI extends StatelessWidget {
  final String text;
  const _DI(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Text(text, style: GoogleFonts.poppins(
        fontSize: 13, color: AppColors.textPrimary)),
  );
}



class _TC extends StatelessWidget {
  final String value, label, current;
  final void Function(String) onTap;
  const _TC(this.value, this.label, this.current, this.onTap);
  @override
  Widget build(BuildContext context) {
    final active = current == value;
    return GestureDetector(
      onTap: () => onTap(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: active ? AppColors.primaryButtonGradient : null,
          color: active ? null : AppColors.bgCardLight.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: active
              ? AppColors.accentRoyal : AppColors.borderSubtle),
          boxShadow: active ? AppShadows.glowButton : [],
        ),
        child: Text(label, style: GoogleFonts.poppins(fontSize: 12,
            fontWeight: FontWeight.w500,
            color: active ? Colors.white : AppColors.textSecondary)),
      ),
    );
  }
}
