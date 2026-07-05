// lib/screens/teacher/teacher_dashboard.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';
import 'create_exam_screen.dart';
import 'question_editor_screen.dart';
import 'teacher_results_screen.dart';
import '../student/notifications_screen.dart';
import 'student_list_screen.dart';
import '../welcome_screen.dart';
import '../../widgets/dashboard_stats_chart.dart';
import '../async_dashboard_scaffold.dart';

class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key});
  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  int _navIndex = 0;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _navIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onTabSwitch(int index) {
    setState(() => _navIndex = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlowScaffold(
      bottomNavigationBar:
          _TeacherNav(currentIndex: _navIndex, onTap: _onTabSwitch),
      child: PageView(
        controller: _pageController,
        onPageChanged: (index) => setState(() => _navIndex = index),
        children: [
          _TeacherHome(onTabSwitch: _onTabSwitch),
          const CreateExamScreen(),
          const TeacherResultsScreen(),
          const _TeacherProfile(),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// HOME TAB
// ═════════════════════════════════════════════════════════════════════════════
class _TeacherHome extends StatefulWidget {
  final void Function(int) onTabSwitch;
  const _TeacherHome({required this.onTabSwitch});
  @override
  State<_TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<_TeacherHome> {
  List<Exam> _exams = [];
  Map<String, int> _stats = {};
  int _unread = 0;
  bool _loading = true;
  String? _error;
  String? _togglingId; // exam being toggled active/inactive
  String? _deletingId; // exam being deleted

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      final tid = state.currentUser?.id;
      if (tid == null) {
        setState(() {
          _loading = false;
          _error = 'Not logged in. Please sign in again.';
        });
        return;
      }
      final examsFuture = state.examService.getTeacherExams(tid);
      final statsFuture = state.resultService.getTeacherStats(tid);
      final unreadFuture =
          state.notificationService.getUnreadCount(tid).catchError((_) => 0);

      final responses = await Future.wait([
        examsFuture,
        statsFuture,
        unreadFuture,
      ]);

      if (mounted) {
        setState(() {
          _exams = responses[0] as List<Exam>;
          _stats = responses[1] as Map<String, int>;
          _unread = responses[2] as int;
          _loading = false;
        });
      }
    } on AppException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _loading = false;
        });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Could not load dashboard. Check your connection and pull to refresh.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _deleteExam(Exam exam) async {
    final confirm = await showGlowConfirmLocal(
      context,
      title: 'Delete Exam?',
      body:
          'This will permanently remove "${exam.title}" and all student results. This cannot be undone.',
      confirmLabel: 'Delete Forever',
      isDestructive: true,
    );

    if (confirm != true) return;

    if (!mounted) return;
    final appState = context.read<AppState>();
    setState(() => _deletingId = exam.id);
    try {
      await appState.examService.deleteExam(exam.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Exam deleted successfully',
              style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
      await _load();
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(e.message, style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  Future<void> _toggleExam(Exam exam) async {
    setState(() => _togglingId = exam.id);
    try {
      await context
          .read<AppState>()
          .examLifecycle
          .setActive(exam.id, active: !exam.isActive);
      await _load();
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(e.message, style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _togglingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;
    final fullName = user?.fullName ?? 'Teacher';
    final avatarChar = getInitial(user?.fullName);
    // If it's a prefix, take the next one
    final parts =
        fullName.trim().split(' ').where((s) => s.isNotEmpty).toList();
    String displayFirstName = parts.isNotEmpty ? parts.first : 'Teacher';
    final prefixes = [
      'prof',
      'professor',
      'dr',
      'mr',
      'ms',
      'mrs',
      'dean',
      'hod'
    ];
    if (parts.length > 1 &&
        prefixes.contains(parts.first.toLowerCase().replaceAll('.', ''))) {
      displayFirstName = parts[1];
    }
    return AsyncDashboardScaffold(
      isLoading: _loading,
      error: _error,
      onRefresh: _load,
      child: CustomScrollView(slivers: [
        // ── Header ─────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row
                Row(children: [
                  const AppLogo(size: 28, showText: true),
                  const Spacer(),
                  Text('Teacher',
                      style: GoogleFonts.poppins(
                          fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(width: 8),
                  // Notification bell
                  GestureDetector(
                    onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const NotificationsScreen()))
                        .then((_) => _load()),
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.bgCardLight.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: const Icon(Icons.notifications_outlined,
                            color: AppColors.textSecondary, size: 18),
                      ),
                      if (_unread > 0)
                        Positioned(
                          top: -4,
                          right: -4,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.error,
                              boxShadow: [
                                BoxShadow(
                                    color:
                                        AppColors.error.withValues(alpha: 0.5),
                                    blurRadius: 6)
                              ],
                            ),
                            child: Center(
                                child: Text(_unread > 9 ? '9+' : '$_unread',
                                    style: GoogleFonts.poppins(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white))),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  // Avatar
                  GestureDetector(
                    onTap: () => widget.onTabSwitch(3), // Profile Tab
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.primaryButtonGradient,
                        boxShadow: AppShadows.glowPurple,
                      ),
                      child: Center(
                          child: Text(avatarChar,
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  fontSize: 14))),
                    ),
                  ),
                ]).animate().fadeIn(duration: 400.ms),
                const SizedBox(height: AppSpacing.lg),

                // Welcome
                Row(children: [
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                          text: TextSpan(
                        text: 'Welcome back, ',
                        style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary),
                        children: [
                          TextSpan(
                            text: '$displayFirstName! 👋',
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              foreground: Paint()
                                ..shader = AppColors.accentGradient
                                    .createShader(
                                        const Rect.fromLTWH(0, 0, 220, 30)),
                            ),
                          )
                        ],
                      )),
                      const SizedBox(height: 3),
                      Text('Manage exams and track performance',
                          style: GoogleFonts.poppins(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  )),
                  GlowButton(
                    label: 'New Exam',
                    icon: Icons.add,
                    width: 110,
                    height: 40,
                    fontSize: 12,
                    onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const CreateExamScreen()))
                        .then((_) => _load()),
                  ),
                ]).animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                const SizedBox(height: AppSpacing.lg),

                // Stats
                Row(children: [
                  Expanded(
                      child: StatCard(
                    value: '${_stats['active_exams'] ?? 0}',
                    label: 'Active Exams',
                    icon: Icons.assignment_outlined,
                    accentColor: AppColors.accentRoyal,
                    onTap: () {}, // Stays on home
                  )),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                      child: StatCard(
                    value: '${_stats['total_students'] ?? 0}',
                    label: 'Total Students',
                    icon: Icons.people_outline,
                    accentColor: AppColors.info,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const TeacherStudentListScreen())),
                  )),
                ]).animate(delay: 200.ms).fadeIn(),
                const SizedBox(height: AppSpacing.sm),
                Row(children: [
                  Expanded(
                      child: StatCard(
                    value: '${_stats['pass_rate'] ?? 0}%',
                    label: 'Pass Rate (all exams)',
                    icon: Icons.check_circle_outline,
                    accentColor: AppColors.success,
                    onTap: () => widget.onTabSwitch(2), // Results Tab
                  )),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                      child: StatCard(
                    value: '${_stats['avg_score'] ?? 0}%',
                    label: 'Avg Score',
                    icon: Icons.bar_chart,
                    accentColor: AppColors.warning,
                    onTap: () => widget.onTabSwitch(2), // Results Tab
                  )),
                ]).animate(delay: 250.ms).fadeIn(),
                const SizedBox(height: AppSpacing.lg),

                DashboardStatsChart(stats: _stats)
                    .animate(delay: 280.ms)
                    .fadeIn(),
                const SizedBox(height: AppSpacing.lg),

                SectionHeader(
                  title: 'Your Exams',
                  actionLabel: 'Refresh',
                  onAction: _load,
                ).animate(delay: 300.ms).fadeIn(),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
        ),

        if (_exams.isEmpty)
          SliverToBoxAdapter(
              child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Center(
                child: Column(children: [
              const Icon(Icons.add_circle_outline,
                  color: AppColors.textMuted, size: 52),
              const SizedBox(height: 14),
              Text('No exams yet. Create your first one!',
                  style: GoogleFonts.poppins(
                      fontSize: 13, color: AppColors.textSecondary)),
            ])),
          ))
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) {
                  final exam = _exams[i];
                  final toggling = _togglingId == exam.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _ExamManageTile(
                      exam: exam,
                      toggling: toggling,
                      deleting: _deletingId == exam.id,
                      onToggle: () => _toggleExam(exam),
                      onDelete: () => _deleteExam(exam),
                      onAddQs: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      QuestionEditorScreen(exam: exam)))
                          .then((_) => _load()),
                    )
                        .animate(delay: Duration(milliseconds: 350 + i * 70))
                        .fadeIn()
                        .slideX(begin: 0.1, end: 0),
                  );
                },
                childCount: _exams.length,
              ),
            ),
          ),
      ]),
    );
  }
}

// ── Exam manage tile ───────────────────────────────────────────────────────────
class _ExamManageTile extends StatelessWidget {
  final Exam exam;
  final bool toggling;
  final bool deleting;
  final VoidCallback onToggle, onAddQs, onDelete;
  const _ExamManageTile({
    required this.exam,
    required this.toggling,
    required this.deleting,
    required this.onToggle,
    required this.onAddQs,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final active = exam.isActive;
    final sc = active ? AppColors.success : AppColors.textMuted;
    return GlowCard(
      borderColor: active
          ? AppColors.success.withValues(alpha: 0.3)
          : AppColors.borderGlow,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
              width: 6,
              height: 44,
              decoration: BoxDecoration(
                  color: sc,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  boxShadow: [
                    BoxShadow(color: sc.withValues(alpha: 0.5), blurRadius: 6)
                  ])),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(exam.title,
                  style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
              Text(
                  '${exam.examCode}  •  ${exam.totalQuestions} Q  •  '
                  '${exam.durationMinutes} min',
                  style: GoogleFonts.poppins(
                      fontSize: 11, color: AppColors.textSecondary)),
            ],
          )),
          // Active toggle
          Row(mainAxisSize: MainAxisSize.min, children: [
            GestureDetector(
              onTap: (toggling || deleting) ? null : onDelete,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
                child: deleting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            color: AppColors.error, strokeWidth: 2))
                    : const Icon(Icons.delete_outline,
                        color: AppColors.error, size: 18),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: (toggling || deleting) ? null : onToggle,
              child: toggling
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          color: AppColors.accentRoyal, strokeWidth: 2))
                  : AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 44,
                      height: 24,
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.success.withValues(alpha: 0.8)
                            : AppColors.bgCardLight,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(
                            color: active
                                ? AppColors.success
                                : AppColors.borderSubtle),
                      ),
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 200),
                        alignment: active
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active ? Colors.white : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
            ),
          ]),
        ]),
        const SizedBox(height: 10),
        // Action buttons row
        Row(children: [
          Expanded(
              child: _ActionBtn(
            icon: Icons.quiz_outlined,
            label: 'Add Questions',
            onTap: onAddQs,
          )),
          const SizedBox(width: 8),
          Expanded(
              child: _ActionBtn(
            icon: Icons.bar_chart_outlined,
            label: 'View Results',
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        TeacherResultsScreen(initialExamId: exam.id))),
          )),
        ]),
      ]),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionBtn(
      {required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.bgCardLight.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: AppColors.accentRoyal, size: 14),
            const SizedBox(width: 6),
            Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentRoyal)),
          ]),
        ),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
// PROFILE TAB
// ═════════════════════════════════════════════════════════════════════════════
class _TeacherProfile extends StatelessWidget {
  const _TeacherProfile();
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;
    return GlowScaffold(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(children: [
            Row(children: [
              const AppLogo(size: 28, showText: true),
              const Spacer(),
              Text('Profile',
                  style: GoogleFonts.poppins(
                      fontSize: 11, color: AppColors.textSecondary)),
            ]).animate().fadeIn(),
            const SizedBox(height: AppSpacing.xl),
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.primaryButtonGradient,
                boxShadow: AppShadows.glowPurple,
                border: Border.all(color: AppColors.accentRoyal, width: 2),
              ),
              child: Center(
                  child: Text(getInitial(user?.fullName),
                      style: GoogleFonts.poppins(
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          color: Colors.white))),
            ).animate(delay: 100.ms).scale(
                begin: const Offset(0.5, 0.5),
                end: const Offset(1, 1),
                duration: 500.ms,
                curve: Curves.elasticOut),
            const SizedBox(height: AppSpacing.md),
            Text(user?.fullName ?? '—',
                    style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary))
                .animate(delay: 200.ms)
                .fadeIn(),
            const SizedBox(height: 6),
            const GlowBadge(label: 'Teacher', color: AppColors.accentRoyal),
            const SizedBox(height: AppSpacing.xl),
            GlowCard(
              child: Column(children: [
                _InfoRow(Icons.email_outlined, 'Email', user?.email ?? '—'),
                const Divider(color: AppColors.borderSubtle, height: 20),
                _InfoRow(
                    Icons.school_outlined, 'Department', user?.course ?? '—'),
              ]),
            ).animate(delay: 300.ms).fadeIn().slideY(begin: 0.2, end: 0),
            const SizedBox(height: AppSpacing.xl),
            GlowButton(
              label: 'Sign Out',
              isOutlined: true,
              onTap: () async {
                await context.read<AppState>().signOut();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                      (_) => false);
                }
              },
            ).animate(delay: 400.ms).fadeIn(),
            const SizedBox(height: AppSpacing.xl),
          ]),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _InfoRow(this.icon, this.label, this.value);
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: AppColors.accentRoyal, size: 18),
        const SizedBox(width: 12),
        Text(label,
            style: GoogleFonts.poppins(
                fontSize: 12, color: AppColors.textSecondary)),
        const Spacer(),
        Flexible(
            child: Text(value,
                style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary),
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end)),
      ]);
}

// ── Bottom nav ─────────────────────────────────────────────────────────────────
class _TeacherNav extends StatelessWidget {
  final int currentIndex;
  final void Function(int) onTap;
  const _TeacherNav({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const items = [
      {'icon': Icons.dashboard_outlined, 'label': 'Dashboard'},
      {'icon': Icons.add_circle_outline, 'label': 'Create'},
      {'icon': Icons.bar_chart_outlined, 'label': 'Results'},
      {'icon': Icons.person_outline, 'label': 'Profile'},
    ];
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        border: const Border(top: BorderSide(color: AppColors.borderSubtle)),
        boxShadow: [
          BoxShadow(
              color: AppColors.accentBlue.withValues(alpha: 0.10),
              blurRadius: 20,
              offset: const Offset(0, -4))
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          height: 60,
          child: Row(
            children: items.asMap().entries.map((e) {
              final active = e.key == currentIndex;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(e.key),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.accentBlue.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Icon(e.value['icon'] as IconData,
                            color: active
                                ? AppColors.accentRoyal
                                : AppColors.textMuted,
                            size: 20),
                      ),
                      const SizedBox(height: 2),
                      Text(e.value['label'] as String,
                          style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: active
                                  ? AppColors.accentRoyal
                                  : AppColors.textMuted,
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w400),
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

// ─── Helper Dialog ─────────────────────────────────────────────────────────────
// Logic to skip prefixes (Prof, Dr, etc) for Avatars
String getInitial(String? name) {
  if (name == null || name.isEmpty) return 'T';
  final parts = name.trim().split(' ').where((s) => s.isNotEmpty).toList();
  final prefixes = [
    'prof',
    'professor',
    'dr',
    'mr',
    'ms',
    'mrs',
    'dean',
    'hod'
  ];
  if (parts.length > 1 &&
      prefixes.contains(parts[0].toLowerCase().replaceAll('.', ''))) {
    return parts[1][0].toUpperCase();
  }
  return parts[0][0].toUpperCase();
}

Future<bool?> showGlowConfirmLocal(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = 'Confirm',
  bool isDestructive = false,
}) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: const BorderSide(color: AppColors.borderSubtle)),
        title: Text(title,
            style: GoogleFonts.poppins(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 18)),
        content: Text(body,
            style: GoogleFonts.poppins(
                color: AppColors.textSecondary, fontSize: 13, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel',
                style: GoogleFonts.poppins(
                    color: AppColors.textMuted, fontWeight: FontWeight.w500)),
          ),
          GlowButton(
            width: 140,
            height: 40,
            fontSize: 12,
            label: confirmLabel,
            gradient: LinearGradient(colors: [
              isDestructive ? AppColors.error : AppColors.accentRoyal,
              (isDestructive ? AppColors.error : AppColors.accentRoyal)
                  .withValues(alpha: 0.8),
            ]),
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
