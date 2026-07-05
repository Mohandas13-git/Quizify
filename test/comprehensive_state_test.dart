import 'package:flutter_test/flutter_test.dart';
import 'package:quizify/models/app_models.dart';

void main() {
  group('Data Module - Integrity Tests', () {
    test('JSON: Ensure no data loss during double-conversion', () {
      const original = AppUser(
        id: 'u1', fullName: 'John', email: 'j@b.in', role: UserRole.teacher,
        course: 'Physics', semester: '8', phone: '12345'
      );
      
      final json = original.toJson();
      final recovered = AppUser.fromJson(json);
      
      expect(recovered.fullName, original.fullName);
      expect(recovered.course, original.course);
      expect(recovered.semester, original.semester);
      expect(recovered.phone, original.phone);
    });

    test('Exam Model: Handling null dates in JSON', () {
      final json = {
        'id': 'e1', 'title': 'T', 'course': 'C', 
        'duration_minutes': 30, 'total_questions': 10, 
        'passing_marks': 5, 'exam_code': 'ABC', 'created_by': 'u1'
      };
      final exam = Exam.fromJson(json);
      expect(exam.scheduledAt, isNull);
      expect(exam.startAt, isNull);
    });
  });
}
