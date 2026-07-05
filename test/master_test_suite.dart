import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:quizify/config/passing_threshold.dart';
import 'package:quizify/models/app_models.dart';
import 'package:quizify/services/app_exceptions.dart';
import 'package:quizify/services/pending_registration_store.dart';
import 'package:quizify/widgets/glow_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ===========================================================================
  // MODULE 1: AUTH & ROLE DETECTION
  // ===========================================================================
  group('Auth Module', () {
    test('Should detect Student role (ends with exactly 2 digits)', () {
      expect(detectRoleFromEmail('rahul.cs21@bmsce.ac.in'), UserRole.student);
      expect(detectRoleFromEmail('test.is99@bmsce.ac.in'),  UserRole.student);
    });

    test('Should detect Teacher role (no trailing 2 digits)', () {
      expect(detectRoleFromEmail('prof.smith@bmsce.ac.in'), UserRole.teacher);
      expect(detectRoleFromEmail('admin123@bmsce.ac.in'),   UserRole.teacher); // 3 digits != student
      expect(detectRoleFromEmail('user1@bmsce.ac.in'),     UserRole.teacher); // 1 digit != student
    });

    test('Should handle email casing and whitespace', () {
      expect(detectRoleFromEmail('  STUDENT.cs22@BMSCE.ac.in  '), UserRole.student);
    });
  });

  // ===========================================================================
  // MODULE 2: EXAM GRADING & CALCULATION
  // ===========================================================================
  group('Exam Module', () {
    

    test('Academic Grade Assignment Logic', () {
      expect(_getGrade(95), 'O');
      expect(_getGrade(85), 'A+');
      expect(_getGrade(75), 'A');
      expect(_getGrade(65), 'B+');
      expect(_getGrade(55), 'B');
      expect(_getGrade(45), 'C');
      expect(_getGrade(35), 'F');
    });

    test('Pass/Fail uses exam passing_marks', () {
      final pass = _mockResult(40, passing: 40);
      final fail = _mockResult(39, passing: 40);
      expect(pass.passed, isTrue);
      expect(fail.passed, isFalse);
    });

    test('Time Formatting (MM:SS)', () {
      final res = _mockResult(100, seconds: 65);
      expect(res.formattedTime, '01:05');
    });
  });

  // ===========================================================================
  // MODULE 3: ERROR HANDLING & MAPPING
  // ===========================================================================
  group('Error Handling Module', () {
    test('Auth Error: Invalid Credentials mapping', () {
      final ex = AppException.fromAuth(const AuthException('Invalid login credentials'));
      expect(ex.message, contains('Incorrect email or password'));
    });

    test('Database Error: Missing Table mapping', () {
      final ex = AppException.fromPostgrest(const PostgrestException(message: 'No table', code: '42P01'));
      expect(ex.message, contains('supabase_schema.sql'));
    });

    test('Storage Error: Bucket Not Found mapping', () {
      final ex = AppException.fromStorage(const StorageException('404 Not Found'));
      expect(ex.message, contains('bucket "question_images" not found'));
    });
  });

  // ===========================================================================
  // MODULE 4: DATA INTEGRITY (JSON)
  // ===========================================================================
  group('Data Module', () {
    test('AppUser JSON Serialization consistency', () {
      const user = AppUser(id: '1', fullName: 'John ', email: 'j@b.in', role: UserRole.teacher, course: 'CSE');
      final json = user.toJson();
      final recovered = AppUser.fromJson(json);
      expect(recovered.fullName, 'John'); // trimmed
      expect(recovered.role, UserRole.teacher);
    });

    test('Exam JSON should handle null optional fields', () {
      final exam = Exam.fromJson({
        'id': 'e1', 'title': 'T', 'course': 'C', 'duration_minutes': 30,
        'total_questions': 10, 'passing_marks': 5, 'exam_code': 'ABC', 'created_by': 'u1'
      });
      expect(exam.instructions, isNull);
      expect(exam.isActive, isFalse);
    });
  });

  // ===========================================================================
  // MODULE 5: LOCAL STORAGE (Persistence)
  // ===========================================================================
  group('Storage Module', () {
    setUp(() async => SharedPreferences.setMockInitialValues({}));

    test('PendingRegistrationStore: Save, Load, and Clear', () async {
      await PendingRegistrationStore.save(email: 's@b.in', fullName: 'S', role: 'student', usn: 'USN1');
      var data = await PendingRegistrationStore.load();
      expect(data?['usn'], 'USN1');

      await PendingRegistrationStore.clear();
      data = await PendingRegistrationStore.load();
      expect(data, isNull);
    });

    test('Store: Explicit Clear on new Save (Security Hardening)', () async {
      await PendingRegistrationStore.save(email: 's1@b.in', fullName: 'S1', role: 'student', usn: 'USN1');
      await PendingRegistrationStore.save(email: 't2@b.in', fullName: 'T2', role: 'teacher'); // no USN
      
      final data = await PendingRegistrationStore.load();
      expect(data?['email'], 't2@b.in');
      expect(data?['usn'], isNull); // Verified USN1 was cleared
    });
  });

  // ===========================================================================
  // MODULE 6: UI COMPONENTS (Widgets)
  // ===========================================================================
  group('UI Component Module', () {
    testWidgets('GlowButton: Display and Loading state', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GlowButton(label: 'Test', isLoading: true))));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GlowButton(label: 'Test', isLoading: false))));
      expect(find.text('Test'), findsOneWidget);
    });

    testWidgets('GlowInput: Text entry validation', (tester) async {
      final ctrl = TextEditingController();
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: GlowInput(hint: 'H', controller: ctrl))));
      await tester.enterText(find.byType(TextField), 'Hello');
      expect(ctrl.text, 'Hello');
    });
  });
}

// Helpers
String _getGrade(int score) => _mockResult(score).grade;
ExamResult _mockResult(int score, {int seconds = 60, int? passing}) => ExamResult(
  id: '1', examId: 'e1', userId: 'u1', examTitle: 'T', totalQuestions: 100,
  correctAnswers: score, wrongAnswers: 100 - score, score: score,
  accuracy: score.toDouble(), timeTakenSeconds: seconds, submittedAt: DateTime.now(),
  passingMarks: passing ?? PassingThreshold.defaultPassingMarks,
);
