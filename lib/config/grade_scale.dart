import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Letter grade bands (independent of pass/fail threshold).
class GradeScale {
  GradeScale._();

  static String letterFor(int score, {required int passingMarks}) {
    if (score < passingMarks) return 'F';
    if (score >= 100) return 'O';
    
    final range = 100 - passingMarks;
    final step = range / 5.0;
    
    if (score >= passingMarks + (step * 4)) return 'O';
    if (score >= passingMarks + (step * 3)) return 'A+';
    if (score >= passingMarks + (step * 2)) return 'A';
    if (score >= passingMarks + step) return 'B+';
    return 'C';
  }

  /// UI coloring for score badges (aligned with pass threshold).
  static Color scoreColor(int score, int passingMarks) {
    if (score < passingMarks) return AppColors.error;
    if (score >= 100) return AppColors.success;
    
    final range = 100 - passingMarks;
    final step = range / 5.0;
    
    if (score >= passingMarks + (step * 4)) return AppColors.success;
    if (score >= passingMarks + (step * 2)) return AppColors.accentRoyal;
    return AppColors.warning;
  }
}
