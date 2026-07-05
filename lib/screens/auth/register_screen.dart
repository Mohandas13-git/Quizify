// lib/screens/auth/register_screen.dart
//
// Role is detected automatically from the email format:
//   Student : name.branchYY@college.ac.in  (local part ends with 2 digits)
//   Teacher : name.branch@college.ac.in    (local part has NO trailing 2 digits)
//
// ANDROID PASSWORD FIX:
//   GlowInput already sets enableSuggestions:false + autocorrect:false for
//   obscure fields. Validator reads _passCtrl.text directly (not the `v` arg)
//   to avoid the Android IME obscured-field length mismatch bug.
//   Password is sent as-is to Supabase — NEVER trimmed.
//
// TEACHER vs STUDENT fields:
//   Student : USN (required), Department, Semester, Section, Contact Number
//   Teacher : Branch/Department, Degree (PhD/MD/M.Tech etc.), Contact Number
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/env.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../services/app_state.dart';
import '../../models/app_models.dart';
import 'otp_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey    = GlobalKey<FormState>();
  final _nameCtrl   = TextEditingController();
  final _emailCtrl  = TextEditingController();
  final _passCtrl   = TextEditingController();
  final _usnCtrl    = TextEditingController(); // students only
  final _courseCtrl = TextEditingController(); // department/branch — both
  final _semCtrl    = TextEditingController(); // semester (student) / degree (teacher)
  final _secCtrl    = TextEditingController(); // section — students only
  final _phoneCtrl  = TextEditingController(); // contact number — both

  // Role auto-detected live from email field
  UserRole? _detectedRole = UserRole.student;

  bool get _isStudent => _detectedRole == UserRole.student;
  bool get _isInvalid => _detectedRole == null;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _usnCtrl.dispose();
    _courseCtrl.dispose();
    _semCtrl.dispose();
    _secCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _onEmailChanged(String email) {
    final role = detectRoleFromEmail(email);
    if (role != _detectedRole) {
      setState(() => _detectedRole = role);
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();

    // Password is sent as-is — spaces are valid password characters, never trim
    final ok = await state.signUp(
      email:    _emailCtrl.text.trim(),
      password: _passCtrl.text,
      fullName: _nameCtrl.text.trim(),
      role:     _detectedRole ?? UserRole.student,
      usn:      _isStudent && _usnCtrl.text.trim().isNotEmpty
                    ? _usnCtrl.text.trim()
                    : null,
      course:   _courseCtrl.text.trim().isNotEmpty
                    ? _courseCtrl.text.trim()
                    : null,
      semester: _semCtrl.text.trim().isNotEmpty
                    ? _semCtrl.text.trim()
                    : null,
      section:  _isStudent && _secCtrl.text.trim().isNotEmpty
                    ? _secCtrl.text.trim()
                    : null,
      phone:    _phoneCtrl.text.trim().isNotEmpty
                    ? _phoneCtrl.text.trim()
                    : null,
    );

    if (!mounted) return;

    if (ok) {
      Navigator.push(context, MaterialPageRoute(
          builder: (_) => OtpScreen(
            email: _emailCtrl.text.trim(),
            fullName: _nameCtrl.text.trim(),
            role: _detectedRole,
            usn: _isStudent && _usnCtrl.text.trim().isNotEmpty ? _usnCtrl.text.trim() : null,
            course: _courseCtrl.text.trim().isNotEmpty ? _courseCtrl.text.trim() : null,
            semester: _semCtrl.text.trim().isNotEmpty ? _semCtrl.text.trim() : null,
            section: _isStudent && _secCtrl.text.trim().isNotEmpty ? _secCtrl.text.trim() : null,
            phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
          )));
    } else {
      // Handle the "User already registered" case specifically
      if (state.errorMessage?.contains('already registered') == true || 
          state.errorMessage?.contains('already exists') == true) {
        
        // Let's try to see if we can jump to OTP
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Account exists. Redirecting to verification...', style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.info, behavior: SnackBarBehavior.floating,
        ));
        
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => OtpScreen(
            email: _emailCtrl.text.trim(),
            fullName: _nameCtrl.text.trim(),
            role: _detectedRole,
            // Pass other fields as well to ensure they are available for createProfile
            usn: _isStudent && _usnCtrl.text.trim().isNotEmpty ? _usnCtrl.text.trim() : null,
            course: _courseCtrl.text.trim().isNotEmpty ? _courseCtrl.text.trim() : null,
            semester: _semCtrl.text.trim().isNotEmpty ? _semCtrl.text.trim() : null,
            section: _isStudent && _secCtrl.text.trim().isNotEmpty ? _secCtrl.text.trim() : null,
            phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
          )));
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            state.errorMessage ?? 'Registration failed. Please try again.',
            style: GoogleFonts.poppins(color: Colors.white)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md)),
      ));
    }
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

                    // ── Header ────────────────────────────────────────────────
                    Row(children: [
                      GestureDetector(
                        onTap: () => Navigator.maybePop(context),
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
                      const SizedBox(width: 14),
                      const AppLogo(size: 30, showText: true),
                    ]).animate().fadeIn(duration: 400.ms),
                    const SizedBox(height: AppSpacing.xl),

                    Text('Join Quizify', style: GoogleFonts.poppins(
                        fontSize: 28, fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary))
                        .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                    const SizedBox(height: 6),
                    Text('Create your account to get started',
                        style: GoogleFonts.poppins(
                            fontSize: 13, color: AppColors.textSecondary))
                        .animate(delay: 150.ms).fadeIn(),
                    const SizedBox(height: AppSpacing.xl),

                    GlowCard(
                      child: Column(children: [

                        // ── Full Name ─────────────────────────────────────────
                        GlowInput(
                          label: 'Full Name',
                          hint: 'Enter your full name',
                          prefixIcon: Icons.person_outline,
                          controller: _nameCtrl,
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Full name is required' : null,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // ── College Email (role auto-detected from this) ───────
                        GlowInput(
                          label: 'College Email',
                          hint: _isStudent
                              ? 'e.g. name.cs21@college.ac.in'
                              : 'e.g. name.cs@college.ac.in',
                          prefixIcon: Icons.email_outlined,
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          onChanged: _onEmailChanged,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Email is required';
                            }
                            final email = v.trim().toLowerCase();
                            if (!email.contains('@')) {
                              return 'Enter a valid email address';
                            }
                            // ── Domain restriction ────────────────────────────
                            if (!email.endsWith('@${Env.allowedEmailDomain}')) {
                              return 'Only @${Env.allowedEmailDomain} emails are allowed';
                            }
                            
                            // ── Role format validation ────────────────────────
                            final role = detectRoleFromEmail(email);
                            if (role == null) {
                              final local = email.split('@').first;
                              final digitMatch = RegExp(r'\d+$').firstMatch(local);
                              if (digitMatch != null) {
                                return 'Invalid format: Student emails must end with exactly 2 digits (e.g. cs21).';
                              }
                              return 'Invalid email format';
                            }
                            return null;
                          },
                        ),

                        // ── Role badge ────────────────────────────────────────
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Container(
                              key: ValueKey(_detectedRole),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: (_isInvalid
                                        ? AppColors.error
                                        : _isStudent
                                            ? AppColors.info
                                            : AppColors.accentBlue)
                                    .withValues(alpha: 0.15),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.full),
                                border: Border.all(
                                  color: (_isInvalid
                                          ? AppColors.error
                                          : _isStudent
                                              ? AppColors.info
                                              : AppColors.accentBlue)
                                      .withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(
                                  _isInvalid
                                      ? Icons.error_outline
                                      : _isStudent
                                          ? Icons.school_outlined
                                          : Icons.person_outline,
                                  size: 13,
                                  color: _isInvalid
                                      ? AppColors.error
                                      : _isStudent
                                          ? AppColors.info
                                          : AppColors.accentRoyal,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _isInvalid
                                      ? 'Invalid Format: 1 or 3+ digits'
                                      : _isStudent
                                          ? 'Detected: Student account'
                                          : 'Detected: Teacher account',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _isInvalid
                                        ? AppColors.error
                                        : _isStudent
                                            ? AppColors.info
                                            : AppColors.accentRoyal,
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // ── Password ─────────────────────────────────────────
                        // IMPORTANT: validator reads from controller directly
                        // (not the `v` arg) to prevent Android IME bug where
                        // the obscured field value gets corrupted/truncated.
                        GlowInput(
                          controller: _passCtrl,
                          label: 'Password',
                          hint: 'Create a password (min 6 characters)',
                          obscure: true,
                          prefixIcon: Icons.lock_outline,
                          validator: (_) {
                            if (_passCtrl.text.isEmpty) {
                              return 'Password is required';
                            }
                            if (_passCtrl.text.length < 6) {
                              return 'Min 6 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // ── USN (students only, required) ─────────────────────
                        if (_isStudent) ...[
                          GlowInput(
                            label: 'USN',
                            hint: 'e.g. 1BM21CS001',
                            prefixIcon: Icons.badge_outlined,
                            controller: _usnCtrl,
                            validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'USN is required for students'
                                    : null,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // ── Branch / Department (both roles) ──────────────────
                        GlowInput(
                          label: _isStudent
                              ? 'Department / Branch (optional)'
                              : 'Branch / Department',
                          hint: 'e.g. Computer Science Engineering',
                          prefixIcon: Icons.school_outlined,
                          controller: _courseCtrl,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // ── Semester + Section (students only) ────────────────
                        if (_isStudent) ...[
                          Row(children: [
                            Expanded(child: GlowInput(
                              label: 'Semester (optional)',
                              hint: 'e.g. 5',
                              prefixIcon: Icons.calendar_today_outlined,
                              controller: _semCtrl,
                            )),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: GlowInput(
                              label: 'Section (optional)',
                              hint: 'e.g. A',
                              prefixIcon: Icons.group_outlined,
                              controller: _secCtrl,
                            )),
                          ]),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // ── Degree (teachers only: PhD, M.Tech, MD etc.) ──────
                        if (!_isStudent) ...[
                          GlowInput(
                            label: 'Degree (optional)',
                            hint: 'e.g. PhD, M.Tech, MD, M.Sc',
                            prefixIcon: Icons.workspace_premium_outlined,
                            // Reusing _semCtrl for teacher's degree as it's the same DB column 'semester'
                            controller: _semCtrl,
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // ── Contact Number (both roles) ───────────────────────
                        GlowInput(
                          label: 'Contact Number (optional)',
                          hint: '+91 XXXXX XXXXX',
                          prefixIcon: Icons.phone_outlined,
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // ── Submit ────────────────────────────────────────────
                        GlowButton(
                          label: 'Create Account',
                          onTap: _register,
                          isLoading: loading,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        Center(
                          child: GestureDetector(
                            onTap: () => Navigator.maybePop(context),
                            child: RichText(
                              text: TextSpan(
                                text: 'Already have an account? ',
                                style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: AppColors.textSecondary),
                                children: [
                                  TextSpan(
                                    text: 'Login here',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppColors.accentRoyal,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ).animate(delay: 250.ms).fadeIn(duration: 500.ms)
                        .slideY(begin: 0.15, end: 0),

                    const SizedBox(height: AppSpacing.xl),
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
}
