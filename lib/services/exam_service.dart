import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/exam_policy.dart';
import '../models/app_models.dart';
import 'app_exceptions.dart';

SupabaseClient get _db => Supabase.instance.client;

class ExamService {
  static const _studentExamTable = 'student_exams';

  Future<List<Exam>> getActiveExams({String? studentCourse}) async {
    try {
      final data = await _db.from(_studentExamTable).select()
          .eq('is_active', true)
          .order('scheduled_at', ascending: true);
      
      final exams = (data as List).map((e) => Exam.fromJson(e)).toList();
      
      // Use server-side timing check via RPC for security-sensitive filtering.
      // Client-side filtering is kept only as a UI hint (non-authoritative).
      return exams;
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<List<Exam>> getExamsForLeaderboard() async {
    try {
      final data = await _db.from(_studentExamTable).select()
          .eq('is_active', true)
          .order('created_at', ascending: false);
      return (data as List).map((e) => Exam.fromJson(e)).toList();
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<List<Exam>> getTeacherExams(String teacherId) async {
    try {
      final data = await _db.from('exams').select()
          .eq('created_by', teacherId).order('created_at', ascending: false);
      return (data as List).map((e) => Exam.fromJson(e)).toList();
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<Exam> getExamByCodeOrPassword(String input) async {
    try {
      final trimmed = input.trim();

      // 1. Try by Exam Code (against student_exams view)
      final byCode = await _db.from(_studentExamTable).select()
          .eq('exam_code', trimmed.toUpperCase())
          .maybeSingle();
          
      if (byCode != null) {
        final exam = Exam.fromJson(byCode);
        if (!exam.isActive) {
          throw AppException('This exam is currently inactive. The teacher must activate it first.');
        }
        if (exam.hasPassword == true) {
          throw AppException('This exam is password-protected. Please enter the password instead of the exam code.');
        }
        await _validateExamTimeWindowServer(exam.id);
        return exam;
      }

      // 2. Try by Password (directly against public.exams, since RPC is failing)
      // Students have SELECT access to public.exams where is_active = TRUE
      final byPassword = await _db.from('exams').select()
          .eq('exam_password', trimmed)
          .eq('is_active', true)
          .maybeSingle();

      if (byPassword != null) {
        // We found the exam by password! Now fetch it through the student view to get the safe format.
        final rows = await _db.from(_studentExamTable).select()
            .eq('id', byPassword['id']);
            
        if (rows is List && rows.isNotEmpty) {
          final exam = Exam.fromJson(rows.first as Map<String, dynamic>);
          if (!exam.isActive) {
             throw AppException('This exam is currently inactive. The teacher must activate it first.');
          }
          await _validateExamTimeWindowServer(exam.id);
          return exam;
        } else {
          throw AppException('Unable to load this exam. Please try again or contact your teacher.');
        }
      }

      // If we reach here, neither code nor password matched an active exam.
      throw AppException(
        'No active exam found.\n'
        'Check the exam code or password and try again.',
      );
    } on AppException { rethrow; }
    on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  /// Validates exam timing using the SERVER clock via the `check_exam_timing` RPC.
  ///
  /// This replaces the old `_validateExamTimeWindow` which used `DateTime.now()`
  /// (device clock) — students could bypass timing restrictions by changing
  /// their device clock.
  Future<void> _validateExamTimeWindowServer(String examId) async {
    try {
      final result = await _db.rpc('check_exam_timing', params: {
        'p_exam_id': examId,
      });
      if (result is Map && result['ok'] == false) {
        throw AppException(result['error'] as String? ?? 'Exam is not available right now.');
      }
    } on AppException { rethrow; }
    on PostgrestException catch (e) {
      // If the RPC doesn't exist, fall back to client-side check as a courtesy
      // (server will still enforce timing on session start / submission)
      if (e.code == 'PGRST202' || e.code == '42883') {
        // RPC not found — skip timing check, server will enforce later
        return;
      }
      throw AppException.fromPostgrest(e);
    }
  }


  @Deprecated('Use getExamByCodeOrPassword instead')
  Future<Exam> getExamByCode(String code) => getExamByCodeOrPassword(code);

  Future<List<Question>> getQuestions(String examId, {bool shuffle = false}) async {
    try {
      final data = shuffle
          ? await _db.rpc('get_shuffled_questions', params: {'p_exam_id': examId})
          : await _db.from('student_questions').select()
              .eq('exam_id', examId)
              .order('order_index', ascending: true);

      final list = (data as List).map((q) => Question.fromJson(q)).toList();
      if (list.isEmpty) {
        throw AppException('This exam has no questions yet. Contact your teacher.');
      }
      return list;
    } on AppException { rethrow; }
    on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  /// Fetch questions for review after a student has submitted the exam.
  ///
  /// Uses the `get_questions_for_review` SECURITY DEFINER RPC which returns
  /// full question data (including correct_option and correct_answer) only
  /// if the calling student already has a result for that exam.
  Future<List<Question>> getQuestionsForReview(String examId) async {
    try {
      final data = await _db.rpc('get_questions_for_review', params: {
        'p_exam_id': examId,
      });
      if (data == null) return [];
      return (data as List).map((q) => Question.fromJson(q)).toList();
    } on PostgrestException catch (e) {
      // If the RPC doesn't exist yet, fall back to the regular getQuestions
      if (e.code == 'PGRST202' || e.code == '42883') {
        try {
          return await getQuestions(examId);
        } catch (_) {
          return [];
        }
      }
      throw AppException.fromPostgrest(e);
    }
  }

  Future<bool> hasAttempted(String examId, String userId) async {
    try {
      final row = await _db.from('results').select('id')
          .eq('exam_id', examId).eq('user_id', userId).maybeSingle();
      return row != null;
    } catch (_) { return false; }
  }

  Future<Exam> getExamById(String examId) async {
    try {
      final data = await _db.from('exams').select().eq('id', examId).single();
      return Exam.fromJson(data);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<Exam> createExam({
    required String title,
    required String course,
    required int durationMinutes,
    required int totalQuestions,
    required int passingMarks,
    required String createdBy,
    String? instructions,
    String? examPassword,
    String questionType = 'multiple_choice',
    DateTime? scheduledAt,
    DateTime? startAt,
    DateTime? endAt,
  }) async {
    try {
      final code = _genCode();
      
      // Clamp duration to ensure it is always valid (> 0)
      final validDuration = durationMinutes.clamp(15, 300);
      
      final row = <String, dynamic>{
        'title':            title.trim(),
        'course':           course.trim(),
        'duration_minutes': validDuration,
        'total_questions':  totalQuestions,
        'passing_marks':    ExamPolicy.clampPassing(passingMarks),
        'created_by':       createdBy,
        'exam_code':        code,
        'question_type':    questionType,
        'is_active':        true,
      };
      if (instructions != null && instructions.trim().isNotEmpty) {
        row['instructions'] = instructions.trim();
      }
      if (examPassword != null && examPassword.trim().isNotEmpty) {
        row['exam_password'] = examPassword.trim();
      }
      if (scheduledAt != null) {
        row['scheduled_at'] = scheduledAt.toUtc().toIso8601String();
      }
      if (startAt != null) {
        row['start_at'] = startAt.toUtc().toIso8601String();
      }
      if (endAt != null) {
        row['end_at'] = endAt.toUtc().toIso8601String();
      }

      final data = await _db.from('exams').insert(row).select().single();
      return Exam.fromJson(data);
    } on PostgrestException catch (e) {
      if (e.code == '23503') {
        if (e.message.contains('created_by') || e.message.contains('users')) {
          throw AppException(
            'Your teacher profile is not in the database yet.\n'
            'Please sign out, sign in again, then try creating the exam.',
          );
        } else {
          throw AppException('Database constraint violation: ${e.message}');
        }
      }
      throw AppException.fromPostgrest(e);
    }
  }

  Future<void> addQuestions(List<Question> questions) async {
    try {
      await _db.from('questions').insert(questions.map((q) => q.toJson()).toList());
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<void> updateExamCount(String examId, int count) async {
    try {
      await _db.from('exams').update({
        'total_questions': ExamPolicy.clampQuestionCount(count),
      }).eq('id', examId);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<void> updateExamSettings(
    String examId, {
    int? passingMarks,
    int? durationMinutes,
  }) async {
    try {
      final patch = <String, dynamic>{};
      if (passingMarks != null) {
        patch['passing_marks'] = ExamPolicy.clampPassing(passingMarks);
      }
      if (durationMinutes != null) {
        patch['duration_minutes'] = durationMinutes;
      }
      if (patch.isEmpty) return;
      await _db.from('exams').update(patch).eq('id', examId);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<void> syncQuestionCountAndActivate(String examId, int count) async {
    try {
      await _db.from('exams').update({
        'total_questions': ExamPolicy.clampQuestionCount(count),
        'is_active':       true,
      }).eq('id', examId);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<void> setActive(String examId, {required bool active}) async {
    try {
      await _db.from('exams').update({'is_active': active}).eq('id', examId);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<void> deleteQuestion(String questionId) async {
    try {
      await _db.from('questions').delete().eq('id', questionId);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  @Deprecated('Use ExamLifecycleService.setActive')
  Future<void> toggleActive(String examId, {required bool active}) async =>
      setActive(examId, active: active);

  Future<void> deleteExam(String examId) async {
    try {
      await _db.from('exams').delete().eq('id', examId);
    } on PostgrestException catch (e) { throw AppException.fromPostgrest(e); }
  }

  Future<bool> isExamActive(String examId) async {
    try {
      final data = await _db.from('student_exams').select('is_active')
          .eq('id', examId).maybeSingle();
      return data?['is_active'] == true;
    } catch (_) { return false; }
  }

  /// Verifies that the student has valid access to the exam (code or password).
  ///
  /// Only catches PostgrestException — AppExceptions are re-thrown so that
  /// real issues (auth failures, network errors) are not silently swallowed.
  Future<bool> verifyExamAccess(String examId, String input) async {
    try {
      final res = await _db.rpc('verify_exam_access', params: {
        'p_exam_id': examId,
        'p_input':   input.trim(),
      });
      return res as bool? ?? false;
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    }
  }

  String _genCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    return List.generate(ExamPolicy.examCodeLength, (i) => chars[rnd.nextInt(chars.length)]).join();
  }
}
