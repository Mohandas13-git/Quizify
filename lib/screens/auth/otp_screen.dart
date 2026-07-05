// lib/screens/auth/otp_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:provider/provider.dart';
import '../../config/app_limits.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../services/app_state.dart';
import '../../models/app_models.dart';
import '../student/student_dashboard.dart';
import '../teacher/teacher_dashboard.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final String? fullName;
  final UserRole? role;
  final String? usn;
  final String? course;
  final String? semester;
  final String? section;
  final String? phone;

  const OtpScreen({
    super.key,
    required this.email,
    this.fullName,
    this.role,
    this.usn,
    this.course,
    this.semester,
    this.section,
    this.phone,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  String _otp = '';
  int _resendCountdown = AppLimits.otpResendCooldownSeconds;
  Timer? _timer;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  String get _maskedEmail {
    final parts = widget.email.split('@');
    if (parts.length != 2) return widget.email;
    final name = parts[0];
    final masked = name.length > 3 ? '${name.substring(0, 3)}***@${parts[1]}' : '${name[0]}***@${parts[1]}';
    return masked;
  }

  Future<void> _verify() async {
    if (_otp.length < 6 || _verifying) return;
    setState(() => _verifying = true);
    final state = context.read<AppState>();
    final ok = await state.verifyOtp(
      email: widget.email,
      token: _otp,
      fullName: widget.fullName,
      role: widget.role,
      usn: widget.usn,
      course: widget.course,
      semester: widget.semester,
      section: widget.section,
      phone: widget.phone,
    );
    if (!mounted) return;
    setState(() => _verifying = false);
    if (ok) {
      final isTeacher = state.currentUser?.role == UserRole.teacher;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => isTeacher ? const TeacherDashboard() : const StudentDashboard()),
        (_) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(state.errorMessage ?? 'Invalid code. Try again.',
            style: GoogleFonts.poppins(color: Colors.white)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ));
    }
  }

  Future<void> _resend() async {
    if (_resendCountdown > 0) return;
    try {
      await context.read<AppState>().auth.resendOtp(widget.email);
      // Cancel any existing timer before starting a new one
      _timer?.cancel();
      setState(() {
        _resendCountdown = AppLimits.otpResendCooldownSeconds;
        _otp = '';
      });
      _startCountdown();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('New code sent!'), backgroundColor: AppColors.success));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to resend code. Please try again.',
              style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  // True when this is a registration OTP (not just a resend from login)
  bool get _isRegistration => widget.fullName != null && widget.role != null;

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AppState>().isLoading;

    // Block accidental back-navigation during registration so the user
    // cannot skip OTP and end up with an unverified/profileless account.
    return PopScope(
      canPop: !_isRegistration,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isRegistration) {
          HapticFeedback.mediumImpact();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
              'Please verify your email to complete registration.',
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md)),
          ));
        }
      },
      child: GlowScaffold(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: _isRegistration
                    // During registration, show a locked indicator instead of back
                    ? Tooltip(
                        message: 'Verify your email to continue',
                        child: Container(
                          width: 38, height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.bgCardLight.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: AppColors.borderSubtle.withValues(alpha: 0.4)),
                          ),
                          child: const Icon(Icons.lock_outline,
                              color: AppColors.textMuted, size: 16),
                        ),
                      )
                    // For non-registration use (e.g., password reset), allow back
                    : GestureDetector(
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
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: 90, height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.primaryButtonGradient,
                  boxShadow: [BoxShadow(
                      color: AppColors.accentBlue.withValues(alpha: 0.5), blurRadius: 30)],
                ),
                child: const Icon(Icons.mark_email_unread_outlined, color: Colors.white, size: 42),
              ).animate().scale(begin: const Offset(0.3, 0.3), end: const Offset(1, 1),
                  duration: 600.ms, curve: Curves.elasticOut),
              const SizedBox(height: AppSpacing.lg),
              Text('Check your email',
                  style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)).animate(delay: 200.ms).fadeIn(),
              const SizedBox(height: 8),
              Text("We've sent a 6-digit code to\n$_maskedEmail",
                  style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary, height: 1.6),
                  textAlign: TextAlign.center).animate(delay: 300.ms).fadeIn(),
              const SizedBox(height: AppSpacing.xl),

              // PIN input
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: PinCodeTextField(
                  appContext: context,
                  length: 6,
                  onChanged: (v) => setState(() => _otp = v),
                  onCompleted: (_) => _verify(),
                  animationType: AnimationType.fade,
                  pinTheme: PinTheme(
                    shape: PinCodeFieldShape.box,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    fieldHeight: 56, fieldWidth: 34,
                    activeFillColor: AppColors.bgCardLight,
                    inactiveFillColor: AppColors.bgCard,
                    selectedFillColor: AppColors.bgCardLight,
                    activeColor: AppColors.accentRoyal,
                    inactiveColor: AppColors.borderSubtle,
                    selectedColor: AppColors.accentRoyal,
                    activeBorderWidth: 1.5,
                    inactiveBorderWidth: 1,
                    selectedBorderWidth: 1.5,
                  ),
                  enableActiveFill: true,
                  textStyle: GoogleFonts.poppins(
                      color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w700),
                  cursorColor: AppColors.accentRoyal,
                  keyboardType: TextInputType.number,
                ),
              ).animate(delay: 400.ms).fadeIn().slideY(begin: 0.2, end: 0),

              const SizedBox(height: AppSpacing.xl),
              GlowButton(label: 'Verify & Continue', onTap: _verify, isLoading: loading)
                  .animate(delay: 500.ms).fadeIn(),
              const SizedBox(height: AppSpacing.lg),

              GestureDetector(
                onTap: _resendCountdown == 0 ? _resend : null,
                child: RichText(
                  text: TextSpan(
                    text: "Didn't receive the code? ",
                    style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary),
                    children: [
                      TextSpan(
                        text: _resendCountdown > 0 ? 'Resend in ${_resendCountdown}s' : 'Resend code',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: _resendCountdown > 0 ? AppColors.textMuted : AppColors.accentRoyal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ).animate(delay: 600.ms).fadeIn(),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    ),
  ),
);
}
}
