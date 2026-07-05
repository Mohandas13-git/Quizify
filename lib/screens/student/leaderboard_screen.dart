// lib/screens/student/leaderboard_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  List<LeaderboardEntry> _entries = [];
  List<Exam> _exams = [];
  Exam? _selectedExam;
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _loadExams(); }

  Future<void> _loadExams() async {
    try {
      final state = context.read<AppState>();
      final exams = await state.examService.getExamsForLeaderboard();
      if (mounted) {
        setState(() {
          _exams = exams;
          if (exams.isNotEmpty) {
            _selectedExam = exams.first;
          }
        });
        if (exams.isNotEmpty) {
          _loadLeaderboard(exams.first.id);
        } else {
          _loadLeaderboard(null);
        }
      }
    } catch (_) { _loadLeaderboard(null); }
  }

  Future<void> _loadLeaderboard(String? examId) async {
    setState(() { _loading = true; _error = null; });
    try {
      final state = context.read<AppState>();
      final data = examId != null
          ? await state.resultService.getLeaderboard(examId)
          : await state.resultService.getGlobalLeaderboard();
      if (mounted) setState(() { _entries = data; _loading = false; });
    } on AppException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  String? get _currentUserId => context.read<AppState>().currentUser?.id;

  @override
  Widget build(BuildContext context) {
    return GlowScaffold(
      child: SafeArea(
        child: RefreshIndicator(
          color: AppColors.accentRoyal,
          backgroundColor: AppColors.bgCard,
          onRefresh: () => _loadLeaderboard(_selectedExam?.id),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const AppLogo(size: 28, showText: true),
                          const Spacer(),
                          if (_exams.isNotEmpty)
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
                                  Text(
                                    _selectedExam != null
                                        ? _selectedExam!.title.split(' ').take(2).join(' ')
                                        : 'All Exams',
                                    style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary)),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.keyboard_arrow_down,
                                      color: AppColors.textSecondary, size: 14),
                                ]),
                              ),
                            ),
                        ],
                      ).animate().fadeIn(duration: 400.ms),
                      const SizedBox(height: AppSpacing.md),
                      Text('Leaderboard', style: GoogleFonts.poppins(
                          fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.textPrimary))
                          .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                      const SizedBox(height: AppSpacing.lg),

                      if (!_loading && _entries.length >= 3)
                        _Podium(entries: _entries.take(3).toList(),
                            currentUserId: _currentUserId)
                            .animate(delay: 200.ms).fadeIn(),
                      if (!_loading && _entries.length >= 3)
                        const SizedBox(height: AppSpacing.lg),
                    ],
                  ),
                ),
              ),

              if (_loading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator(color: AppColors.accentRoyal)))
              else if (_error != null)
                SliverFillRemaining(child: Center(
                  child: Text(_error!, style: GoogleFonts.poppins(
                      fontSize: 13, color: AppColors.textSecondary))))
              else if (_entries.isEmpty)
                SliverFillRemaining(child: Center(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.emoji_events_outlined, color: AppColors.textMuted, size: 56),
                    const SizedBox(height: 16),
                    Text('No results yet for this exam.',
                        style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textSecondary)),
                  ]),
                ))
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, i) {
                        final entry = _entries[i];
                        final isMe = entry.userId == _currentUserId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: GlowCard(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            borderColor: isMe ? AppColors.accentRoyal : AppColors.borderGlow,
                            shadows: isMe ? AppShadows.glowPurple : AppShadows.glowCard,
                            child: Row(
                              children: [
                                SizedBox(width: 34, child: _RankBadge(rank: entry.rank)),
                                _Avatar(name: entry.userName, isMe: isMe),
                                const SizedBox(width: 12),
                                Expanded(child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Text(entry.userName, style: GoogleFonts.poppins(
                                          fontSize: 13, fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary)),
                                      if (isMe) ...[
                                        const SizedBox(width: 6),
                                        const GlowBadge(label: 'You', color: AppColors.accentRoyal),
                                      ],
                                    ]),
                                    if (entry.usn != null)
                                      Text(entry.usn!, style: GoogleFonts.poppins(
                                          fontSize: 10, color: AppColors.textMuted)),
                                  ],
                                )),
                                Text('${entry.score.toInt()}%', style: GoogleFonts.poppins(
                                    fontSize: 17, fontWeight: FontWeight.w700,
                                    color: isMe ? AppColors.accentRoyal : AppColors.textPrimary)),
                              ],
                            ),
                          ).animate(delay: Duration(milliseconds: 250 + i * 50))
                              .fadeIn().slideX(begin: 0.05, end: 0),
                        );
                      },
                      childCount: _entries.length,
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
            ],
          ),
        ),
      ),
    );
  }

  void _showExamPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 40, height: 4,
                decoration: BoxDecoration(color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.full)))),
            const SizedBox(height: AppSpacing.md),
            Text('Select Exam', style: GoogleFonts.poppins(
                fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            ..._exams.map((e) => ListTile(
              title: Text(e.title, style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textPrimary)),
              trailing: _selectedExam?.id == e.id
                  ? const Icon(Icons.check, color: AppColors.accentRoyal) : null,
              onTap: () {
                Navigator.pop(context);
                setState(() => _selectedExam = e);
                _loadLeaderboard(e.id);
              },
            )),
          ],
        ),
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  final List<LeaderboardEntry> entries;
  final String? currentUserId;
  const _Podium({required this.entries, this.currentUserId});

  @override
  Widget build(BuildContext context) {
    final order = [entries[1], entries[0], entries[2]];
    final heights = [82.0, 108.0, 66.0];
    final colors = [const Color(0xFFC0C0C0), const Color(0xFFFFD700), const Color(0xFFCD7F32)];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(3, (i) {
        final e = order[i];
        final isFirst = i == 1;
        final isMe = e.userId == currentUserId;
        return Expanded(
          child: Column(children: [
            Container(
              width: isFirst ? 70 : 54, height: isFirst ? 70 : 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.primaryButtonGradient,
                border: Border.all(color: isMe ? AppColors.accentRoyal : colors[i], width: 2.5),
                boxShadow: [BoxShadow(color: colors[i].withValues(alpha: 0.45), blurRadius: isFirst ? 20 : 12)],
              ),
              child: Center(child: Text(e.userName.isNotEmpty ? e.userName[0] : '?',
                  style: GoogleFonts.poppins(fontSize: isFirst ? 24 : 18,
                      fontWeight: FontWeight.w800, color: Colors.white))),
            ),
            const SizedBox(height: 6),
            if (isFirst) const Text('👑', style: TextStyle(fontSize: 16))
            else const SizedBox(height: 20),
            Text(e.userName.split(' ').first, overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600,
                    color: isMe ? AppColors.accentRoyal : AppColors.textPrimary)),
            Text('${e.score.toInt()}%', style: GoogleFonts.poppins(
                fontSize: 13, fontWeight: FontWeight.w700, color: colors[i])),
            const SizedBox(height: 6),
            Container(
              height: heights[i],
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [colors[i].withValues(alpha: 0.3), colors[i].withValues(alpha: 0.08)]),
                borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(8), topRight: Radius.circular(8)),
                border: Border.all(color: colors[i].withValues(alpha: 0.4)),
              ),
              child: Center(child: Text('#${e.rank}', style: GoogleFonts.poppins(
                  fontSize: isFirst ? 22 : 16, fontWeight: FontWeight.w800, color: colors[i]))),
            ),
          ]),
        );
      }),
    );
  }
}

class _RankBadge extends StatelessWidget {
  final int rank;
  const _RankBadge({required this.rank});
  @override
  Widget build(BuildContext context) {
    if (rank <= 3) {
      return Text(rank == 1 ? '🥇' : rank == 2 ? '🥈' : '🥉',
          style: const TextStyle(fontSize: 18));
    }
    return Text('#$rank', style: GoogleFonts.poppins(
        fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted));
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final bool isMe;
  const _Avatar({required this.name, required this.isMe});
  @override
  Widget build(BuildContext context) => Container(
    width: 38, height: 38,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: AppColors.primaryButtonGradient,
      boxShadow: isMe ? AppShadows.glowPurple : [],
    ),
    child: Center(child: Text(name.isNotEmpty ? name[0] : '?',
        style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white))),
  );
}
