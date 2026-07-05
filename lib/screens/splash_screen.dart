// lib/screens/splash_screen.dart
//
// Shows animated splash for a minimum of 2.5 s, then routes:
//   - Already logged in (session restored)  → Dashboard (student or teacher)
//   - Not logged in                         → Welcome screen
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/glow_widgets.dart';
import '../services/app_state.dart';
import '../models/app_models.dart';
import 'welcome_screen.dart';
import 'student/student_dashboard.dart';
import 'teacher/teacher_dashboard.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressCtrl;
  bool _navigated = false;
  VoidCallback? _stateListener;

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..forward();

    // Listen for AppState to finish initializing, then navigate
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchState());
  }

  void _watchState() {
    final state = context.read<AppState>();
    // If already resolved, navigate immediately after min splash time
    if (state.status != AppStatus.initial && state.status != AppStatus.loading) {
      _scheduleNavigation(state);
      return;
    }
    // Otherwise listen for the change
    _stateListener = () {
      if (!mounted) return;
      if (state.status != AppStatus.initial &&
          state.status != AppStatus.loading &&
          !_navigated) {
        _scheduleNavigation(state);
      }
    };
    state.addListener(_stateListener!);
  }

  void _scheduleNavigation(AppState state) {
    // Ensure minimum 2.5 s splash display
    final elapsed = _progressCtrl.value * 2800;
    final remaining = (2500 - elapsed).clamp(0, 2500).toInt();

    Future.delayed(Duration(milliseconds: remaining), () {
      if (!mounted || _navigated) return;
      _navigated = true;
      _navigate(state);
    });
  }

  bool _isSecurityBlock(String? msg) {
    if (msg == null) return false;
    final m = msg.toLowerCase();
    return m.contains('integrity') ||
        m.contains('security warning') ||
        m.contains('proxy') ||
        m.contains('jailbroken') ||
        m.contains('rooted');
  }

  void _navigate(AppState state) {
    Widget destination;

    if (state.status == AppStatus.error && _isSecurityBlock(state.errorMessage)) {
      destination = _SecurityErrorView(message: state.errorMessage ?? 'Security check failed');
    } else if (state.isAuthenticated && state.currentUser != null) {
      destination = state.currentUser!.role == UserRole.teacher
          ? const TeacherDashboard()
          : const StudentDashboard();
    } else {
      destination = const WelcomeScreen();
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => destination,
        transitionDuration: const Duration(milliseconds: 700),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    if (_stateListener != null) {
      context.read<AppState>().removeListener(_stateListener!);
    }
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDeepBlack,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: Stack(
          children: [
            // Animated orbs
            Positioned(
              top: -120, right: -100,
              child: _PulsingOrb(
                  color: AppColors.accentBlue.withValues(alpha: 0.15), size: 350),
            ),
            Positioned(
              bottom: -80, left: -100,
              child: _PulsingOrb(
                  color: AppColors.neonBlue.withValues(alpha: 0.10), size: 300),
            ),
            Positioned(
              top: MediaQuery.of(context).size.height * 0.4, left: -60,
              child: _PulsingOrb(
                  color: AppColors.accentRoyal.withValues(alpha: 0.07), size: 180),
            ),
            // Grid
            CustomPaint(
                size: MediaQuery.of(context).size, painter: _GridPainter()),
            // Content
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo icon
                  Container(
                    width: 88, height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.primaryButtonGradient,
                      boxShadow: [
                        BoxShadow(color: AppColors.accentBlue.withValues(alpha: 0.55), blurRadius: 30, spreadRadius: 4),
                        BoxShadow(color: AppColors.neonBlue.withValues(alpha: 0.3), blurRadius: 60, spreadRadius: -10),
                      ],
                    ),
                    child: Center(
                      child: CustomPaint(
                        size: const Size(54, 54),
                        painter: LogoPainter(),
                      ),
                    ),
                  )
                      .animate()
                      .scale(begin: const Offset(0.2, 0.2), end: const Offset(1, 1),
                          duration: 900.ms, curve: Curves.elasticOut)
                      .fadeIn(duration: 500.ms),

                  const SizedBox(height: 28),

                  // App name
                  ShaderMask(
                    shaderCallback: (b) => AppColors.accentGradient.createShader(b),
                    child: Text('QUIZIFY',
                        style: GoogleFonts.poppins(
                          fontSize: 44, fontWeight: FontWeight.w800,
                          color: Colors.white, letterSpacing: 7,
                        )),
                  ).animate(delay: 400.ms).fadeIn(duration: 600.ms).slideY(begin: 0.3, end: 0),

                  const SizedBox(height: 8),
                  Text('Secure. Smart. Seamless Exams.',
                      style: GoogleFonts.poppins(
                        fontSize: 13, color: AppColors.textSecondary, letterSpacing: 1.5,
                      )).animate(delay: 650.ms).fadeIn(duration: 500.ms),

                  const SizedBox(height: 60),

                  // Progress bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 60),
                    child: Column(
                      children: [
                        Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: AppColors.bgCardLight,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: AnimatedBuilder(
                            animation: _progressCtrl,
                            builder: (_, __) => FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: _progressCtrl.value,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: AppColors.primaryButtonGradient,
                                  borderRadius: BorderRadius.circular(AppRadius.full),
                                  boxShadow: [
                                    BoxShadow(
                                        color: AppColors.accentBlue.withValues(alpha: 0.8),
                                        blurRadius: 8),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text('Initializing secure environment...',
                            style: GoogleFonts.poppins(
                                fontSize: 11, color: AppColors.textMuted, letterSpacing: 0.5)),
                      ],
                    ),
                  ).animate(delay: 900.ms).fadeIn(duration: 400.ms),
                ],
              ),
            ),
            // College name footer
            Positioned(
              bottom: 38, left: 0, right: 0,
              child: Text('BMS College of Engineering',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontSize: 11, color: AppColors.textMuted, letterSpacing: 1))
                  .animate(delay: 1100.ms).fadeIn(duration: 600.ms),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Pulsing orb ─────────────────────────────────────────────────────────────
class _PulsingOrb extends StatefulWidget {
  final Color color;
  final double size;
  const _PulsingOrb({required this.color, required this.size});
  @override
  State<_PulsingOrb> createState() => _PulsingOrbState();
}

class _PulsingOrbState extends State<_PulsingOrb>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))
      ..repeat(reverse: true);
  }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: Tween(begin: 0.88, end: 1.12)
            .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Container(
          width: widget.size, height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [widget.color, Colors.transparent]),
          ),
        ),
      );
}

// ─── Security Error View (Phase 3) ──────────────────────────────────────────
class _SecurityErrorView extends StatelessWidget {
  final String message;
  const _SecurityErrorView({required this.message});

  Future<void> _retry(BuildContext context) async {
    final state = context.read<AppState>();
    await state.initialize();
    if (!context.mounted) return;
    if (state.status == AppStatus.authenticated && state.currentUser != null) {
      final dest = state.currentUser!.role == UserRole.teacher
          ? const TeacherDashboard()
          : const StudentDashboard();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => dest),
      );
    } else if (!_isSecurityBlocked(state)) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      );
    }
  }

  static bool _isSecurityBlocked(AppState state) {
    if (state.status != AppStatus.error) return false;
    final m = (state.errorMessage ?? '').toLowerCase();
    return m.contains('integrity') ||
        m.contains('security warning') ||
        m.contains('proxy') ||
        m.contains('jailbroken');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bgDeepBlack,
    body: Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.error.withValues(alpha: 0.12),
            border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
          ),
          child: const Icon(Icons.security_update_warning_rounded,
              color: AppColors.error, size: 48),
        ),
        const SizedBox(height: 32),
        Text('Security Protocol Alert',
            style: GoogleFonts.poppins(
                fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
        const SizedBox(height: 12),
        Text(message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
                fontSize: 14, color: AppColors.textSecondary, height: 1.6)),
        const SizedBox(height: 48),
        GlowButton(
          label: 'Retry',
          onTap: () => _retry(context),
        ),
        const SizedBox(height: 12),
        GlowButton(
          label: 'Continue to Welcome',
          isOutlined: true,
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          ),
        ),
      ]),
    ),
  );
}

// ─── Subtle grid background ───────────────────────────────────────────────────
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = AppColors.accentBlue.withValues(alpha: 0.04)..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 42) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 42) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }
  @override
  bool shouldRepaint(_) => false;
}

