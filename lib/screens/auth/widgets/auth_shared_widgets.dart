import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/glow_widgets.dart';
import '../../../services/app_state.dart';
import '../../../services/app_exceptions.dart';


Widget authBackBtn(BuildContext context) => GestureDetector(
  onTap: () {
    if (Navigator.canPop(context)) {
      Navigator.maybePop(context);
    }
  },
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
);

class ForgotPasswordSheet extends StatefulWidget {
  final Function(String email)? onOtpSent;
  const ForgotPasswordSheet({super.key, this.onOtpSent});
  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  final _emailCtrl = TextEditingController();
  String? _error;
  String? _success;
  bool _loading = false;
  
  @override
  void dispose() { _emailCtrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
        left: 24, right: 24, top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('Reset Password', style: GoogleFonts.poppins(
          fontSize: 18, fontWeight: FontWeight.w700,
          color: AppColors.textPrimary)),
      const SizedBox(height: 6),
      Text('Enter your email to receive a 6-digit OTP.',
          style: GoogleFonts.poppins(
              fontSize: 13, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpacing.lg),
      GlowInput(
        hint: 'your.email@college.ac.in',
        prefixIcon: Icons.email_outlined,
        controller: _emailCtrl,
        keyboardType: TextInputType.emailAddress,
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.error)),
        ),
      if (_success != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_success!, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.success)),
        ),
      const SizedBox(height: AppSpacing.md),
      GlowButton(
        label: 'Send OTP', 
        isLoading: _loading,
        onTap: () async {
          final email = _emailCtrl.text.trim();
          if (email.isEmpty) return;
          setState(() { _error = null; _success = null; _loading = true; });
          
          final state = context.read<AppState>();
          final ok = await state.sendPasswordReset(email);
          if (!context.mounted) return;
          
          setState(() => _loading = false);
          
          if (ok) {
            setState(() => _success = 'OTP sent! Check your inbox.');
            
            if (widget.onOtpSent != null) {
              widget.onOtpSent!(email);
            } else {
              Navigator.pop(context);
            }
          } else {
            setState(() => _error = state.errorMessage ?? 'Failed to send OTP.');
          }
        }
      ),
    ]),
  );
}

class OtpEntrySheet extends StatefulWidget {
  final String email;
  final VoidCallback onVerified;
  const OtpEntrySheet({super.key, required this.email, required this.onVerified});
  @override
  State<OtpEntrySheet> createState() => _OtpEntrySheetState();
}

class _OtpEntrySheetState extends State<OtpEntrySheet> {
  final _otpCtrl = TextEditingController();
  String? _error;
  bool _loading = false;
  
  @override
  void dispose() { _otpCtrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
        left: 24, right: 24, top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('Enter OTP', style: GoogleFonts.poppins(
          fontSize: 18, fontWeight: FontWeight.w700,
          color: AppColors.textPrimary)),
      const SizedBox(height: 6),
      Text('Enter the 6-digit code sent to\n${widget.email}',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
              fontSize: 13, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpacing.lg),
      GlowInput(
        hint: '6-digit OTP',
        prefixIcon: Icons.pin_outlined,
        controller: _otpCtrl,
        keyboardType: TextInputType.number,
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.error)),
        ),
      const SizedBox(height: AppSpacing.md),
      GlowButton(
        label: 'Verify OTP', 
        isLoading: _loading,
        onTap: () async {
          final otp = _otpCtrl.text.trim();
          if (otp.isEmpty) return;
          setState(() { _error = null; _loading = true; });
          
          try {
            await context.read<AppState>().auth
                .verifyOtpForRecovery(email: widget.email, token: otp);
            if (!context.mounted) return;
            Navigator.pop(context);
            widget.onVerified();
          } on AppException catch (e) {
            if (context.mounted) {
              setState(() { _error = e.message; _loading = false; });
            }
          } catch (e) {
            if (context.mounted) {
              setState(() { _error = 'Invalid OTP. Please try again.'; _loading = false; });
            }
          }
        }
      ),
    ]),
  );
}

class NewPasswordSheet extends StatefulWidget {
  const NewPasswordSheet({super.key});
  @override
  State<NewPasswordSheet> createState() => _NewPasswordSheetState();
}

class _NewPasswordSheetState extends State<NewPasswordSheet> {
  final _passCtrl    = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _error;
  bool _loading = false;
  
  @override
  void dispose() { _passCtrl.dispose(); _confirmCtrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
        left: 24, right: 24, top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('Set New Password', style: GoogleFonts.poppins(
          fontSize: 18, fontWeight: FontWeight.w700,
          color: AppColors.textPrimary)),
      const SizedBox(height: 6),
      Text('Create a new password (min 6 characters).',
          style: GoogleFonts.poppins(
              fontSize: 13, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpacing.lg),
      GlowInput(
        hint: 'New password',
        obscure: true,
        prefixIcon: Icons.lock_outline,
        controller: _passCtrl,
      ),
      const SizedBox(height: AppSpacing.md),
      GlowInput(
        hint: 'Confirm new password',
        obscure: true,
        prefixIcon: Icons.lock_outline,
        controller: _confirmCtrl,
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.error)),
        ),
      const SizedBox(height: AppSpacing.md),
      GlowButton(
        label: 'Reset Password', 
        isLoading: _loading,
        onTap: () async {
          final pass    = _passCtrl.text;
          final confirm = _confirmCtrl.text;
          if (pass.length < 6) {
            setState(() => _error = 'Password must be at least 6 characters');
            return;
          }
          if (pass != confirm) {
            setState(() => _error = 'Passwords do not match');
            return;
          }
          
          setState(() { _error = null; _loading = true; });
          
          try {
            await context.read<AppState>().auth.resetPassword(pass);
            if (!context.mounted) return;
            Navigator.pop(context); // close sheet
            await context.read<AppState>().signOut();
            if (!context.mounted) return;
            // This snackbar is fine because the modal is popped now, so it will show on the main Scaffold
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Password reset! Please log in with your new password.'),
                backgroundColor: AppColors.success));
          } on AppException catch (e) {
            if (context.mounted) {
              setState(() { _error = e.message; _loading = false; });
            }
          } catch (e) {
            if (context.mounted) {
              setState(() { _error = 'Failed to reset password. Please try again.'; _loading = false; });
            }
          }
        }
      ),
    ]),
  );
}
