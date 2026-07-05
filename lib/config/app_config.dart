import 'package:flutter/foundation.dart';

/// Runtime flags for security and demo behaviour.
class AppConfig {
  /// Strict integrity / proxy checks (disable in debug for campus Wi‑Fi & emulators).
  static bool get strictSecurityChecks {
    const override = String.fromEnvironment('STRICT_SECURITY');
    if (override == 'true') return true;
    if (override == 'false') return false;
    return kReleaseMode;
  }

  /// Block FLAG_SECURE / clipboard wipe during exams in debug builds.
  static bool get examHardeningEnabled => kReleaseMode || strictSecurityChecks;
}
