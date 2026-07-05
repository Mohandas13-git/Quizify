/// Exam creation, integrity, and timing policy defaults.
/// Per-exam DB values override where noted (e.g. passing_marks, late_grace_seconds).
class ExamPolicy {
  ExamPolicy._();

  /// Mirrors `exams.passing_marks` DEFAULT in Supabase.
  static const int defaultPassingMarks = 40;

  static const int minPassingPercent = 10;
  static const int maxPassingPercent = 95;

  static const int defaultDurationMinutes = 60;
  static const int minDurationMinutes = 15;
  static const int maxDurationMinutes = 300;
  static const int defaultTotalQuestions = 20;
  static const List<int> allowedDurationsMinutes = [15, 30, 45, 60, 90, 120, 180];

  static const int minQuestions = 1;
  static const int maxQuestions = 200;

  static const int examCodeLength = 8;

  static int clampPassing(int value) =>
      value.clamp(minPassingPercent, maxPassingPercent);

  static int clampQuestionCount(int value) =>
      value.clamp(minQuestions, maxQuestions);

  static int clampDuration(int value) =>
      value.clamp(minDurationMinutes, maxDurationMinutes);
}
