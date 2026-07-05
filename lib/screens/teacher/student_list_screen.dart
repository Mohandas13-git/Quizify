// lib/screens/teacher/student_list_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';

class TeacherStudentListScreen extends StatefulWidget {
  const TeacherStudentListScreen({super.key});

  @override
  State<TeacherStudentListScreen> createState() => _TeacherStudentListScreenState();
}

class _TeacherStudentListScreenState extends State<TeacherStudentListScreen> {
  List<AppUser> _students = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final state = context.read<AppState>();
      final tid = state.currentUser?.id;
      if (tid == null) return;
      final data = await state.resultService.getTeacherStudents(tid);
      if (mounted) setState(() { _students = data; _loading = false; });
    } on AppException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlowScaffold(
      appBar: AppBar(
        title: Text('Total Students', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.accentRoyal,
          backgroundColor: AppColors.bgCard,
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: AppColors.accentRoyal));
    if (_error != null) return _ErrorView(message: _error!, onRetry: _load);
    if (_students.isEmpty) return _EmptyView();

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: _students.length,
      itemBuilder: (context, i) {
        final s = _students[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: GlowCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 48, height: 48,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.primaryButtonGradient,
                  ),
                  child: Center(
                    child: Text(s.fullName.isNotEmpty ? s.fullName[0].toUpperCase() : '?',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 18)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.fullName, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                      const SizedBox(height: 2),
                      Text(s.usn ?? 'No USN', style: GoogleFonts.poppins(fontSize: 12, color: AppColors.accentRoyal, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text(s.email, style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    GlowBadge(label: s.course ?? 'CS', color: AppColors.info),
                    const SizedBox(height: 4),
                    Text(s.section != null ? 'Sec: ${s.section}' : 'Sem: ${s.semester ?? "?"}', 
                        style: GoogleFonts.poppins(fontSize: 10, color: AppColors.textSecondary)),
                  ],
                ),
              ],
            ),
          ).animate(delay: Duration(milliseconds: 50 * i)).fadeIn().slideX(begin: 0.1, end: 0),
        );
      },
    );
  }
}

class _EmptyView extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.people_outline, color: AppColors.textMuted, size: 64),
      const SizedBox(height: 16),
      Text('No students have taken your exams yet.', style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textSecondary)),
    ]),
  );
}

class _ErrorView extends StatelessWidget {
  final String message; final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.error_outline, color: AppColors.error, size: 48),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textSecondary)),
        const SizedBox(height: 16),
        GlowButton(label: 'Retry', isOutlined: true, onTap: onRetry, width: 120, height: 42),
      ]),
    ),
  );
}
