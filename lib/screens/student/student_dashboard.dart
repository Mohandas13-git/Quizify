// lib/screens/student/student_dashboard.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';
import '../exam/exam_screen.dart';
import '../student/leaderboard_screen.dart';
import '../student/results_screen.dart';
import '../student/student_profile_screen.dart';
import '../student/notifications_screen.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});
  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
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
      bottomNavigationBar: _BottomNav(
        currentIndex: _navIndex,
        onTap: _onTabSwitch,
        items: const [
          {'icon': Icons.dashboard_outlined,    'label': 'Dashboard'},
          {'icon': Icons.bar_chart_outlined,    'label': 'Results'},
          {'icon': Icons.emoji_events_outlined, 'label': 'Leaderboard'},
          {'icon': Icons.person_outline,        'label': 'Profile'},
        ],
      ),
      child: PageView(
        controller: _pageController,
        onPageChanged: (index) => setState(() => _navIndex = index),
        children: [
          _DashboardHome(onStartExam: _startExam, onTabSwitch: _onTabSwitch),
          const ResultsScreen(),
          const LeaderboardScreen(),
          const StudentProfileScreen(),
        ],
      ),
    );
  }

  void _startExam(Exam exam, String joinToken) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => ExamScreen(exam: exam, joinToken: joinToken)));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
class _DashboardHome extends StatefulWidget {
  final void Function(Exam, String) onStartExam;
  final void Function(int) onTabSwitch;
  const _DashboardHome({required this.onStartExam, required this.onTabSwitch});
  @override
  State<_DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<_DashboardHome> {
  final _joinCtrl = TextEditingController(); // code OR password
  List<ExamResult> _results        = [];
  List<Exam>       _availableExams = [];
  bool             _loading        = true;
  bool             _joiningExam    = false;
  String?          _loadError;
  int              _unreadNotifs   = 0;

  @override
  void initState() { super.initState(); _loadData(); }
  @override
  void dispose() { _joinCtrl.dispose(); super.dispose(); }

  Future<void> _loadData() async {
    final state = context.read<AppState>();
    setState(() { _loading = true; _loadError = null; });
    try {
      final results = await state.resultService
          .getStudentResults(state.currentUser?.id ?? '');

      final exams = await state.examService.getActiveExams(
        studentCourse: state.currentUser?.course,
      );

      int unread = 0;
      try {
        unread = await state.notificationService
            .getUnreadCount(state.currentUser?.id ?? '');
      } catch (_) {
        // gracefully degrade if notifications fail
      }

      if (mounted) {
        setState(() {
          _results        = results;
          _availableExams = exams;
          _unreadNotifs   = unread;
          _loading       = false;
        });
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() { _loadError = e.message; _loading = false; });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError = 'Could not load dashboard. Check your connection and pull to refresh.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _joinExam() async {
    final input = _joinCtrl.text.trim();
    if (input.isEmpty || _joiningExam) return;
    setState(() => _joiningExam = true);
    try {
      final state = context.read<AppState>();
      final exam  = await state.examService.getExamByCodeOrPassword(input);

      // Check if already attempted BEFORE entering exam
      final uid = state.currentUser?.id;
      if (uid == null) { setState(() => _joiningExam = false); return; }
      final already = await state.examService
          .hasAttempted(exam.id, uid);
      if (already && mounted) {
        setState(() => _joiningExam = false);
        _showAlreadyAttempted(exam.title);
        return;
      }

      if (mounted) {
        setState(() => _joiningExam = false);
        // Check time window before allowing start
        DateTime now;
        try {
          final res = await Supabase.instance.client.rpc('get_server_time');
          now = DateTime.parse(res as String);
        } catch (_) {
          now = DateTime.now(); // Fallback if RPC fails
        }
        
        if (exam.startAt != null && now.isBefore(exam.startAt!)) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('This exam has not started yet. Please wait.',
                style: GoogleFonts.poppins(color: Colors.white)),
            backgroundColor: AppColors.warning,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          ));
          return;
        }
        if (exam.endAt != null && now.isAfter(exam.endAt!)) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('This exam window has expired.',
                style: GoogleFonts.poppins(color: Colors.white)),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          ));
          return;
        }
        widget.onStartExam(exam, input);
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() => _joiningExam = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.message,
              style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md)),
        ));
      }
    }
  }

  void _showAlreadyAttempted(String examTitle) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
        ),
        title: Row(children: [
          const Icon(Icons.block_outlined, color: AppColors.error, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text('Already Attempted', style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700, color: AppColors.error))),
        ]),
        content: Text(
          'You have already submitted "$examTitle".\n\n'
          'Each exam can only be attempted once. '
          'Contact your teacher if you believe this is an error.',
          style: GoogleFonts.poppins(
              fontSize: 13, color: AppColors.textSecondary, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK', style: GoogleFonts.poppins(
                color: AppColors.accentRoyal, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _showPasswordPrompt(Exam exam) {
    final pwdCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.borderGlow),
        ),
        title: Text('Enter Password', style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('"${exam.title}" is password-protected.',
                style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpacing.md),
            GlowInput(
              hint: 'Exam password',
              prefixIcon: Icons.lock_outline,
              controller: pwdCtrl,
              obscure: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: GoogleFonts.poppins(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _joinCtrl.text = pwdCtrl.text;
              _joinExam();
            },
            child: Text('Join', style: GoogleFonts.poppins(
                color: AppColors.accentRoyal, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  String get _avgScore {
    if (_results.isEmpty) return '—';
    final avg = _results.map((r) => r.score).reduce((a, b) => a + b) / _results.length;
    return '${avg.round()}%';
  }

  @override
  Widget build(BuildContext context) {
    final user      = context.watch<AppState>().currentUser;
    final fullName  = user?.fullName ?? 'Student';
    final firstName = fullName.split(' ').first; 

    if (_loading) {
      return const SafeArea(
        child: Center(
          child: CircularProgressIndicator(color: AppColors.accentRoyal),
        ),
      );
    }

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.accentRoyal, backgroundColor: AppColors.bgCard,
        onRefresh: _loadData,
        child: CustomScrollView(
          slivers: [
          // ── Top bar ──────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
              child: Row(children: [
                const AppLogo(size: 28, showText: true),
                const Spacer(),
                Text('Student', style: GoogleFonts.poppins(
                    fontSize: 11, color: AppColors.textSecondary)),
                const SizedBox(width: 8),
                // Notification bell
                GestureDetector(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(
                          builder: (_) => const NotificationsScreen()))
                      .then((_) => _loadData()),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      width: 36, height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.bgCardLight.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Icon(Icons.notifications_outlined,
                          color: AppColors.textSecondary, size: 18),
                    ),
                    if (_unreadNotifs > 0)
                      Positioned(top: -4, right: -4,
                        child: Container(
                          width: 18, height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle, color: AppColors.error,
                            boxShadow: [BoxShadow(
                                color: AppColors.error.withValues(alpha: 0.5), blurRadius: 6)],
                          ),
                          child: Center(child: Text(
                            _unreadNotifs > 9 ? '9+' : '$_unreadNotifs',
                            style: GoogleFonts.poppins(fontSize: 9,
                                fontWeight: FontWeight.w800, color: Colors.white))),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => widget.onTabSwitch(3), // Profile Tab
                  child: _UserAvatar(name: user?.fullName ?? 'S'),
                ),
              ]).animate().fadeIn(duration: 400.ms),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Welcome
                  RichText(
                    text: TextSpan(
                      text: 'Welcome back, ',
                      style: GoogleFonts.poppins(fontSize: 22,
                          fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      children: [TextSpan(
                        text: '$firstName! 👋',
                        style: GoogleFonts.poppins(
                          fontSize: 22, fontWeight: FontWeight.w700,
                          foreground: Paint()..shader = AppColors.accentGradient
                              .createShader(const Rect.fromLTWH(0, 0, 220, 30)),
                        ),
                      )],
                    ),
                  ).animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                  const SizedBox(height: 4),
                  Text('Ready to ace your exams today?',
                      style: GoogleFonts.poppins(
                          fontSize: 13, color: AppColors.textSecondary))
                      .animate(delay: 150.ms).fadeIn(),
                  const SizedBox(height: AppSpacing.lg),

                  // Stats
                  Row(children: [
                    Expanded(child: StatCard(
                        value: '${_results.length}', label: 'Exams Completed',
                        icon: Icons.check_circle_outline, accentColor: AppColors.success,
                        onTap: () => widget.onTabSwitch(1), // Results Tab
                    )),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: StatCard(
                        value: '$_unreadNotifs', label: 'Notifications',
                        icon: Icons.notifications_outlined,
                        accentColor: AppColors.warning,
                        onTap: () => Navigator.push(context,
                            MaterialPageRoute(
                                builder: (_) => const NotificationsScreen()))
                            .then((_) => _loadData()),
                    )),
                  ]).animate(delay: 200.ms).fadeIn(),
                  const SizedBox(height: AppSpacing.sm),
                  Row(children: [
                    Expanded(child: StatCard(
                        value: _avgScore, label: 'Average Score',
                        icon: Icons.trending_up, accentColor: AppColors.accentRoyal,
                        onTap: () => widget.onTabSwitch(1), // Results Tab
                    )),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: StatCard(
                        value: user?.usn ?? '—', label: 'Your USN',
                        icon: Icons.badge_outlined, accentColor: AppColors.info)),
                  ]).animate(delay: 250.ms).fadeIn(),
                  const SizedBox(height: AppSpacing.lg),

                  // ── Join exam card ──────────────────────────────────
                  GlowCard(
                    borderColor: AppColors.accentBlue.withValues(alpha: 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Join an Exam',
                            style: GoogleFonts.poppins(
                                fontSize: 13, fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary)),
                        const SizedBox(height: 4),
                        Text('Enter the exam code OR password given by your teacher.',
                            style: GoogleFonts.poppins(
                                fontSize: 11, color: AppColors.textSecondary)),
                        const SizedBox(height: AppSpacing.md),
                        Row(children: [
                          Expanded(
                            child: GlowInput(
                              hint: 'Exam code or password',
                              prefixIcon: Icons.key_outlined,
                              controller: _joinCtrl,
                            ),
                          ),
                          const SizedBox(width: 10),
                          GlowButton(
                            label: 'Join',
                            width: 78,
                            height: 48,
                            isLoading: _joiningExam,
                            onTap: _joinExam,
                          ),
                        ]),
                      ],
                    ),
                  ).animate(delay: 300.ms).fadeIn(),
                  if (_loadError != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    GlowCard(
                      borderColor: AppColors.error.withValues(alpha: 0.3),
                      child: Row(children: [
                        const Icon(Icons.error_outline,
                            color: AppColors.error, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(_loadError!,
                              style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                        ),
                        GestureDetector(
                          onTap: _loadData,
                          child: Text('Retry',
                              style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppColors.accentRoyal,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),

                  // ── Available Exams ──────────────────────────────────
                  if (_availableExams.isNotEmpty) ...[
                    Text('Available Exams',
                        style: GoogleFonts.poppins(
                            fontSize: 13, fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: AppSpacing.sm),
                    ..._availableExams.map((exam) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: GlowCard(
                        borderColor: AppColors.accentBlue.withValues(alpha: 0.3),
                        child: Row(children: [
                          Container(
                            width: 4, height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.accentRoyal,
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(exam.title,
                                  style: GoogleFonts.poppins(
                                      fontSize: 13, fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary)),
                              Text('${exam.course}  •  ${exam.totalQuestions} Q  •  ${exam.durationMinutes} min',
                                  style: GoogleFonts.poppins(
                                      fontSize: 11, color: AppColors.textSecondary)),
                            ],
                          )),
                          const SizedBox(width: 8),
                          GlowButton(
                            label: 'Join',
                            width: 70,
                            height: 36,
                            fontSize: 12,
                            onTap: () {
                              if (exam.hasPassword == true) {
                                _showPasswordPrompt(exam);
                              } else {
                                _joinCtrl.text = exam.examCode;
                                _joinExam();
                              }
                            },
                          ),
                        ]),
                      ),
                    )),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  const SizedBox(height: AppSpacing.md),
                  GlowCard(
                    borderColor: AppColors.borderSubtle,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline,
                            color: AppColors.accentRoyal, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Exams are private. Your teacher will share an exam code '
                            'or password — enter it in Join an Exam above.',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ).animate(delay: 350.ms).fadeIn(),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
        ]),
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final String name;
  const _UserAvatar({required this.name});
  @override
  Widget build(BuildContext context) => Container(
    width: 36, height: 36,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: AppColors.primaryButtonGradient,
      boxShadow: AppShadows.glowPurple,
    ),
    child: Center(child: Text(
      name.isNotEmpty ? name[0].toUpperCase() : '?',
      style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700, color: Colors.white, fontSize: 14))),
  );
}

class _BottomNav extends StatelessWidget {
  final int currentIndex;
  final void Function(int) onTap;
  final List<Map<String, dynamic>> items;
  const _BottomNav({required this.currentIndex,
      required this.onTap, required this.items});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.bgCard,
      border: const Border(top: BorderSide(color: AppColors.borderSubtle)),
      boxShadow: [BoxShadow(color: AppColors.accentBlue.withValues(alpha: 0.10),
          blurRadius: 20, offset: const Offset(0, -4))],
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
                              ? AppColors.accentRoyal : AppColors.textMuted,
                          size: 20),
                    ),
                    const SizedBox(height: 2),
                    Text(e.value['label'] as String,
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: active
                              ? AppColors.accentRoyal : AppColors.textMuted,
                          fontWeight: active
                              ? FontWeight.w600 : FontWeight.w400,
                        ), overflow: TextOverflow.ellipsis),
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
