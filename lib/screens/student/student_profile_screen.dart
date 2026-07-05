// lib/screens/student/student_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../services/app_state.dart';

import '../welcome_screen.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key});
  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  bool _editing = false;
  bool _saving = false;

  late TextEditingController _nameCtrl;
  late TextEditingController _courseCtrl;
  late TextEditingController _semCtrl;
  late TextEditingController _secCtrl;
  late TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    final user = context.read<AppState>().currentUser;
    _nameCtrl   = TextEditingController(text: user?.fullName ?? '');
    _courseCtrl = TextEditingController(text: user?.course ?? '');
    _semCtrl    = TextEditingController(text: user?.semester ?? '');
    _secCtrl    = TextEditingController(text: user?.section ?? '');
    _phoneCtrl  = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    for (final c in [_nameCtrl, _courseCtrl, _semCtrl, _secCtrl, _phoneCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final user = context.read<AppState>().currentUser;
    if (user == null) return;
    setState(() => _saving = true);

    final updated = user.copyWith(
      fullName: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : user.fullName,
      course:   _courseCtrl.text.trim().isNotEmpty ? _courseCtrl.text.trim() : null,
      clearCourse: _courseCtrl.text.trim().isEmpty,
      semester: _semCtrl.text.trim().isNotEmpty ? _semCtrl.text.trim() : null,
      clearSemester: _semCtrl.text.trim().isEmpty,
      section:  _secCtrl.text.trim().isNotEmpty ? _secCtrl.text.trim() : null,
      clearSection: _secCtrl.text.trim().isEmpty,
      phone:    _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
      clearPhone: _phoneCtrl.text.trim().isEmpty,
    );

    final ok = await context.read<AppState>().updateProfile(updated);
    if (mounted) {
      setState(() { _saving = false; _editing = false; });
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.read<AppState>().errorMessage ?? 'Update failed.',
              style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;

    if (user == null) {
      return const GlowScaffold(
        child: Center(child: CircularProgressIndicator(color: AppColors.accentRoyal)),
      );
    }

    return GlowScaffold(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              // Header
              Row(children: [
                const AppLogo(size: 28, showText: true),
                const Spacer(),
                Text('Student Profile', style: GoogleFonts.poppins(
                    fontSize: 11, color: AppColors.textSecondary)),
              ]).animate().fadeIn(duration: 400.ms),
              const SizedBox(height: AppSpacing.xl),

              // Avatar
              Stack(children: [
                Container(
                  width: 88, height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.primaryButtonGradient,
                    boxShadow: AppShadows.glowPurple,
                    border: Border.all(color: AppColors.accentRoyal, width: 2),
                  ),
                  child: Center(child: Text(
                    user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
                    style: GoogleFonts.poppins(fontSize: 36, fontWeight: FontWeight.w700,
                        color: Colors.white),
                  )),
                ),
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    width: 28, height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.primaryButtonGradient,
                      border: Border.all(color: AppColors.bgDeepBlack, width: 2),
                    ),
                    child: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 14),
                  ),
                ),
              ]).animate(delay: 100.ms).scale(
                  begin: const Offset(0.5, 0.5), end: const Offset(1, 1),
                  duration: 500.ms, curve: Curves.elasticOut),
              const SizedBox(height: AppSpacing.md),

              Text(user.fullName, style: GoogleFonts.poppins(
                  fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary))
                  .animate(delay: 200.ms).fadeIn(),
              if (user.usn != null) ...[
                const SizedBox(height: 6),
                GlowBadge(label: user.usn!, color: AppColors.accentRoyal),
              ],
              const SizedBox(height: AppSpacing.xl),

              // Info / Edit card
              GlowCard(
                child: Column(children: [
                  if (!_editing) ...[
                    _InfoRow(icon: Icons.badge_outlined,      label: 'USN',      value: user.usn ?? '—'),
                    const _Div(),
                    _InfoRow(icon: Icons.school_outlined,     label: 'Course',   value: user.course ?? '—'),
                    const _Div(),
                    _InfoRow(icon: Icons.calendar_today,      label: 'Semester', value: user.semester ?? '—'),
                    const _Div(),
                    _InfoRow(icon: Icons.group_outlined,      label: 'Section',  value: user.section ?? '—'),
                    const _Div(),
                    _InfoRow(icon: Icons.email_outlined,      label: 'Email',    value: user.email),
                    const _Div(),
                    _InfoRow(icon: Icons.phone_outlined,      label: 'Phone',    value: user.phone ?? '—'),
                  ] else ...[
                    GlowInput(label: 'Full Name', hint: 'Your full name',
                        prefixIcon: Icons.person_outline, controller: _nameCtrl),
                    const SizedBox(height: AppSpacing.md),
                    GlowInput(label: 'Course', hint: 'e.g. Computer Science Engineering',
                        prefixIcon: Icons.school_outlined, controller: _courseCtrl),
                    const SizedBox(height: AppSpacing.md),
                    Row(children: [
                      Expanded(child: GlowInput(label: 'Semester', hint: '5th Semester',
                          prefixIcon: Icons.calendar_today, controller: _semCtrl)),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: GlowInput(label: 'Section', hint: 'A Section',
                          prefixIcon: Icons.group_outlined, controller: _secCtrl)),
                    ]),
                    const SizedBox(height: AppSpacing.md),
                    GlowInput(label: 'Phone', hint: '+91 XXXXX XXXXX',
                        prefixIcon: Icons.phone_outlined, controller: _phoneCtrl,
                        keyboardType: TextInputType.phone),
                    const SizedBox(height: AppSpacing.lg),
                    Row(children: [
                      Expanded(child: GlowButton(label: 'Cancel', isOutlined: true,
                          onTap: () => setState(() => _editing = false))),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: GlowButton(label: 'Save Changes',
                          isLoading: _saving, onTap: _saveProfile)),
                    ]),
                  ],
                ]),
              ).animate(delay: 300.ms).fadeIn().slideY(begin: 0.2, end: 0),

              if (!_editing) ...[
                const SizedBox(height: AppSpacing.md),
                GlowButton(label: 'Edit Profile', icon: Icons.edit_outlined,
                    isOutlined: true, onTap: () => setState(() => _editing = true))
                    .animate(delay: 400.ms).fadeIn(),
              ],

              const SizedBox(height: AppSpacing.xl),
              GlowButton(
                label: 'Sign Out', isOutlined: true,
                onTap: () async {
                  await context.read<AppState>().signOut();
                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
                  }
                },
              ).animate(delay: 500.ms).fadeIn(),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon; final String label; final String value;
  const _InfoRow({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Row(children: [
    Icon(icon, color: AppColors.accentRoyal, size: 18),
    const SizedBox(width: 12),
    Text(label, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary)),
    const Spacer(),
    Flexible(child: Text(value, style: GoogleFonts.poppins(
        fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
        overflow: TextOverflow.ellipsis, textAlign: TextAlign.end)),
  ]);
}

class _Div extends StatelessWidget {
  const _Div();
  @override
  Widget build(BuildContext context) => const Divider(color: AppColors.borderSubtle, height: 20);
}
