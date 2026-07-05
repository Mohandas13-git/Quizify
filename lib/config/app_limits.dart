/// App-wide limits (notifications, leaderboards, uploads, timers).
class AppLimits {
  AppLimits._();

  static const int notificationFeedLimit = 30;
  static const int leaderboardSize = 20;

  static const int otpResendCooldownSeconds = 60;
  static const int examAutosaveIntervalSeconds = 20;

  /// Timer turns warning below this many seconds remaining.
  static const int examTimerWarningSeconds = 300;
  static const int examTimerCriticalSeconds = 60;

  static const int imageUploadMaxBytes = 2 * 1024 * 1024;
  static const int imageUploadQuality = 80;
  static const List<String> imageUploadExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  /// Violations before client auto-submit; server rejects above this.
  static const int maxTabSwitches = 2;

  /// Matches `exams.late_grace_seconds` DB default (seconds after end_at).
  static const int defaultLateGraceSeconds = 120;
}
