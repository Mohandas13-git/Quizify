import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';

class AsyncDashboardScaffold extends StatelessWidget {
  final bool isLoading;
  final String? error;
  final Future<void> Function() onRefresh;
  final Widget child;

  const AsyncDashboardScaffold({
    super.key,
    required this.isLoading,
    this.error,
    required this.onRefresh,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const SafeArea(
        child: Center(
          child: CircularProgressIndicator(color: AppColors.accentRoyal),
        ),
      );
    }

    if (error != null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 48),
              const SizedBox(height: 16),
              Text(
                error!,
                style: GoogleFonts.poppins(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              GlowButton(
                label: 'Retry',
                onTap: onRefresh,
                width: 120,
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.accentRoyal,
        backgroundColor: AppColors.bgCard,
        onRefresh: onRefresh,
        child: child,
      ),
    );
  }
}
