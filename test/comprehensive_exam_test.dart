import 'package:flutter_test/flutter_test.dart';
import 'package:quizify/config/passing_threshold.dart';
import 'package:quizify/models/app_models.dart';

void main() {
  group('Exam Module - Exhaustive Grading & Logic', () {
    

    test('Grading: O Grade (Outstanding) >= 90%', () {
      final res = _mockResult(90);
      expect(res.grade, 'O');
    });

    test('Grading: F Grade (Fail) < 40%', () {
      final res = _mockResult(39);
      expect(res.grade, 'F');
      expect(res.passed, isFalse);
    });

    test('Grading: Dynamic Passing Threshold (Pass at 30% if set)', () {
      final res = _mockResult(35, passing: 30);
      expect(res.passed, isTrue);
      expect(res.grade, 'C'); // Grade 'C' starts at passingMarks
    });

    test('Grading: Dynamic Passing Threshold (Fail at 45% if set)', () {
      final res = _mockResult(40, passing: 45);
      expect(res.passed, isFalse);
      expect(res.grade, 'F');
    });

    test('Time Formatting: Under 1 minute', () {
      final res = _mockResult(100, seconds: 45);
      expect(res.formattedTime, '00:45');
    });

    test('Time Formatting: Over 1 hour', () {
      final res = _mockResult(100, seconds: 3665); // 1h 1m 5s
      expect(res.formattedTime, '61:05');
    });

    test('Question Model: MCQ vs Short Answer Type safety', () {
      const q = Question(
        id: '1', examId: 'e1', questionText: 'T', options: [], 
        correctOption: 0, type: 'short_answer', correctAnswer: 'Earth'
      );
      expect(q.type, 'short_answer');
      expect(q.correctAnswer, 'Earth');
    });
  });
}

ExamResult _mockResult(int score, {int seconds = 60, int? passing}) {
  final threshold = passing ?? PassingThreshold.defaultPassingMarks;
  return ExamResult(
    id: '1', examId: 'e1', userId: 'u1', examTitle: 'T',
    totalQuestions: 100, correctAnswers: score, wrongAnswers: 100-score,
    score: score, accuracy: score.toDouble(), 
    timeTakenSeconds: seconds, submittedAt: DateTime.now(),
    passingMarks: threshold,
  );
}
