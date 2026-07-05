import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:quizify/services/app_exceptions.dart';

void main() {
  group('Error Handling Module - Exception Mapping', () {
    
    test('AuthException mapping: Invalid Credentials', () {
      const e = AuthException('Invalid login credentials');
      final appEx = AppException.fromAuth(e);
      expect(appEx.message, contains('Incorrect email or password'));
    });

    test('AuthException mapping: Unconfirmed Email', () {
      const e = AuthException('Email not confirmed');
      final appEx = AppException.fromAuth(e);
      expect(appEx.message, contains('verify your email'));
    });

    test('AuthException mapping: Email Sending Error (Rate limit/SMTP)', () {
      const e = AuthException('Error sending email: SMTP error');
      final appEx = AppException.fromAuth(e);
      expect(appEx.message, contains('Wait ~1 hour'));
    });

    test('PostgrestException mapping: Missing Tables (42P01)', () {
      const e = PostgrestException(message: 'Table not found', code: '42P01');
      final appEx = AppException.fromPostgrest(e);
      expect(appEx.message, contains('supabase_schema.sql'));
    });

    test('PostgrestException mapping: Unique Constraint (23505)', () {
      const e = PostgrestException(message: 'Duplicate key', code: '23505');
      final appEx = AppException.fromPostgrest(e);
      expect(appEx.message, contains('already exists'));
    });

    test('StorageException mapping: 404 Bucket Missing', () {
      const e = StorageException('The resource was not found (404)');
      final appEx = AppException.fromStorage(e);
      expect(appEx.message, contains('bucket "question_images" not found'));
    });
  });
}
