import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/env.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../services/app_state.dart';
import '../../models/app_models.dart';
import '../teacher/teacher_dashboard.dart';
import 'teacher_register_screen.dart';
import 'otp_screen.dart';
import '../../services/pending_registration_store.dart';
import 'widgets/auth_shared_widgets.dart';

class TeacherLoginScreen extends StatefulWidget {
  const TeacherLoginScreen({super.key});
  @override
  State<TeacherLoginScreen> createState() => _TeacherLoginScreenState();
}

class _TeacherLoginScreenState extends State<TeacherLoginScreen> {
  final _formKey   = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    HapticFeedback.lightImpact();
    if (!_formKey.currentState!.validate()) return;

    final email = _emailCtrl.text.trim().toLowerCase();

    // Enforce teacher email format BEFORE hitting the network
    if (email.contains('@')) {
      final role = detectRoleFromEmail(email);
      if (role != UserRole.teacher) {
        String msg = 'Invalid faculty email format.';
        if (role == UserRole.student) {
          msg = 'This looks like a student email.\nTeacher emails do not end in 2 digits.';
        }
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg, style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md)),
        ));
        return;
      }
    }

    final state = context.read<AppState>();
    // NOTE: password sent as-is — no .trim() — spaces are valid
    final ok = await state.signIn(emailOrUsn: email, password: _passCtrl.text);
    if (!mounted) return;
    if (!ok) {
      final err = state.errorMessage ?? '';
      // If user registered but never verified OTP, guide them to OTP screen
      if (err.toLowerCase().contains('verify') || err.toLowerCase().contains('confirm')) {
        final pending = await PendingRegistrationStore.load();
        if (!mounted) return;
        
        if (pending != null && pending['email'] == email) {
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => OtpScreen(
              email:    email,
              fullName: pending['fullName'],
              role:     pending['role'] == 'teacher' ? UserRole.teacher : UserRole.student,
              usn:      pending['usn'],
              course:   pending['course'],
              semester: pending['semester'],
              section:  pending['section'],
              phone:    pending['phone'],
            ),
          ));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Account not verified. Please check your email or register again.',
                style: GoogleFonts.poppins(color: Colors.white)),
            backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating,
          ));
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(err.isEmpty ? 'Login failed.' : err,
              style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
      return;
    }

    // Route based on ACTUAL role — block a student who somehow passes
    final user = state.currentUser;
    if (user == null) {
      await state.signOut();
      return;
    }
    if (user.role != UserRole.teacher) {
      await state.signOut();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            'Access denied. This is the Teacher portal.\n'
            'Please use the Student login.',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md)),
        ));
      }
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const TeacherDashboard()),
        (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AppState>().isLoading;
    return GlowScaffold(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpacing.sm),
                    Row(children: [
                      authBackBtn(context),
                      const SizedBox(width: 14),
                      const AppLogo(size: 30, showText: true),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.accentBlue.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(
                              color: AppColors.accentBlue.withValues(alpha: 0.4)),
                        ),
                        child: Text('Teacher', style: GoogleFonts.poppins(
                            fontSize: 11, color: AppColors.accentRoyal,
                            fontWeight: FontWeight.w600)),
                      ),
                    ]).animate().fadeIn(duration: 400.ms),
                    const SizedBox(height: AppSpacing.xl),

                    Text('Teacher Login', style: GoogleFonts.poppins(
                        fontSize: 28, fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary))
                        .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                    const SizedBox(height: 6),
                    Text('Use your faculty email to access the portal',
                        style: GoogleFonts.poppins(
                            fontSize: 13, color: AppColors.textSecondary))
                        .animate(delay: 150.ms).fadeIn(),
                    const SizedBox(height: AppSpacing.xl),

                    GlowCard(
                      child: Column(children: [
                        GlowInput(
                          label: 'Faculty Email',
                          hint: 'name.dept@college.ac.in',
                          prefixIcon: Icons.email_outlined,
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Enter your faculty email';
                            }
                            final email = v.trim().toLowerCase();
                            if (!email.contains('@')) return 'Enter a valid email';
                            if (!email.endsWith('@${Env.allowedEmailDomain}')) {
                              return 'Only @${Env.allowedEmailDomain} emails are supported';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        GlowInput(
                          controller: _passCtrl,
                          label: 'Password',
                          hint: 'Enter your password',
                          obscure: true,
                          prefixIcon: Icons.lock_outline,
                          // Read directly from controller to avoid Android IME bug
                          validator: (_) {
                            if (_passCtrl.text.isEmpty) return 'Enter your password';
                            if (_passCtrl.text.length < 6) {
                              return 'Password must be at least 6 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: GestureDetector(
                            onTap: _showForgotPassword,
                            child: Text('Forgot password?', style: GoogleFonts.poppins(
                                fontSize: 12, color: AppColors.accentRoyal,
                                fontWeight: FontWeight.w500)),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        GlowButton(label: 'Login', onTap: _login, isLoading: loading),
                        const SizedBox(height: AppSpacing.md),
                      ]),
                    ).animate(delay: 200.ms).fadeIn().slideY(begin: 0.2, end: 0),
                    const SizedBox(height: AppSpacing.lg),

                    Center(child: GestureDetector(
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const TeacherRegisterScreen())),
                      child: RichText(text: TextSpan(
                        text: "Don't have an account? ",
                        style: GoogleFonts.poppins(
                            fontSize: 13, color: AppColors.textSecondary),
                        children: [TextSpan(text: 'Register here',
                            style: GoogleFonts.poppins(fontSize: 13,
                                color: AppColors.accentRoyal,
                                fontWeight: FontWeight.w600))],
                      )),
                    )).animate(delay: 400.ms).fadeIn(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

  // ── Forgot Password Step 1: Enter Email ──────────────────────────────────────
  void _showForgotPassword() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (ctx) => ForgotPasswordSheet(
        onOtpSent: (email) {
          Navigator.pop(ctx);
          _showOtpEntry(email);
        },
      ),
    );
  }

  // ── Forgot Password Step 2: Verify OTP ──────────────────────────────────────
  void _showOtpEntry(String email) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (ctx) => OtpEntrySheet(email: email, onVerified: _showNewPassword),
    );
  }

  // ── Forgot Password Step 3: Set New Password ─────────────────────────────────
  void _showNewPassword() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (ctx) => const NewPasswordSheet(),
    );
  }
}
