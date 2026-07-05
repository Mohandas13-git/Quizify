import 'package:supabase_flutter/supabase_flutter.dart';

class AppException implements Exception {
  final String message;
  final String? code;
  AppException(this.message, {this.code});
  @override
  String toString() => message;

  factory AppException.fromAuth(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login credentials') || m.contains('invalid email or password') || m.contains('invalid credentials')) {
      return AppException('Incorrect email or password. Please try again.');
    }
    if (m.contains('email not confirmed')) {
      return AppException('Please verify your email. Check your inbox for the 6-digit code.');
    }
    if (m.contains('already registered')) {
      return AppException('An account with this email already exists. Try logging in.');
    }
    if (m.contains('weak password') || m.contains('password should be')) {
      return AppException(e.message);
    }
    if (m.contains('rate limit')) {
      return AppException('Too many attempts. Please wait a moment and try again.');
    }
    if (m.contains('network') || m.contains('fetch')) {
      return AppException('Network error. Check your internet connection.');
    }
    if (m.contains('sending') || (m.contains('email') && m.contains('error')) || m.contains('smtp')) {
      return AppException(
        'Could not send the OTP email.\n'
        'Supabase free tier limits email sends to 2–3/hour.\n'
        'Wait ~1 hour and try again, or configure a custom SMTP in:\n'
        'Supabase Dashboard → Authentication → Settings → SMTP.',
      );
    }
    return AppException('Auth error: ${e.message}');
  }

  factory AppException.fromPostgrest(PostgrestException e) {
    if (e.code == '23505') return AppException('This record already exists.');
    if (e.code == 'PGRST116') return AppException('Record not found.');
    if (e.code == '42501') return AppException('Permission denied.');
    if (e.code == 'PGRST202' || e.code == '42883') {
      return AppException(
        'Database function not found or signature mismatch.\n'
        'Please run the latest supabase_schema.sql in Supabase → SQL Editor → Run.',
      );
    }
    if (e.code == '42703') {
      return AppException(
        'Database column not found.\n'
        'Please run the latest supabase_schema.sql in Supabase → SQL Editor → Run.',
      );
    }
    if (e.code == 'PGRST205' || e.code == '42P01') {
      return AppException(
        'Database tables not found.\n'
        'Please run supabase_schema.sql in Supabase → SQL Editor → Run.',
      );
    }
    if (e.code == '23503') {
      return AppException(
        'Your profile row is missing from the database.\n'
        'Please sign out and sign in again to fix this automatically.',
      );
    }
    return AppException('Database error (${e.code}): ${e.message}');
  }

  factory AppException.fromStorage(StorageException e) {
    final m = e.message.toLowerCase();
    if (m.contains('not found') || m.contains('404')) {
      return AppException('Storage bucket "question_images" not found. Please create it in Supabase dashboard.');
    }
    if (m.contains('forbidden') || m.contains('403')) {
      return AppException('Permission denied. Ensure storage policies allow uploads.');
    }
    if (m.contains('too large')) {
      return AppException('File too large for Supabase storage limits.');
    }
    return AppException('Storage error: ${e.message}');
  }
}

class SecurityException extends AppException {
  SecurityException(super.message);
}

class RequiresPasswordException extends AppException {
  final dynamic exam; // dynamic to avoid circular import if needed, but AppModels is usually available. Wait, I will import it if needed. Actually we can just pass the Exam object.
  RequiresPasswordException(this.exam) : super('This exam is password-protected.');
}
