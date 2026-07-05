// lib/screens/student/result_detail_screen.dart
//
// Used from two entry points:
//   1. Right after exam submit   → questions passed in-memory (no extra DB call)
//   2. From results history list → questions = null, fetched from DB by examId
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import 'student_dashboard.dart';
import 'leaderboard_screen.dart';

class ResultDetailScreen extends StatefulWidget {
  final ExamResult     result;
  /// Passed when navigating directly from ExamScreen (already in memory).
  /// If null, fetched from DB using result.examId.
  final List<Question>? questions;

  const ResultDetailScreen({
    super.key,
    required this.result,
    this.questions,       // optional — null = fetch from DB
  });

  @override
  State<ResultDetailScreen> createState() => _ResultDetailScreenState();
}

class _ResultDetailScreenState extends State<ResultDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  List<Question>      _questions       = [];
  List<StudentAnswer> _studentAnswers  = [];
  bool                _loadingData     = true;
  bool                _isExamActive    = true; // default to true for safety

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _loadData() async {
    try {
      final state = context.read<AppState>();

      // Check active status FIRST and apply it immediately so that even if
      // subsequent calls (getQuestions) fail due to RLS, the UI still
      // reflects the correct paused/active state.
      bool active = true;
      try {
        active = await state.examService.isExamActive(widget.result.examId);
      } catch (_) {}

      // Apply active status right away — don't wait for questions/answers
      // which may fail when the exam is inactive (RLS blocks question reads
      // after session completion).
      if (mounted) {
        setState(() => _isExamActive = active);
      }

      // Load questions — from memory if provided, else from DB via review RPC
      List<Question> qs = [];
      try {
        qs = widget.questions ??
            await state.examService.getQuestionsForReview(widget.result.examId);
      } catch (_) {
        // Questions may not be readable if exam is inactive and session is
        // completed (RLS). This is fine — we just won't have review data.
      }

      // Load per-question answers from DB
      List<StudentAnswer> sa = [];
      try {
        sa = await state.resultService
            .getStudentAnswers(widget.result.id);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _questions      = qs;
          _studentAnswers = sa;
          _isExamActive   = active;
          _loadingData    = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingData = false);
    }
  }

  Map<String, StudentAnswer> get _answerMap =>
      { for (final a in _studentAnswers) a.questionId: a };

  ExamResult get r => widget.result;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        // Only allow navigating back to dashboard, not exam
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const StudentDashboard()),
          (_) => false,
        );
      },
      child: GlowScaffold(
        child: SafeArea(
          child: _loadingData
              ? const Center(child: CircularProgressIndicator(color: AppColors.accentRoyal))
              : _isExamActive
                  ? _buildPendingState(context)
                  : Column(
                      children: [
              // ── Header ─────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const StudentDashboard()),
                      (_) => false,
                    ),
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
                  const AppLogo(size: 26, showText: true),
                  const Spacer(),
                  Text('Exam Results', style: GoogleFonts.poppins(
                      fontSize: 11, color: AppColors.textSecondary)),
                ]).animate().fadeIn(duration: 400.ms),
              ),

              // ── Score card ─────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: GlowCard(
                  borderColor: (r.passed ? AppColors.success : AppColors.error)
                      .withValues(alpha: 0.35),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(children: [
                    // Circular score
                    CircularPercentIndicator(
                      radius: 48,
                      lineWidth: 7,
                      percent: (r.scorePercent / 100).clamp(0.0, 1.0),
                      animation: true,
                      animationDuration: 1000,
                      center: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('${r.score}%', style: GoogleFonts.poppins(
                            fontSize: 16, fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                        Text(r.grade, style: GoogleFonts.poppins(
                            fontSize: 11, fontWeight: FontWeight.w600,
                            color: r.passed ? AppColors.success : AppColors.error)),
                      ]),
                      progressColor: r.passed ? AppColors.accentRoyal : AppColors.error,
                      backgroundColor: AppColors.bgCardLight,
                      circularStrokeCap: CircularStrokeCap.round,
                    ).animate(delay: 200.ms).fadeIn(),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.examTitle, style: GoogleFonts.poppins(
                            fontSize: 13, fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary),
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 5),
                        _MiniStat(Icons.check_circle_outline, '${r.correctAnswers} correct',  AppColors.success),
                        _MiniStat(Icons.cancel_outlined,      '${r.wrongAnswers} wrong',      AppColors.error),
                        _MiniStat(Icons.remove_circle_outline,'${r.skippedAnswers} skipped',  AppColors.warning),
                        _MiniStat(Icons.timer_outlined,        r.formattedTime,               AppColors.info),
                      ],
                    )),
                    GlowBadge(
                      label: r.passed ? 'PASSED' : 'FAILED',
                      color: r.passed ? AppColors.success : AppColors.error,
                    ),
                  ]),
                ).animate(delay: 100.ms).fadeIn().slideY(begin: 0.15, end: 0),
              ),
              const SizedBox(height: AppSpacing.sm),

              // ── Tab bar ────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.bgCardLight.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: TabBar(
                    controller: _tabs,
                    indicator: BoxDecoration(
                      gradient: AppColors.primaryButtonGradient,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      boxShadow: AppShadows.glowButton,
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicatorPadding: const EdgeInsets.all(3),
                    labelStyle: GoogleFonts.poppins(
                        fontSize: 13, fontWeight: FontWeight.w600),
                    unselectedLabelStyle: GoogleFonts.poppins(fontSize: 13),
                    labelColor: Colors.white,
                    unselectedLabelColor: AppColors.textSecondary,
                    dividerColor: Colors.transparent,
                    tabs: const [Tab(text: 'Summary'), Tab(text: 'Review Answers')],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // ── Tab views ───────────────────────────────────────────────
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _SummaryTab(result: r),
                    _loadingData
                        ? const Center(
                            child: CircularProgressIndicator(
                                color: AppColors.accentRoyal))
                        : _isExamActive
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.xl),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.lock_clock_outlined, color: AppColors.warning, size: 52),
                                      const SizedBox(height: 16),
                                      Text('Review Locked', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                                      const SizedBox(height: 8),
                                      Text('Answers are hidden while the exam is still active. Please check back once your teacher deactivates the exam.', 
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary, height: 1.5)),
                                    ],
                                  ),
                                ),
                              )
                            : _ReviewTab(
                                questions: _questions,
                                answerMap: _answerMap,
                              ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingState(BuildContext context) {
    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(children: [
            GestureDetector(
              onTap: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const StudentDashboard()),
                (_) => false,
              ),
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
            const AppLogo(size: 26, showText: true),
            const Spacer(),
          ]),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_clock_outlined, color: AppColors.warning, size: 64),
                  const SizedBox(height: 24),
                  Text('Exam Submitted!', style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 12),
                  Text('Your score and results are hidden because the exam is still ongoing for other students.', 
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary, height: 1.5)),
                  const SizedBox(height: 8),
                  Text('Please check back on the dashboard once your teacher deactivates the exam.', 
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textMuted, height: 1.5)),
                  const SizedBox(height: 32),
                  GlowButton(
                    label: 'Back to Dashboard',
                    onTap: () => Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const StudentDashboard()),
                      (_) => false,
                    ),
                  )
                ],
              ),
            ),
          ),
        ),
      ]
    );
  }
}

// ── Summary tab ────────────────────────────────────────────────────────────────
class _SummaryTab extends StatelessWidget {
  final ExamResult result;
  const _SummaryTab({required this.result});

  @override
  Widget build(BuildContext context) {
    final r = result;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(children: [
        // Celebration
        Text(r.passed ? '🎉 Excellent Performance!' : '📚 Keep Practicing!',
            style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700,
                color: AppColors.textPrimary),
            textAlign: TextAlign.center)
            .animate(delay: 300.ms).fadeIn(),
        const SizedBox(height: 4),
        Text(r.passed ? 'Keep up the great work.' : 'Review your answers below.',
            style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary))
            .animate(delay: 350.ms).fadeIn(),
        const SizedBox(height: AppSpacing.lg),

        // Detailed stats card
        GlowCard(
          child: Column(children: [
            _StatRow('Total Questions',  '${r.totalQuestions}',                       AppColors.accentRoyal),
            const _Div(),
            _StatRow('Correct Answers',  '${r.correctAnswers}',                       AppColors.success),
            const _Div(),
            _StatRow('Wrong Answers',    '${r.wrongAnswers}',                         AppColors.error),
            const _Div(),
            _StatRow('Skipped',          '${r.skippedAnswers}',                       AppColors.warning),
            const _Div(),
            _StatRow('Score',            '${r.score}%',                               AppColors.accentRoyal),
            const _Div(),
            _StatRow('Accuracy',         '${r.accuracy.toStringAsFixed(1)}%',         AppColors.accentCyan),
            const _Div(),
            _StatRow('Time Taken',        r.formattedTime,                             AppColors.info),
            const _Div(),
            _StatRow('Grade',             r.grade,
                r.passed ? AppColors.success : AppColors.error),
          ]),
        ).animate(delay: 400.ms).fadeIn(),
        const SizedBox(height: AppSpacing.lg),

        GlowButton(
          label: 'View Leaderboard',
          icon: Icons.emoji_events_outlined,
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const LeaderboardScreen())),
        ).animate(delay: 500.ms).fadeIn(),
        const SizedBox(height: AppSpacing.sm),
        GlowButton(
          label: 'Back to Dashboard',
          isOutlined: true,
          onTap: () => Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const StudentDashboard()),
              (_) => false),
        ).animate(delay: 600.ms).fadeIn(),
        const SizedBox(height: AppSpacing.xl),
      ]),
    );
  }
}

// ── Review tab ─────────────────────────────────────────────────────────────────
class _ReviewTab extends StatelessWidget {
  final List<Question>             questions;
  final Map<String, StudentAnswer> answerMap;

  const _ReviewTab({required this.questions, required this.answerMap});

  @override
  Widget build(BuildContext context) {
    if (questions.isEmpty) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.quiz_outlined, color: AppColors.textMuted, size: 52),
          const SizedBox(height: 14),
          Text('Question data unavailable.',
              style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary)),
        ]),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: questions.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, i) {
        final q          = questions[i];
        final sa         = answerMap[q.id];
        final selectedIdx = sa?.selectedOption;
        final selectedText = sa?.selectedAnswer;
        final isCorrect   = sa?.isCorrect ?? false;
        final isSkipped   = (q.type == 'short_answer') ? (selectedText == null || selectedText.isEmpty) : (selectedIdx == null);

        final headerColor = isSkipped ? AppColors.warning
            : isCorrect ? AppColors.success : AppColors.error;

        return GlowCard(
          borderColor: headerColor.withValues(alpha: 0.35),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Header row
            Row(children: [
              _QBadge(index: i, color: headerColor),
              const Spacer(),
              _StatusChip(isCorrect: isCorrect, isSkipped: isSkipped),
            ]),
            const SizedBox(height: 10),
            Text(q.questionText, style: GoogleFonts.poppins(
                fontSize: 14, fontWeight: FontWeight.w500,
                color: AppColors.textPrimary, height: 1.55)),
            if (q.imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Image.network(
                  q.imageUrl!,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, progress) {
                    if (progress == null) return child;
                    return SizedBox(
                      height: 160,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: progress.expectedTotalBytes != null
                              ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                              : null,
                          color: AppColors.accentRoyal,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (_, __, ___) => Container(
                    height: 100,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.bgCardLight.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Center(
                      child: Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),

            // Options OR Short Answer Result
            if (q.type == 'short_answer') ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: isCorrect ? AppColors.success.withValues(alpha: 0.08) : AppColors.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: isCorrect ? AppColors.success : AppColors.error, width: 1),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your Answer:', style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text(selectedText ?? '(Not answered)', style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w700, 
                      color: isCorrect ? AppColors.success : AppColors.error)),
                  if (!isCorrect) ...[
                    const SizedBox(height: 8),
                    Text('Correct Answer:', style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary)),
                    const SizedBox(height: 2),
                    Text(q.correctAnswer ?? '', style: GoogleFonts.poppins(
                        fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.success)),
                  ],
                ]),
              ),
            ] else ...[
              // MCQ options
              ...q.options.asMap().entries.map((e) {
                final idx       = e.key;
                final optText   = e.value;
                final isAnswer  = idx == q.correctOption;
                final isChosen  = idx == selectedIdx;

                Color bg     = AppColors.bgCardLight.withValues(alpha: 0.4);
                Color border = AppColors.borderSubtle;
                Color text   = AppColors.textSecondary;
                Widget? trail;

                if (isAnswer) {
                  bg     = AppColors.success.withValues(alpha: 0.12);
                  border = AppColors.success;
                  text   = AppColors.success;
                  trail  = const Icon(Icons.check_circle, color: AppColors.success, size: 17);
                }
                if (isChosen && !isAnswer) {
                  bg     = AppColors.error.withValues(alpha: 0.12);
                  border = AppColors.error;
                  text   = AppColors.error;
                  trail  = const Icon(Icons.cancel, color: AppColors.error, size: 17);
                }

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: border,
                          width: (isAnswer || isChosen) ? 1.5 : 1),
                    ),
                    child: Row(children: [
                      Container(
                        width: 24, height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: (isAnswer || isChosen) ? border.withValues(alpha: 0.2) : AppColors.bgCard,
                          border: Border.all(color: border),
                        ),
                        child: Center(child: Text(String.fromCharCode(65 + idx),
                            style: GoogleFonts.poppins(fontSize: 10,
                                fontWeight: FontWeight.w700, color: border))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(optText, style: GoogleFonts.poppins(
                          fontSize: 12, color: text,
                          fontWeight: (isAnswer || isChosen)
                              ? FontWeight.w600 : FontWeight.w400))),
                      if (trail != null) trail,
                    ]),
                  ),
                );
              }),
            ],

            // Skipped note
            if (isSkipped) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  border: Border.all(color: AppColors.info.withValues(alpha: 0.3)),
                ),
                child: Row(children: [
                  const Icon(Icons.info_outline, color: AppColors.info, size: 13),
                  const SizedBox(width: 6),
                  Text(
                    q.type == 'short_answer' && q.correctAnswer != null
                        ? 'Correct: ${q.correctAnswer}'
                        : 'Correct: ${String.fromCharCode(65 + q.correctOption)}',
                    style: GoogleFonts.poppins(fontSize: 11, color: AppColors.info)),
                ]),
              ),
            ],
          ]),
        ).animate(delay: Duration(milliseconds: 40 * i)).fadeIn().slideY(begin: 0.04, end: 0);
      },
    );
  }
}

// ── Micro-widgets ──────────────────────────────────────────────────────────────
class _MiniStat extends StatelessWidget {
  final IconData icon; final String label; final Color color;
  const _MiniStat(this.icon, this.label, this.color);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Row(children: [
      Icon(icon, color: color, size: 12),
      const SizedBox(width: 5),
      Text(label, style: GoogleFonts.poppins(
          fontSize: 11, color: AppColors.textSecondary)),
    ]),
  );
}

class _StatRow extends StatelessWidget {
  final String label, value; final Color color;
  const _StatRow(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Row(children: [
    Text(label, style: GoogleFonts.poppins(
        fontSize: 13, color: AppColors.textSecondary)),
    const Spacer(),
    Text(value, style: GoogleFonts.poppins(
        fontSize: 14, fontWeight: FontWeight.w700, color: color)),
  ]);
}

class _Div extends StatelessWidget {
  const _Div();
  @override
  Widget build(BuildContext context) =>
      const Divider(color: AppColors.borderSubtle, height: 18);
}

class _QBadge extends StatelessWidget {
  final int index; final Color color;
  const _QBadge({required this.index, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(AppRadius.xs),
    ),
    child: Text('Q${index + 1}', style: GoogleFonts.poppins(
        fontSize: 11, fontWeight: FontWeight.w700, color: color)),
  );
}

class _StatusChip extends StatelessWidget {
  final bool isCorrect, isSkipped;
  const _StatusChip({required this.isCorrect, required this.isSkipped});
  @override
  Widget build(BuildContext context) {
    final color = isSkipped ? AppColors.warning
        : isCorrect ? AppColors.success : AppColors.error;
    final label = isSkipped ? 'Skipped'
        : isCorrect ? 'Correct' : 'Wrong';
    final icon  = isSkipped ? Icons.remove_circle_outline
        : isCorrect ? Icons.check_circle_outline : Icons.cancel_outlined;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 12),
        const SizedBox(width: 4),
        Text(label, style: GoogleFonts.poppins(
            fontSize: 10, fontWeight: FontWeight.w700, color: color)),
      ]),
    );
  }
}
