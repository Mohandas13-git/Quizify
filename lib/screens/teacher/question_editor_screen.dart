// lib/screens/teacher/question_editor_screen.dart
//
// Shown immediately after creating an exam.
// Teacher adds N questions one by one; each is saved to the `questions` table.
// A progress bar shows how many of the target total have been added.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../config/app_limits.dart';
import '../../config/exam_policy.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';
import 'teacher_dashboard.dart';
import 'widgets/question_form_widget.dart';
import 'widgets/question_list_widget.dart';
import 'widgets/exam_activation_card.dart';

class QuestionEditorScreen extends StatefulWidget {
  final Exam exam;
  const QuestionEditorScreen({super.key, required this.exam});
  @override
  State<QuestionEditorScreen> createState() => _QuestionEditorScreenState();
}

class _QuestionEditorScreenState extends State<QuestionEditorScreen> {
  final _uuid = const Uuid();

  // Already-saved questions
  List<Question> _saved = [];

  // Current question being edited
  final _questionCtrl = TextEditingController();
  final List<TextEditingController> _optCtrls = List.generate(4, (_) => TextEditingController());
  final _shortAnswerCtrl = TextEditingController();
  int  _correctIdx    = 0;
  int  _marks         = 1;
  String _type        = 'mcq';
  bool _saving        = false;
  bool _activating    = false;
  int  _passingMarks  = ExamPolicy.defaultPassingMarks;
  bool _savingPassing = false;

  File? _selectedImage;
  final _picker = ImagePicker();

  int get _target     => widget.exam.totalQuestions;
  int get _remaining  => (_target - _saved.length).clamp(0, _target);
  bool get _isDone    => _saved.length >= _target;

  @override
  void initState() {
    super.initState();
    _passingMarks = widget.exam.passingMarks;
    _loadExisting();
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    for (final c in _optCtrls) {
      c.dispose();
    }
    _shortAnswerCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: AppLimits.imageUploadQuality,
      );
      if (pickedFile == null) return;

      // Check extension
      final ext = pickedFile.path.split('.').last.toLowerCase();
      if (!AppLimits.imageUploadExtensions.contains(ext)) {
        _snack('Invalid file type. Please select a JPG, PNG, or WEBP image.', AppColors.error);
        return;
      }

      // Check size (2MB limit)
      final file = File(pickedFile.path);
      final sizeInBytes = await file.length();
      if (sizeInBytes > AppLimits.imageUploadMaxBytes) {
        _snack('File too large. Maximum size allowed is 2MB.', AppColors.error);
        return;
      }

      setState(() => _selectedImage = file);
    } catch (e) {
      _snack('Error picking image: $e', AppColors.error);
    }
  }

  void _clearImage() {
    setState(() => _selectedImage = null);
  }

  Future<void> _loadExisting() async {
    try {
      final qs = await context.read<AppState>()
          .examService.getQuestions(widget.exam.id);
      if (mounted) setState(() => _saved = qs);
    } catch (_) {} // not yet saved = ok
  }

  Future<void> _saveQuestion() async {
    if (_saving) return;
    // Validate
    if (_questionCtrl.text.trim().isEmpty) {
      _snack('Enter the question text.', AppColors.error);
      return;
    }
    final opts = _optCtrls.map((c) => c.text.trim()).toList();
    final emptyOpts = opts.where((o) => o.isEmpty).length;
    if (_type == 'mcq' && emptyOpts > 0) {
      _snack('Fill in all 4 options.', AppColors.error);
      return;
    }
    if (_type == 'short_answer' && _shortAnswerCtrl.text.trim().isEmpty) {
      _snack('Enter the correct answer text.', AppColors.error);
      return;
    }
    if (_type == 'true_false') {
      opts[0] = 'True';
      opts[1] = 'False';
    }

    setState(() => _saving = true);
    try {
      String? imageUrl;
      if (_selectedImage != null) {
        final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        final path = 'uploads/$fileName';

        await Supabase.instance.client.storage
            .from('question_images')
            .upload(
              path,
              _selectedImage!,
              fileOptions: const FileOptions(
                upsert: true,
              ),
            );
            
        imageUrl = Supabase.instance.client.storage.from('question_images').getPublicUrl(path);
      }

      final q = Question(
        id:           _uuid.v4(),
        examId:       widget.exam.id,
        questionText: _questionCtrl.text.trim(),
        options:      _type == 'true_false' ? ['True', 'False'] : opts,
        correctOption: _correctIdx,
        correctAnswer: _type == 'short_answer' ? _shortAnswerCtrl.text.trim() : null,
        imageUrl:     imageUrl,
        type:         _type,
        marks:        _marks,
        orderIndex:   _saved.length,
      );
      if (!mounted) return;
      await context.read<AppState>().examService.addQuestions([q]);

      if (mounted) {
        setState(() {
          _saved.add(q);
          _saving = false;
        });
        _clearForm();
        if (_isDone) _showDoneDialog();
      }
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      
      String msg = 'An unexpected error occurred.';
      if (e is AppException) {
        msg = e.message;
      } else if (e is StorageException) {
        msg = AppException.fromStorage(e).message;
      } else if (e is PostgrestException) {
        msg = AppException.fromPostgrest(e).message;
      } else {
        msg = 'Error: $e';
      }
      _snack(msg, AppColors.error);
    }
  }

  Future<void> _deleteQuestion(String qId) async {
    try {
      await context.read<AppState>().examService.deleteQuestion(qId);
      if (mounted) {
        setState(() {
          _saved.removeWhere((q) => q.id == qId);
        });
      }
    } on AppException catch (e) {
      _snack(e.message, AppColors.error);
    }
  }

  Future<void> _savePassingMarks() async {
    if (_savingPassing) return;
    setState(() => _savingPassing = true);
    try {
      await context.read<AppState>().examService.updateExamSettings(
        widget.exam.id,
        passingMarks: _passingMarks,
      );
      if (mounted) _snack('Passing threshold updated to $_passingMarks%', AppColors.success);
    } on AppException catch (e) {
      if (mounted) _snack(e.message, AppColors.error);
    } finally {
      if (mounted) setState(() => _savingPassing = false);
    }
  }

  Future<void> _activateExam() async {
    if (_activating) return;
    setState(() => _activating = true);
    try {
      final state = context.read<AppState>();
      await state.examService.updateExamSettings(
        widget.exam.id,
        passingMarks: _passingMarks,
      );
      await state.examLifecycle.activateExam(widget.exam.id);
      if (mounted) {
        _snack('Exam is now live! Students can join with code: ${widget.exam.examCode}',
            AppColors.success);
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const TeacherDashboard()),
              (_) => false);
        }
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() => _activating = false);
        _snack(e.message, AppColors.error);
      }
    }
  }
  void _clearForm() {
    _questionCtrl.clear();
    for (final c in _optCtrls) {
      c.clear();
    }
    _shortAnswerCtrl.clear();
    _selectedImage = null;
    setState(() {
      _correctIdx = 0;
      _marks = 1;
      _type = 'mcq';
    });
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins(color: Colors.white)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md)),
    ));
  }

  void _showDoneDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: AppColors.success.withValues(alpha: 0.4)),
        ),
        title: Text('All Questions Added! 🎉', style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        content: Text(
          'You\'ve added all $_target questions.\n'
          'Activate the exam now to let students join.',
          style: GoogleFonts.poppins(
              fontSize: 13, color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () { Navigator.pop(context); _activateExam(); },
            child: Text('Activate Now', style: GoogleFonts.poppins(
                color: AppColors.success, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_saved.length / _target).clamp(0.0, 1.0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (!didPop) _showExitDialog();
      },
      child: GlowScaffold(
        child: SafeArea(
          child: Column(children: [
            // ── Header ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(children: [
                GestureDetector(
                  onTap: _showExitDialog,
                  child: Container(
                    width: 38, height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.bgCardLight.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: const Icon(Icons.arrow_back_ios_new,
                        color: AppColors.textSecondary, size: 16),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Add Questions', style: GoogleFonts.poppins(
                      fontSize: 18, fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
                  Text(widget.exam.title, style: GoogleFonts.poppins(
                      fontSize: 11, color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis),
                ])),
                // Activate button (always visible)
                GlowButton(
                  label: _activating ? '' : 'Go Live',
                  icon: Icons.rocket_launch_outlined,
                  width: 100,
                  height: 38,
                  fontSize: 12,
                  isLoading: _activating,
                  gradient: const LinearGradient(
                      colors: [AppColors.success, AppColors.accentBlue]),
                  onTap: _saved.isEmpty ? null : _activateExam,
                ),
              ]).animate().fadeIn(duration: 400.ms),
            ),

            // ── Progress bar ─────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: AppColors.bgCardLight,
                    valueColor: AlwaysStoppedAnimation(
                        _isDone ? AppColors.success : AppColors.accentRoyal),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isDone
                      ? '✅ All $_target questions added'
                      : '${_saved.length} / $_target  •  $_remaining remaining',
                  style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _isDone ? AppColors.success : AppColors.textMuted),
                ),
                const SizedBox(height: AppSpacing.sm),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: ExamActivationCard(
                passingMarks: _passingMarks,
                isSaving: _savingPassing,
                onChanged: (v) => setState(() => _passingMarks = v),
                onSave: _savePassingMarks,
              ),
            ),
            // ── Form or done state ───────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: _isDone
                    ? DoneStateWidget(
                        count: _saved.length,
                        isActivating: _activating,
                        onActivate: _activateExam,
                        onDone: () => Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                                builder: (_) => const TeacherDashboard()),
                            (_) => false),
                      )
                    : QuestionFormWidget(
                        questionCtrl: _questionCtrl,
                        optCtrls: _optCtrls,
                        shortAnswerCtrl: _shortAnswerCtrl,
                        correctIdx: _correctIdx,
                        marks: _marks,
                        qType: _type,
                        qNumber: _saved.length + 1,
                        isSaving: _saving,
                        selectedImage: _selectedImage,
                        onPickImage: _pickImage,
                        onClearImage: _clearImage,
                        onCorrectChanged: (i) => setState(() => _correctIdx = i),
                        onMarksChanged: (m) => setState(() => _marks = m),
                        onTypeChanged: (t) => setState(() {
                          if (_type != t) {
                            _type = t;
                            _correctIdx = 0;
                            _questionCtrl.clear();
                            _shortAnswerCtrl.clear();
                            for (var c in _optCtrls) {
                              c.clear();
                            }
                            _selectedImage = null;
                          }
                        }),
                        onSave: _saveQuestion,
                        onClear: _clearForm,
                      ),
              ),
            ),

            // ── Saved questions list (collapsed) ─────────────────────────
            if (_saved.isNotEmpty)
              QuestionListWidget(questions: _saved, onDelete: _deleteQuestion),
          ]),
        ),
      ),
    );
  }

  void _showExitDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.borderGlow),
        ),
        title: Text('Leave Editor?', style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        content: Text(
          '${_saved.length} question${_saved.length != 1 ? "s" : ""} saved.\n'
          'You can add more later from the exam list.',
          style: GoogleFonts.poppins(
              fontSize: 13, color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Stay', style: GoogleFonts.poppins(
                color: AppColors.accentRoyal, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const TeacherDashboard()),
                  (_) => false);
            },
            child: Text('Leave', style: GoogleFonts.poppins(
                color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}

