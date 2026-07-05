// lib/screens/teacher/teacher_results_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/passing_threshold.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';

class TeacherResultsScreen extends StatefulWidget {
  final String? initialExamId;
  const TeacherResultsScreen({super.key, this.initialExamId});
  @override
  State<TeacherResultsScreen> createState() => _TeacherResultsScreenState();
}

class _TeacherResultsScreenState extends State<TeacherResultsScreen> {
  List<Exam> _exams = [];
  List<ExamResult> _results = [];
  Exam? _selected;
  bool _loadingExams = true;
  bool _loadingResults = false;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    await _loadExams();
    if (widget.initialExamId != null && _exams.isNotEmpty) {
      final match = _exams.where((e) => e.id == widget.initialExamId).firstOrNull;
      if (match != null) {
        setState(() => _selected = match);
        _loadResults(match.id);
      }
    }
  }

  Future<void> _loadExams() async {
    try {
      final state = context.read<AppState>();
      final uid   = state.currentUser?.id;
      if (uid == null) return;
      final exams = await state.examService.getTeacherExams(uid);
      if (mounted) {
        setState(() {
          _exams = exams;
          _loadingExams = false;
          if (exams.isNotEmpty) {
            _selected = exams.first;
          }
        });
        if (exams.isNotEmpty) {
          _loadResults(exams.first.id);
        }
      }
    } on AppException catch (e) {
      if (mounted) setState(() { _error = e.message; _loadingExams = false; });
    }
  }

  Future<void> _loadResults(String examId) async {
    setState(() { _loadingResults = true; _error = null; });
    try {
      final data = await context.read<AppState>().resultService.getExamResults(examId);
      if (mounted) setState(() { _results = data; _loadingResults = false; });
    } on AppException catch (e) {
      if (mounted) setState(() { _error = e.message; _loadingResults = false; });
    }
  }

  // Computed stats
  String get _avg => _results.isEmpty ? '—'
      : '${(_results.map((r) => r.score).reduce((a,b) => a+b) / _results.length).round()}%';
  String get _passRate => _results.isEmpty ? '—'
      : '${(_results.where((r) => r.passed).length / _results.length * 100).round()}% (this exam)';
  String get _best => _results.isEmpty ? '—'
      : '${_results.map((r) => r.score).reduce((a,b) => a > b ? a : b)}%';

  @override
  Widget build(BuildContext context) {
    return GlowScaffold(
      child: SafeArea(
        child: RefreshIndicator(
          color: AppColors.accentRoyal,
          backgroundColor: AppColors.bgCard,
          onRefresh: _loadExams,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const AppLogo(size: 28, showText: true),
                        const Spacer(),
                        if (!_loadingExams && _exams.isNotEmpty)
                          GestureDetector(
                            onTap: _showExamPicker,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.bgCardLight.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(AppRadius.full),
                                border: Border.all(color: AppColors.borderSubtle),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(_selected != null
                                    ? _selected!.title.split(' ').take(2).join(' ')
                                    : 'Select Exam',
                                    style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary)),
                                const SizedBox(width: 4),
                                const Icon(Icons.keyboard_arrow_down,
                                    color: AppColors.textSecondary, size: 14),
                              ]),
                            ),
                          ),
                      ]).animate().fadeIn(duration: 400.ms),
                      const SizedBox(height: AppSpacing.md),
                      Text('Exam Results', style: GoogleFonts.poppins(
                          fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.textPrimary))
                          .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                      const SizedBox(height: AppSpacing.lg),

                      // Summary stats
                      Row(children: [
                        Expanded(child: StatCard(value: _avg, label: 'Average Score',
                            icon: Icons.bar_chart, accentColor: AppColors.accentRoyal)),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: StatCard(value: _passRate, label: 'Pass Rate',
                            icon: Icons.check_circle_outline, accentColor: AppColors.success)),
                      ]).animate(delay: 200.ms).fadeIn(),
                      const SizedBox(height: AppSpacing.sm),
                      Row(children: [
                        Expanded(child: StatCard(value: _best, label: 'Highest Score',
                            icon: Icons.star_outline, accentColor: AppColors.warning)),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: StatCard(value: '${_results.length}', label: 'Submissions',
                            icon: Icons.people_outline, accentColor: AppColors.info)),
                      ]).animate(delay: 250.ms).fadeIn(),
                      const SizedBox(height: AppSpacing.lg),

                      // Table header
                      if (!_loadingResults && _results.isNotEmpty)
                        GlowCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          gradient: const LinearGradient(
                              colors: [Color(0xFF0F1E38), Color(0xFF13244A)]),
                          borderColor: AppColors.accentBlue.withValues(alpha: 0.3),
                          child: const Row(children: [
                            _TH('#', w: 30),
                            _TH('Student', flex: 3),
                            _TH('USN', flex: 3),
                            _TH('Score', flex: 2),
                            _TH('Time', flex: 2),
                          ]),
                        ).animate(delay: 300.ms).fadeIn(),
                      if (!_loadingResults && _results.isNotEmpty)
                        const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ),

              // States
              if (_loadingExams || _loadingResults)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator(color: AppColors.accentRoyal)))
              else if (_error != null)
                SliverFillRemaining(child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.error_outline, color: AppColors.error, size: 48),
                      const SizedBox(height: 16),
                      Text(_error!, textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary)),
                      const SizedBox(height: 16),
                      GlowButton(label: 'Retry', isOutlined: true,
                          onTap: () => _selected != null ? _loadResults(_selected!.id) : _loadExams(),
                          width: 120, height: 42),
                    ]),
                  ),
                ))
              else if (_results.isEmpty)
                SliverFillRemaining(child: Center(child: Column(
                  mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.assignment_outlined, color: AppColors.textMuted, size: 56),
                  const SizedBox(height: 16),
                  Text('No submissions yet for this exam.',
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textSecondary)),
                ])))
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, i) {
                        final r = _results[i];
                        final rank = i + 1;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: GlowCard(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            borderColor: rank <= 3
                                ? _rankColor(rank).withValues(alpha: 0.4) : AppColors.borderGlow,
                            child: Row(children: [
                              SizedBox(width: 30, child: _RankCell(rank)),
                              Expanded(flex: 3, child: Row(children: [
                                _MiniAvatar(name: r.userName ?? '?'),
                                const SizedBox(width: 8),
                                Expanded(child: Text(
                                  (r.userName ?? '—').split(' ').first,
                                  style: GoogleFonts.poppins(fontSize: 12,
                                      fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                  overflow: TextOverflow.ellipsis,
                                )),
                              ])),
                              Expanded(flex: 3, child: Text(r.usn ?? '—',
                                  style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary))),
                              Expanded(flex: 2, child: _ScoreBadge(
                                score: r.score,
                                passingMarks: r.passingMarks,
                              )),
                              Expanded(flex: 2, child: Text(r.formattedTime,
                                  style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textMuted))),
                            ]),
                          ).animate(delay: Duration(milliseconds: 350 + i * 50))
                              .fadeIn().slideX(begin: 0.04, end: 0),
                        );
                      },
                      childCount: _results.length,
                    ),
                  ),
                ),

              // Export buttons
              if (!_loadingResults && _results.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(children: [
                      Expanded(child: GlowButton(
                          label: 'Export CSV', 
                          icon: Icons.download_outlined,
                          isOutlined: true, 
                          isLoading: _exporting,
                          onTap: _exportCsv)),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: GlowButton(
                          label: 'Summary',
                          icon: Icons.analytics_outlined,
                          onTap: () {
                            if (_results.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text('No results for this exam yet.',
                                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.white)),
                                backgroundColor: AppColors.info,
                                behavior: SnackBarBehavior.floating,
                              ));
                              return;
                            }
                            final avg = _results.map((r) => r.score).reduce((a, b) => a + b) / _results.length;
                            final passed = _results.where((r) => r.passed).length;
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(
                                '${_results.length} submissions · Avg ${avg.round()}% · $passed passed',
                                style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
                              ),
                              backgroundColor: AppColors.success,
                              behavior: SnackBarBehavior.floating,
                            ));
                          })),
                    ]).animate(delay: 600.ms).fadeIn(),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportCsv() async {
    if (_selected == null) return;
    setState(() => _exporting = true);
    try {
      await context.read<AppState>().resultService.exportResultsCsv(_selected!.id, _selected!.title);
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12, color: Colors.white)),
        backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showExamPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (_) => _ExamPickerSheet(
        exams: _exams,
        selected: _selected,
        onSelect: (e) {
          setState(() => _selected = e);
          _loadResults(e.id);
        },
      ),
    );
  }

  Color _rankColor(int r) {
    if (r == 1) return const Color(0xFFFFD700);
    if (r == 2) return const Color(0xFFC0C0C0);
    return const Color(0xFFCD7F32);
  }
}

class _TH extends StatelessWidget {
  final String text; final int? flex; final double? w;
  const _TH(this.text, {this.flex, this.w});
  @override
  Widget build(BuildContext context) {
    final child = Text(text, style: GoogleFonts.poppins(
        fontSize: 10, fontWeight: FontWeight.w700,
        color: AppColors.textSecondary, letterSpacing: 0.5));
    if (w != null) return SizedBox(width: w, child: child);
    return Expanded(flex: flex ?? 1, child: child);
  }
}

class _RankCell extends StatelessWidget {
  final int rank;
  const _RankCell(this.rank);
  @override
  Widget build(BuildContext context) {
    if (rank <= 3) {
      return Text(rank == 1 ? '🥇' : rank == 2 ? '🥈' : '🥉',
        style: const TextStyle(fontSize: 16));
    }
    return Text('$rank', style: GoogleFonts.poppins(
        fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted));
  }
}

class _MiniAvatar extends StatelessWidget {
  final String name;
  const _MiniAvatar({required this.name});
  @override
  Widget build(BuildContext context) => Container(
    width: 28, height: 28,
    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.primaryButtonGradient),
    child: Center(child: Text(name.isNotEmpty ? name[0] : '?',
        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white))),
  );
}

class _ScoreBadge extends StatelessWidget {
  final int score;
  final int passingMarks;
  const _ScoreBadge({required this.score, required this.passingMarks});
  Color get _color => PassingThreshold.scoreColor(score, passingMarks);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: _color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(AppRadius.xs),
      border: Border.all(color: _color.withValues(alpha: 0.3)),
    ),
    child: Text('$score%', style: GoogleFonts.poppins(
        fontSize: 12, fontWeight: FontWeight.w700, color: _color)),
  );
}

class _ExamPickerSheet extends StatefulWidget {
  final List<Exam> exams;
  final Exam? selected;
  final ValueChanged<Exam> onSelect;

  const _ExamPickerSheet({required this.exams, this.selected, required this.onSelect});

  @override
  State<_ExamPickerSheet> createState() => _ExamPickerSheetState();
}

class _ExamPickerSheetState extends State<_ExamPickerSheet> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.exams.where((e) {
      final q = _searchQuery.toLowerCase();
      return e.title.toLowerCase().contains(q) || e.course.toLowerCase().contains(q) || e.examCode.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Center(child: Container(width: 40, height: 4,
                decoration: BoxDecoration(color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.full)))),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text('Select Exam', style: GoogleFonts.poppins(
                      fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            GlowInput(
              hint: 'Search by title, course, code...',
              prefixIcon: Icons.search,
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final e = filtered[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.title, style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textPrimary)),
                    subtitle: Text('${e.course} • ${e.examCode}', style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textMuted)),
                    trailing: widget.selected?.id == e.id
                        ? const Icon(Icons.check, color: AppColors.accentRoyal) : null,
                    onTap: () {
                      widget.onSelect(e);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
