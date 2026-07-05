// lib/screens/student/results_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';
import 'result_detail_screen.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});
  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  List<ExamResult> _results = [];
  bool             _loading = true;
  String?          _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final uid  = context.read<AppState>().currentUser?.id ?? '';
      final data = await context.read<AppState>()
          .resultService.getStudentResults(uid);
      if (mounted) setState(() { _results = data; _loading = false; });
    } on AppException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  String get _avg => _results.isEmpty ? '—'
      : '${(_results.map((r) => r.score).reduce((a, b) => a + b) / _results.length).round()}%';
  String get _best => _results.isEmpty ? '—'
      : '${_results.map((r) => r.score).reduce((a, b) => a > b ? a : b)}%';

  @override
  Widget build(BuildContext context) {
    return GlowScaffold(
      child: SafeArea(
        child: RefreshIndicator(
          color: AppColors.accentRoyal,
          backgroundColor: AppColors.bgCard,
          onRefresh: _load,
          child: CustomScrollView(slivers: [
            // Header + stats
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const AppLogo(size: 28, showText: true)
                      .animate().fadeIn(),
                  const SizedBox(height: AppSpacing.md),
                  Text('My Results', style: GoogleFonts.poppins(
                      fontSize: 26, fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary))
                      .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                  const SizedBox(height: 4),
                  Text('Pull down to refresh', style: GoogleFonts.poppins(
                      fontSize: 12, color: AppColors.textSecondary))
                      .animate(delay: 150.ms).fadeIn(),
                  const SizedBox(height: AppSpacing.lg),
                  Row(children: [
                    Expanded(child: StatCard(value: _avg,  label: 'Avg Score',
                        icon: Icons.bar_chart, accentColor: AppColors.accentRoyal)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: StatCard(value: _best, label: 'Best Score',
                        icon: Icons.star_outline, accentColor: AppColors.warning)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: StatCard(value: '${_results.length}', label: 'Total',
                        icon: Icons.check_circle_outline, accentColor: AppColors.success)),
                  ]).animate(delay: 200.ms).fadeIn(),
                  const SizedBox(height: AppSpacing.lg),
                ]),
              ),
            ),

            // Loading
            if (_loading)
              const SliverFillRemaining(child: Center(
                  child: CircularProgressIndicator(color: AppColors.accentRoyal)))

            // Error
            else if (_error != null)
              SliverFillRemaining(child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.error_outline, color: AppColors.error, size: 48),
                    const SizedBox(height: 16),
                    Text(_error!, textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(fontSize: 13,
                            color: AppColors.textSecondary)),
                    const SizedBox(height: 16),
                    GlowButton(label: 'Retry', isOutlined: true,
                        onTap: _load, width: 120, height: 42),
                  ]),
                ),
              ))

            // Empty
            else if (_results.isEmpty)
              SliverFillRemaining(child: Center(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.assignment_outlined,
                      color: AppColors.textMuted, size: 56),
                  const SizedBox(height: 16),
                  Text('No results yet.\nComplete your first exam!',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontSize: 14,
                          color: AppColors.textSecondary, height: 1.6)),
                ]),
              ))

            // List
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) {
                      final r = _results[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: GlowCard(
                          // questions = null → ResultDetailScreen fetches from DB
                          onTap: () => Navigator.push(context,
                              MaterialPageRoute(
                                builder: (_) => ResultDetailScreen(result: r),
                              )),
                          child: Row(children: [
                            Container(
                              width: 44, height: 44,
                              decoration: BoxDecoration(
                                color: (r.passed ? AppColors.success : AppColors.error)
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Icon(
                                r.passed
                                    ? Icons.check_circle_outline
                                    : Icons.cancel_outlined,
                                color: r.passed ? AppColors.success : AppColors.error,
                                size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.examTitle, style: GoogleFonts.poppins(
                                    fontSize: 13, fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary)),
                                const SizedBox(height: 3),
                                Text('${r.correctAnswers}/${r.totalQuestions} '
                                    'correct  •  ${r.formattedTime}',
                                    style: GoogleFonts.poppins(fontSize: 11,
                                        color: AppColors.textSecondary)),
                                Text(_fmtDate(r.submittedAt),
                                    style: GoogleFonts.poppins(fontSize: 10,
                                        color: AppColors.textMuted)),
                              ],
                            )),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text('${r.score}%', style: GoogleFonts.poppins(
                                  fontSize: 18, fontWeight: FontWeight.w700,
                                  color: r.passed
                                      ? AppColors.accentRoyal : AppColors.error)),
                              const SizedBox(height: 4),
                              GlowBadge(
                                label: r.passed ? 'Passed' : 'Failed',
                                color: r.passed ? AppColors.success : AppColors.error,
                              ),
                            ]),
                          ]),
                        ).animate(
                            delay: Duration(milliseconds: 250 + i * 70))
                            .fadeIn().slideX(begin: 0.08, end: 0),
                      );
                    },
                    childCount: _results.length,
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
          ]),
        ),
      ),
    );
  }

  String _fmtDate(DateTime dt) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun',
        'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${m[dt.month-1]} ${dt.day}, ${dt.year}';
  }
}
