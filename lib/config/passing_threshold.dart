import 'exam_policy.dart';
import 'grade_scale.dart';
import 'package:flutter/material.dart';

/// Pass/fail threshold from per-exam `exams.passing_marks`.
class PassingThreshold {
  PassingThreshold._();

  static const int defaultPassingMarks = ExamPolicy.defaultPassingMarks;

  static int resolveFromJson(Map<String, dynamic> json) {
    final direct = json['passing_marks'];
    if (direct is num) return ExamPolicy.clampPassing(direct.toInt());

    final exams = json['exams'];
    if (exams is Map<String, dynamic>) {
      final nested = exams['passing_marks'];
      if (nested is num) return ExamPolicy.clampPassing(nested.toInt());
    }
    if (exams is List && exams.isNotEmpty) {
      final first = exams.first;
      if (first is Map<String, dynamic>) {
        final nested = first['passing_marks'];
        if (nested is num) return ExamPolicy.clampPassing(nested.toInt());
      }
    }

    return defaultPassingMarks; // Safe fallback — never crash the UI
  }

  static bool isPassing(int score, int passingMarks) => score >= passingMarks;

  static Color scoreColor(int score, int passingMarks) =>
      GradeScale.scoreColor(score, passingMarks);
}
