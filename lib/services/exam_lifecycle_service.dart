import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_client.dart';
import 'app_exceptions.dart';
import 'exam_service.dart';


/// Single path for activating/deactivating exams (always syncs question count).
class ExamLifecycleService {
  final ExamService _exams;

  ExamLifecycleService(this._exams);

  Future<int> countQuestions(String examId) async {
    try {
      final rows = await db.from('questions').select('id').eq('exam_id', examId);
      return (rows as List).length;
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    }
  }

  Future<void> activateExam(String examId) async {
    final n = await countQuestions(examId);
    if (n == 0) {
      throw AppException('Add at least one question before activating the exam.');
    }

    // Sync the exam's total_questions to match what was actually added
    // This allows teachers to go live even if they added fewer questions than originally planned.
    await _exams.syncQuestionCountAndActivate(examId, n);
  }

  Future<void> deactivateExam(String examId) async {
    await _exams.setActive(examId, active: false);
  }

  Future<void> setActive(String examId, {required bool active}) async {
    if (active) {
      await activateExam(examId);
    } else {
      await deactivateExam(examId);
    }
  }
}
