// lib/screens/auth/teacher_register_screen.dart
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

class TeacherRegisterScreen extends StatefulWidget {
  const TeacherRegisterScreen({super.key});
  @override
  State<TeacherRegisterScreen> createState() => _TeacherRegisterScreenState();
}

class _TeacherRegisterScreenState extends State<TeacherRegisterScreen> {
  final _formKey    = GlobalKey<FormState>();
  final _nameCtrl   = TextEditingController();
  final _emailCtrl  = TextEditingController();
  final _passCtrl   = TextEditingController();
  final _courseCtrl = TextEditingController(); // Branch/Department
  final _degreeCtrl = TextEditingController(); // Degree (PhD/M.Tech etc.)
  final _phoneCtrl  = TextEditingController(); // Contact number

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _courseCtrl.dispose();
    _degreeCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();

    final ok = await state.signUp(
      email:    _emailCtrl.text.trim(),
      password: _passCtrl.text,
      fullName: _nameCtrl.text.trim(),
      role:     UserRole.teacher,
      course:   _courseCtrl.text.trim().isNotEmpty ? _courseCtrl.text.trim() : null,
      semester: _degreeCtrl.text.trim().isNotEmpty ? _degreeCtrl.text.trim() : null, // Reusing semester field for Degree
      phone:    _phoneCtrl.text.trim().isNotEmpty  ? _phoneCtrl.text.trim()  : null,
    );

    if (!mounted) return;

    if (ok) {
      Navigator.push(context, MaterialPageRoute(
          builder: (_) => OtpScreen(
            email: _emailCtrl.text.trim(),
            fullName: _nameCtrl.text.trim(),
            role: UserRole.teacher,
            course: _courseCtrl.text.trim().isNotEmpty ? _courseCtrl.text.trim() : null,
            semester: _degreeCtrl.text.trim().isNotEmpty ? _degreeCtrl.text.trim() : null,
            phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
          )));
    } else {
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

                    // Header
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

                    Text('Faculty Registration', style: GoogleFonts.poppins(
                        fontSize: 28, fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary))
                        .animate(delay: 100.ms).fadeIn().slideY(begin: 0.2, end: 0),
                    const SizedBox(height: 6),
                    Text('Create your faculty account for Quizify',
                        style: GoogleFonts.poppins(
                            fontSize: 13, color: AppColors.textSecondary))
                        .animate(delay: 150.ms).fadeIn(),
                    const SizedBox(height: AppSpacing.xl),

                    GlowCard(
                      child: Column(children: [

                        // Full Name
                        GlowInput(
                          label: 'Full Name',
                          hint: 'Enter your full name',
                          prefixIcon: Icons.person_outline,
                          controller: _nameCtrl,
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Full name is required' : null,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Faculty Email
                        GlowInput(
                          label: 'Faculty Email',
                          hint: 'name.dept@college.ac.in',
                          prefixIcon: Icons.email_outlined,
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Email is required';
                            
                            final email = v.trim().toLowerCase();
                            if (!email.contains('@')) return 'Enter a valid email address';
                            
                            // ── Domain restriction ────────────────────────────
                            if (!email.endsWith('@${Env.allowedEmailDomain}')) {
                              return 'Only @${Env.allowedEmailDomain} emails are allowed';
                            }

                            // Check teacher format (no trailing digits in local part)
                            final role = detectRoleFromEmail(email);
                            if (role != UserRole.teacher) {
                              if (role == UserRole.student) {
                                return 'This looks like a student email (ends in 2 digits).';
                              }
                              return 'Invalid faculty email format. Should have no trailing digits.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        
                        // Teacher Badge
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.accentBlue.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppRadius.full),
                              border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.4)),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.person_outline, size: 13, color: AppColors.accentRoyal),
                              const SizedBox(width: 5),
                              Text('Teacher Account', style: GoogleFonts.poppins(
                                fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.accentRoyal)),
                            ]),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Password
                        GlowInput(
                          controller: _passCtrl,
                          label: 'Password',
                          hint: 'Min 6 characters',
                          obscure: true,
                          prefixIcon: Icons.lock_outline,
                          validator: (_) {
                            if (_passCtrl.text.isEmpty) return 'Password is required';
                            if (_passCtrl.text.length < 6) return 'Min 6 characters';
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Branch / Department
                        GlowInput(
                          label: 'Branch / Department',
                          hint: 'e.g. Computer Science Engineering',
                          prefixIcon: Icons.school_outlined,
                          controller: _courseCtrl,
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Degree
                        GlowInput(
                          label: 'Degree (optional)',
                          hint: 'e.g. PhD, M.Tech, MD, M.Sc',
                          prefixIcon: Icons.workspace_premium_outlined,
                          controller: _degreeCtrl,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Contact Number
                        GlowInput(
                          label: 'Contact Number (optional)',
                          hint: '+91 XXXXX XXXXX',
                          prefixIcon: Icons.phone_outlined,
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Submit
                        GlowButton(
                          label: 'Create Faculty Account',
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
                                style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                                children: [
                                  TextSpan(
                                    text: 'Login here',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12, color: AppColors.accentRoyal, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ).animate(delay: 250.ms).fadeIn(duration: 500.ms).slideY(begin: 0.15, end: 0),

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
