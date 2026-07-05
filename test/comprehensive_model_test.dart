// test/comprehensive_model_test.dart
// Round-trip serialization tests for all data models.
import 'package:flutter_test/flutter_test.dart';
import 'package:quizify/models/app_models.dart';

void main() {
  group('AppUser round-trip', () {
    test('full fields survive fromJson → toJson → fromJson', () {
      final json = {
        'id': 'u-001',
        'full_name': 'Alice Johnson',
        'email': 'alice@bmsce.ac.in',
        'usn': '1BM22CS001',
        'role': 'student',
        'course': 'CSE',
        'semester': '6',
        'section': 'A',
        'phone': '9876543210',
        'avatar_url': 'https://example.com/avatar.jpg',
      };

      final user = AppUser.fromJson(json);
      final roundTripped = AppUser.fromJson(user.toJson());

      expect(roundTripped.id, user.id);
      expect(roundTripped.fullName, user.fullName);
      expect(roundTripped.email, user.email);
      expect(roundTripped.usn, user.usn);
      expect(roundTripped.role, user.role);
      expect(roundTripped.course, user.course);
      expect(roundTripped.semester, user.semester);
      expect(roundTripped.section, user.section);
      expect(roundTripped.phone, user.phone);
      expect(roundTripped.avatarUrl, user.avatarUrl);
    });

    test('teacher role survives round-trip', () {
      final json = {
        'id': 'u-002',
        'full_name': 'Prof. Smith',
        'email': 'smith@bmsce.ac.in',
        'role': 'teacher',
      };

      final user = AppUser.fromJson(json);
      expect(user.role, UserRole.teacher);

      final roundTripped = AppUser.fromJson(user.toJson());
      expect(roundTripped.role, UserRole.teacher);
    });

    test('null optional fields survive round-trip', () {
      final json = {
        'id': 'u-003',
        'full_name': 'Bob',
        'email': 'bob@bmsce.ac.in',
        'role': 'student',
      };

      final user = AppUser.fromJson(json);
      final rt = AppUser.fromJson(user.toJson());

      expect(rt.usn, isNull);
      expect(rt.course, isNull);
      expect(rt.semester, isNull);
      expect(rt.section, isNull);
      expect(rt.phone, isNull);
      expect(rt.avatarUrl, isNull);
    });
  });

  group('Exam round-trip', () {
    test('full fields survive fromJson → toJson → fromJson', () {
      final json = {
        'id': 'e-001',
        'title': 'Midterm CSE',
        'course': 'CSE',
        'duration_minutes': 60,
        'total_questions': 25,
        'passing_marks': 40,
        'instructions': 'No phones allowed',
        'exam_code': 'ABCD1234',
        'exam_password': 'secret123',
        'created_by': 'u-002',
        'scheduled_at': '2026-07-01T10:00:00.000Z',
        'is_active': true,
        'question_type': 'mcq',
        'created_at': '2026-06-01T08:00:00.000Z',
        'start_at': '2026-07-01T10:00:00.000Z',
        'end_at': '2026-07-01T11:00:00.000Z',
        'has_password': true,
      };

      final exam = Exam.fromJson(json);
      final rt = Exam.fromJson(exam.toJson());

      expect(rt.id, exam.id);
      expect(rt.title, exam.title);
      expect(rt.course, exam.course);
      expect(rt.durationMinutes, exam.durationMinutes);
      expect(rt.totalQuestions, exam.totalQuestions);
      expect(rt.passingMarks, exam.passingMarks);
      expect(rt.instructions, exam.instructions);
      expect(rt.examCode, exam.examCode);
      expect(rt.examPassword, exam.examPassword);
      expect(rt.createdBy, exam.createdBy);
      expect(rt.isActive, exam.isActive);
      expect(rt.questionType, exam.questionType);
      expect(rt.hasPassword, exam.hasPassword);
      expect(rt.startAt, exam.startAt);
      expect(rt.endAt, exam.endAt);
    });

    test('defaults are applied for missing fields', () {
      final json = {
        'id': 'e-002',
        'title': 'Quiz',
        'course': 'ISE',
        'created_by': 'u-002',
      };

      final exam = Exam.fromJson(json);
      expect(exam.durationMinutes, 60); // default
      expect(exam.totalQuestions, 20); // default
      expect(exam.isActive, false);
      expect(exam.questionType, 'mcq');
      expect(exam.examCode, '');
      expect(exam.hasPassword, false);
    });
  });

  group('Question round-trip', () {
    test('full fields survive fromJson → toJson → fromJson', () {
      final json = {
        'id': 'q-001',
        'exam_id': 'e-001',
        'question_text': 'What is Flutter?',
        'options': ['Framework', 'Language', 'IDE', 'OS'],
        'correct_option': 0,
        'correct_answer': 'Framework',
        'image_url': 'https://example.com/img.png',
        'type': 'mcq',
        'marks': 2,
        'order_index': 5,
      };

      final q = Question.fromJson(json);
      final rt = Question.fromJson(q.toJson());

      expect(rt.id, q.id);
      expect(rt.examId, q.examId);
      expect(rt.questionText, q.questionText);
      expect(rt.options, q.options);
      expect(rt.correctOption, q.correctOption);
      expect(rt.correctAnswer, q.correctAnswer);
      expect(rt.imageUrl, q.imageUrl);
      expect(rt.type, q.type);
      expect(rt.marks, q.marks);
      expect(rt.orderIndex, q.orderIndex);
    });

    test('null correctAnswer survives round-trip', () {
      final json = {
        'id': 'q-002',
        'exam_id': 'e-001',
        'question_text': 'Pick one',
        'options': ['A', 'B'],
        'correct_option': 1,
      };

      final q = Question.fromJson(json);
      final rt = Question.fromJson(q.toJson());

      expect(rt.correctAnswer, isNull);
      // imageUrl round-trips as null → null in toJson since it's always included
      expect(rt.imageUrl, isNull);
    });
  });

  group('ExamSession fromJson', () {
    test('all fields are parsed correctly', () {
      final json = {
        'id': 's-001',
        'exam_id': 'e-001',
        'user_id': 'u-001',
        'started_at': '2026-07-01T10:00:00.000Z',
        'tab_switch_count': 1,
        'is_completed': false,
        'answers': [
          {'question_id': 'q-001', 'selected_option': 2}
        ],
        'server_now': '2026-07-01T10:05:00.000Z',
      };

      final session = ExamSession.fromJson(json);

      expect(session.id, 's-001');
      expect(session.examId, 'e-001');
      expect(session.userId, 'u-001');
      expect(session.tabSwitchCount, 1);
      expect(session.isCompleted, false);
      expect(session.answers.length, 1);
      expect(session.answers[0]['question_id'], 'q-001');
      expect(session.serverNow, isNotNull);
    });

    test('defaults work for optional/missing fields', () {
      final json = {
        'id': 's-002',
        'exam_id': 'e-001',
        'user_id': 'u-001',
        'started_at': '2026-07-01T10:00:00.000Z',
        'answers': null,
      };

      final session = ExamSession.fromJson(json);

      expect(session.tabSwitchCount, 0);
      expect(session.isCompleted, false);
      expect(session.answers, isEmpty);
      expect(session.serverNow, isNull);
    });
  });

  group('StudentAnswer fromJson', () {
    test('all fields are parsed correctly', () {
      final json = {
        'id': 'sa-001',
        'result_id': 'r-001',
        'question_id': 'q-001',
        'selected_option': 2,
        'selected_answer': 'Option C',
        'is_correct': true,
      };

      final answer = StudentAnswer.fromJson(json);

      expect(answer.id, 'sa-001');
      expect(answer.resultId, 'r-001');
      expect(answer.questionId, 'q-001');
      expect(answer.selectedOption, 2);
      expect(answer.selectedAnswer, 'Option C');
      expect(answer.isCorrect, true);
    });

    test('null selectedOption is handled', () {
      final json = {
        'id': 'sa-002',
        'result_id': 'r-001',
        'question_id': 'q-002',
        'selected_option': null,
        'is_correct': false,
      };

      final answer = StudentAnswer.fromJson(json);
      expect(answer.selectedOption, isNull);
      expect(answer.selectedAnswer, isNull);
    });
  });

  group('ExamResult fromJson', () {
    test('all fields are parsed correctly', () {
      final json = {
        'id': 'r-001',
        'exam_id': 'e-001',
        'user_id': 'u-001',
        'exam_title': 'Midterm CSE',
        'total_questions': 25,
        'correct_answers': 20,
        'wrong_answers': 3,
        'skipped_answers': 2,
        'score': 80,
        'accuracy': 86.96,
        'time_taken_seconds': 3000,
        'submitted_at': '2026-07-01T11:00:00.000Z',
        'user_name': 'Alice',
        'usn': '1BM22CS001',
        'passing_marks': 40,
      };

      final result = ExamResult.fromJson(json);

      expect(result.id, 'r-001');
      expect(result.examId, 'e-001');
      expect(result.userId, 'u-001');
      expect(result.examTitle, 'Midterm CSE');
      expect(result.totalQuestions, 25);
      expect(result.correctAnswers, 20);
      expect(result.wrongAnswers, 3);
      expect(result.skippedAnswers, 2);
      expect(result.score, 80);
      expect(result.accuracy, 86.96);
      expect(result.timeTakenSeconds, 3000);
      expect(result.userName, 'Alice');
      expect(result.usn, '1BM22CS001');
      expect(result.passed, true); // 80 >= 40
    });

    test('computed fields work correctly', () {
      final json = {
        'id': 'r-002',
        'exam_id': 'e-001',
        'user_id': 'u-002',
        'exam_title': 'Quiz',
        'total_questions': 10,
        'correct_answers': 3,
        'wrong_answers': 7,
        'score': 30,
        'accuracy': 30.0,
        'time_taken_seconds': 600,
        'submitted_at': '2026-07-01T11:00:00.000Z',
        'passing_marks': 40,
      };

      final result = ExamResult.fromJson(json);
      expect(result.passed, false); // 30 < 40
      expect(result.scorePercent, 30.0);
      expect(result.formattedTime, isNotNull);
    });
  });

  group('AppNotification fromJson', () {
    test('all fields are parsed correctly', () {
      final json = {
        'id': 'n-001',
        'user_id': 'u-001',
        'title': 'New Result',
        'body': 'Your results are ready.',
        'type': 'result',
        'is_read': false,
        'created_at': '2026-07-01T12:00:00.000Z',
        'metadata': {'exam_id': 'e-001'},
      };

      final notif = AppNotification.fromJson(json);

      expect(notif.id, 'n-001');
      expect(notif.userId, 'u-001');
      expect(notif.title, 'New Result');
      expect(notif.body, 'Your results are ready.');
      expect(notif.type, 'result');
      expect(notif.isRead, false);
      expect(notif.metadata?['exam_id'], 'e-001');
    });

    test('defaults work for optional fields', () {
      final json = {
        'id': 'n-002',
        'user_id': 'u-001',
        'title': 'System',
        'body': 'Hello',
        'created_at': '2026-07-01T12:00:00.000Z',
      };

      final notif = AppNotification.fromJson(json);
      expect(notif.type, 'system'); // default
      expect(notif.isRead, false); // default
      expect(notif.metadata, isNull);
    });
  });

  group('detectRoleFromEmail', () {
    test('detects student from email pattern', () {
      expect(detectRoleFromEmail('alice.cs22@bmsce.ac.in'), UserRole.student);
    });

    test('detects teacher from email without trailing digits', () {
      expect(detectRoleFromEmail('smith.cse@bmsce.ac.in'), UserRole.teacher);
    });

    test('returns null for non-college email', () {
      expect(detectRoleFromEmail('alice@gmail.com'), isNull);
    });
  });
}
