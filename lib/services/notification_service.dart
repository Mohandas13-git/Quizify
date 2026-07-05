import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_limits.dart';
import '../models/app_models.dart';
import 'app_exceptions.dart';

SupabaseClient get _db => Supabase.instance.client;

class NotificationService {
  Future<List<AppNotification>> getNotifications(String userId) async {
    try {
      final data = await _db.from('notifications').select()
          .eq('user_id', userId).order('created_at', ascending: false)
          .limit(AppLimits.notificationFeedLimit);
      return (data as List).map((n) => AppNotification.fromJson(n)).toList();
    } on PostgrestException catch (e) { 
      if (e.code == '42P01') return []; // Table doesn't exist
      throw AppException.fromPostgrest(e); 
    }
  }

  Future<int> getUnreadCount(String userId) async {
    try {
      final data = await _db.from('notifications').select('id')
          .eq('user_id', userId).eq('is_read', false);
      return (data as List).length;
    } on PostgrestException catch (e) {
      if (e.code == '42P01') return 0; // Table doesn't exist
      throw AppException.fromPostgrest(e);
    } catch (e) {
      // Non-critical — return 0 if notification table doesn't exist yet
      // but only for truly unexpected errors (network etc.)
      return 0;
    }
  }

  Future<void> markAllRead(String userId) async {
    try {
      await _db.from('notifications').update({'is_read': true}).eq('user_id', userId);
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    } catch (e) {
      throw AppException('Failed to mark notifications as read: $e');
    }
  }

  Future<void> createResultNotification({
    required String userId,
    required String examTitle,
    required int score,
    required bool passed,
  }) async {
    try {
      await _db.from('notifications').insert({
        'user_id': userId,
        'title':   passed ? '🎉 Exam Passed!' : '📋 Result Published',
        'body':    '$examTitle - You scored $score%. ${passed ? "Congratulations!" : "Keep practicing!"}',
        'type':    'result_published',
        'metadata': {'score': score, 'passed': passed},
      });
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    } catch (e) {
      throw AppException('Failed to create result notification: $e');
    }
  }

  Future<void> createExamNotification({
    required String userId,
    required String examTitle,
    required String examCode,
  }) async {
    try {
      await _db.from('notifications').insert({
        'user_id':  userId,
        'title':    'New Exam Available',
        'body':     '$examTitle is now active. Code: $examCode',
        'type':     'exam_scheduled',
        'metadata': {'exam_code': examCode},
      });
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    } catch (e) {
      throw AppException('Failed to create exam notification: $e');
    }
  }
}
