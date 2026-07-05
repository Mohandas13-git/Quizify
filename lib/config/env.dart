// lib/config/env.dart
import 'institution_config.dart';

class Env {
  static String get supabaseUrl {
    const url = String.fromEnvironment('SUPABASE_URL');
    return url.isNotEmpty ? url : 'YOUR_SUPABASE_URL';
  }

  static String get supabaseAnonKey {
    const key = String.fromEnvironment('SUPABASE_ANON_KEY');
    return key.isNotEmpty ? key : 'YOUR_SUPABASE_ANON_KEY';
  }

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('YOUR_PROJECT');

  static const String appName = 'Quizify';
  static const String collegeName = InstitutionConfig.collegeName;
  static const String appVersion = '1.0.0';
  static const String allowedEmailDomain = InstitutionConfig.allowedEmailDomain;
}
