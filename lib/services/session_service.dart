import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_client.dart';
import '../models/app_models.dart';
import 'app_exceptions.dart';


class SessionService {
  /// Start a secure exam session via server-side RPC.
  ///
  /// The RPC `start_exam_session_secure(p_exam_id, p_device_id)` handles:
  ///   - Timing window checks (start_at / end_at)
  ///   - Device binding (prevents multi-device cheating)
  ///   - Returning existing incomplete session if one exists
  ///
  /// NOTE: The RPC does NOT accept a password parameter — exam access
  /// verification happens separately via `verify_exam_password_and_get_id`.
  Future<ExamSession> startSession(String examId, String userId, {String? deviceId, String? password}) async {
    try {
      final data = await db.rpc('start_exam_session_secure', params: {
        'p_exam_id':   examId,
        'p_device_id': deviceId ?? 'unknown',
      });
      return ExamSession.fromJson(data);
    } on PostgrestException catch (e) {
      if (e.code == 'P0001') throw AppException(e.message);
      throw AppException.fromPostgrest(e);
    } catch (e) {
      throw AppException('Failed to start exam session: $e');
    }
  }

  Future<void> updateSession(String sessionId, {
    required List<dynamic> answers,
  }) async {
    try {
      await db.from('exam_sessions').update({
        'answers':          answers,
        'last_saved_at':    DateTime.now().toUtc().toIso8601String(),
      }).eq('id', sessionId);
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    } catch (e) {
      throw AppException('Failed to save progress: $e');
    }
  }

  Future<void> markCompleted(String sessionId) async {
    try {
      await db.from('exam_sessions')
          .update({'is_completed': true}).eq('id', sessionId);
    } on PostgrestException catch (e) {
      throw AppException('Failed to mark session complete: ${e.message}');
    } catch (e) {
      throw AppException('Session completion error: $e');
    }
  }
}
