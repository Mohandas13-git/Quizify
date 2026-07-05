import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_client.dart';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import 'app_exceptions.dart';


class ResultService {
  /// Submit exam answers for server-side grading.
  ///
  /// The server RPC `submit_exam_securely(p_exam_id, p_answers)`:
  ///   - Computes time_taken_seconds from exam_sessions.started_at (server clock)
  ///   - Grades all answers (MCQ + short answer)
  ///   - Inserts into results + student_answers
  ///   - Returns the complete result row as JSONB
  ///
  /// `timeTakenSeconds` and `sessionId` are intentionally NOT sent — the server
  /// computes time from the session and ignores any client-provided values.
  Future<ExamResult> submitResult({
    required String examId,
    required String userId,
    required String examTitle,
    required List<dynamic> answers,
  }) async {
    try {
      final resultData = await db.rpc('submit_exam_securely', params: {
        'p_exam_id':    examId,
        'p_answers':    answers,
      });

      if (resultData == null) {
        throw AppException('Failed to record result. Please try again.');
      }

      return ExamResult.fromJson(Map<String, dynamic>.from(resultData as Map));
    } on PostgrestException catch (e) {
      if (e.code == 'P0001') {
        throw AppException(e.message);
      }
      if (e.code == '23505') {
        throw AppException('You have already submitted this exam. Re-attempts are not allowed.');
      }
      throw AppException.fromPostgrest(e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException('Submission error: $e');
    }
  }

  Future<List<ExamResult>> getStudentResults(String userId) async {
    try {
      final data = await db.from('results')
          .select('*, exams(passing_marks)')
          .eq('user_id', userId).order('submitted_at', ascending: false);
      return (data as List)
          .map((r) => ExamResult.fromJson(r))
          .toList();
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<List<StudentAnswer>> getStudentAnswers(String resultId) async {
    try {
      final data = await db.from('student_answers').select().eq('result_id', resultId);
      return (data as List).map((r) => StudentAnswer.fromJson(r)).toList();
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  /// Get exam results for a teacher's exam.
  ///
  /// This uses the `users!inner(full_name, usn)` join which works because
  /// the RLS policy `users_select_teacher_students` allows teachers to SELECT
  /// from users WHERE a result exists for that user on the teacher's exam.
  /// The join goes through: results → exam_id → exams.created_by = auth.uid().
  Future<List<ExamResult>> getExamResults(String examId) async {
    try {
      final data = await db.from('results')
          .select('*, users!inner(full_name, usn), exams(passing_marks)')
          .eq('exam_id', examId).order('score', ascending: false);
      return (data as List).map((r) {
        return ExamResult.fromJson({
          ...r,
          'user_name': r['users']?['full_name'],
          'usn':       r['users']?['usn'],
        });
      }).toList();
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<List<LeaderboardEntry>> getLeaderboard(String examId) async {
    try {
      final data = await db.rpc('get_exam_leaderboard', params: {'p_exam_id': examId});
      return _mapLeaderboardRpc(data);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<List<LeaderboardEntry>> getGlobalLeaderboard() async {
    try {
      final data = await db.rpc('get_global_leaderboard');
      return _mapLeaderboardRpc(data);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  List<LeaderboardEntry> _mapLeaderboardRpc(dynamic data) {
    if (data == null) return [];
    return (data as List).map((r) {
      final row = r as Map<String, dynamic>;
      return LeaderboardEntry(
        rank:     (row['rank'] as num?)?.toInt() ?? 0,
        userId:   row['user_id'] as String,
        userName: row['full_name'] as String? ?? 'Unknown',
        usn:      row['usn'] as String?,
        score:    (row['score'] as num).toDouble(),
        avatarUrl: row['avatar_url'] as String?,
      );
    }).toList();
  }

  Future<Map<String, int>> getTeacherStats(String teacherId) async {
    try {
      final data = await db.rpc('get_teacher_dashboard_stats', params: {
        'p_teacher_id': teacherId,
      });
      if (data == null) return _zero();
      
      return {
        'active_exams':   data['active_exams'] as int? ?? 0,
        'total_exams':    data['total_exams'] as int? ?? 0,
        'total_students': data['total_students'] as int? ?? 0,
        'avg_score':      (data['avg_score'] as num?)?.round() ?? 0,
        'pass_rate':      (data['pass_rate'] as num?)?.round() ?? 0,
      };
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    } catch (e) {
      throw AppException('Failed to load dashboard stats: $e');
    }
  }

  Future<List<AppUser>> getTeacherStudents(String teacherId) async {
    try {
      // Use the SECURITY DEFINER RPC (bypasses RLS)
      final data = await db.rpc('get_teacher_students', params: {
        'p_teacher_id': teacherId,
      });
      if (data != null && data is List) {
        return data.map((u) => AppUser.fromJson(Map<String, dynamic>.from(u))).toList();
      }
      return [];
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    }
  }

  /// Export results as CSV.
  ///
  /// Uses `getExamResults` (which already handles the RLS-safe join)
  /// instead of separate users table query.
  Future<void> exportResultsCsv(String examId, String examTitle) async {
    if (kIsWeb) {
      throw AppException('CSV export is not supported on Web. Use the mobile app.');
    }
    try {
      // Re-use the RLS-safe getExamResults method
      final results = await getExamResults(examId);
      if (results.isEmpty) throw AppException('No results to export.');

      // Build CSV
      List<List<dynamic>> rows = [];
      rows.add(['Student Name', 'USN', 'Score (%)', 'Pass/Fail', 'Total Questions', 'Time Taken', 'Submitted At']);

      for (final r in results) {
        rows.add([
          r.userName ?? 'Unknown',
          r.usn ?? 'N/A',
          r.score,
          r.passed ? 'Passed' : 'Failed',
          r.totalQuestions,
          r.formattedTime,
          r.submittedAt.toIso8601String(),
        ]);
      }

      final csvData = const CsvEncoder().convert(rows);

      // Save and share
      final dir = await getTemporaryDirectory();
      final sanitizedTitle = examTitle.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final path = '${dir.path}/${sanitizedTitle}_results.csv';
      final file = File(path);
      await file.writeAsString(csvData);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path)],
          subject: '$examTitle Results',
          title: '$examTitle Results',
        ),
      );

    } on PostgrestException catch (e) { 
      throw AppException.fromPostgrest(e); 
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException('Failed to export CSV: ${e.toString()}');
    }
  }

  Map<String, int> _zero() =>
      {'active_exams':0,'total_exams':0,'total_students':0,'avg_score':0,'pass_rate':0};
}
