// lib/screens/auth/student_login_screen.dart
//
// ROLE ENFORCEMENT:
//   StudentLoginScreen  → only accepts student emails (local ends in 2 digits)
//   TeacherLoginScreen  → only accepts teacher emails (local has no trailing digits)
//   After login, always routes based on the ACTUAL role stored in the DB/JWT,
//   never based on which screen they typed into.
//
// ANDROID PASSWORD FIX:
//   GlowInput sets enableSuggestions:false + autocorrect:false for obscure fields.
//   Validators read directly from the controller (.text) — NOT the `v` arg —
//   to avoid the Android IME obscured-field length mismatch bug.
//   Passwords are NEVER .trim()'d — spaces are valid password characters.
//   Only the login submit sends password as-is (no trim).
// ─────────────────────────────────────────────────────────────────────────────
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
import '../student/student_dashboard.dart';
import '../teacher/teacher_dashboard.dart';
import 'register_screen.dart';

import 'otp_screen.dart';
import '../../services/pending_registration_store.dart';

import 'widgets/auth_shared_widgets.dart';

// ─── Shared back button ────────────────────────────────────────────────────────


// =============================================================================
// STUDENT LOGIN
// =============================================================================
class StudentLoginScreen extends StatefulWidget {
  const StudentLoginScreen({super.key});
  @override
  State<StudentLoginScreen> createState() => _StudentLoginScreenState();
}

class _StudentLoginScreenState extends State<StudentLoginScreen> {
  final _formKey  = GlobalKey<FormState>();
  final _idCtrl   = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _idCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    HapticFeedback.lightImpact();
    if (!_formKey.currentState!.validate()) return;

    final emailOrUsn = _idCtrl.text.trim();

    // Enforce student email format BEFORE hitting the network
    // (skip check for USN — USN doesn't contain @)
    if (emailOrUsn.contains('@')) {
      final role = detectRoleFromEmail(emailOrUsn);
      if (role != UserRole.student) {
        if (role == null) {
          _showError('Invalid student email format. Must end with 2 digits.');
        } else {
          _showError(
            'This looks like a teacher email.\n'
            'Please use the Teacher Login instead.',
          );
        }
        return;
      }
    }

    final state = context.read<AppState>();
    // NOTE: password is sent as-is, no .trim() — spaces are valid
    final ok = await state.signIn(
      emailOrUsn: emailOrUsn,
      password: _passCtrl.text,
    );
    if (!mounted) return;
    if (!ok) {
      final err = state.errorMessage ?? '';
      // If user registered but never verified OTP, guide them to OTP screen
      if (err.toLowerCase().contains('verify') || err.toLowerCase().contains('confirm')) {
        _redirectToOtpIfPending(emailOrUsn);
      } else {
        _showError(err.isEmpty ? 'Login failed.' : err);
      }
      return;
    }

    // Route based on ACTUAL role from DB/JWT
    final user = state.currentUser;
    if (user == null) {
      _showError('Login succeeded but profile not found. Try again.');
      return;
    }

    if (user.role == UserRole.teacher) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const TeacherDashboard()),
        (_) => false,
      );
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const StudentDashboard()),
        (_) => false,
      );
    }
  }

  /// Called when user gets a "verify your email" error on login.
  /// Loads saved registration data and navigates to OTP screen so they
  /// can complete their email verification without re-registering.
  Future<void> _redirectToOtpIfPending(String emailOrUsn) async {
    final pending = await PendingRegistrationStore.load();
    if (!mounted) return;
    
    final pEmail = pending?['email'];
    final pUsn = pending?['usn'];
    // emailOrUsn might be a USN, so we check if the pending registration email or usn matches
    if (pending != null && (pEmail == emailOrUsn || pUsn == emailOrUsn || (emailOrUsn.contains('@') && pEmail == emailOrUsn.toLowerCase()))) {
      Navigator.push(context, MaterialPageRoute(
        builder: (_) => OtpScreen(
          email:    pEmail!,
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
      _showError('Account not verified. Please check your email or register again.');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins(color: Colors.white)),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AppState>().isLoading;
    return GlowScaffold(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: AppSpacing.lg, top: AppSpacing.lg, right: AppSpacing.lg,
              bottom: AppSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
            ),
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
                          color: AppColors.info.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(color: AppColors.info.withValues(alpha: 0.4)),
                        ),
                        child: Text('Student', style: GoogleFonts.poppins(
                            fontSize: 11, color: AppColors.info,
                            fontWeight: FontWeight.w600)),
                      ),
                    ]).animate().fadeIn(duration: 400.ms),
                    const SizedBox(height: AppSpacing.xl),

                    Text('Student Login', style: GoogleFonts.poppins(
                        fontSize: 28, fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary))
                        .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                    const SizedBox(height: 6),
                    Text('Use your college student email or USN',
                        style: GoogleFonts.poppins(
                            fontSize: 13, color: AppColors.textSecondary))
                        .animate(delay: 150.ms).fadeIn(),
                    const SizedBox(height: AppSpacing.xl),

                    GlowCard(
                      child: Column(children: [
                        GlowInput(
                          label: 'USN / Email',
                          hint: '1BM21CS001  or  name.cs21@college.ac.in',
                          prefixIcon: Icons.person_outline,
                          controller: _idCtrl,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Enter your USN or email';
                            }
                            final val = v.trim().toLowerCase();
                            if (val.contains('@') && !val.endsWith('@${Env.allowedEmailDomain}')) {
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
                          MaterialPageRoute(builder: (_) => const RegisterScreen())),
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



