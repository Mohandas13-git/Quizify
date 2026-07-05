import 'package:flutter_test/flutter_test.dart';
import 'package:quizify/models/app_models.dart';

void main() {
  group('Auth Module - Exhaustive Testing', () {
    test('Role Detection: Standard Student (name.branchYY@domain)', () {
      expect(detectRoleFromEmail('rahul.cs21@bmsce.ac.in'), UserRole.student);
    });

    test('Role Detection: Standard Teacher (name.branch@domain)', () {
      expect(detectRoleFromEmail('dr.sudha.ec@bmsce.ac.in'), UserRole.teacher);
    });

    test('Role Detection: Mixed Casing and Spaces', () {
      expect(detectRoleFromEmail('  STUDENT.is22@BMSCE.ac.in  '), UserRole.student);
      expect(detectRoleFromEmail('TEACHER.PHYSICS@bmsce.ac.in'), UserRole.teacher);
    });

    test('Role Detection: Boundary Case (name ending in digits but not 2)', () {
      expect(detectRoleFromEmail('admin1@bmsce.ac.in'), UserRole.teacher);
      expect(detectRoleFromEmail('test123@bmsce.ac.in'), UserRole.teacher);
    });

    test('User Model: USN mapping for Students vs Teachers', () {
      const student = AppUser(id: '1', fullName: 'S', email: 's@b', role: UserRole.student, usn: '1BM21');
      const teacher = AppUser(id: '2', fullName: 'T', email: 't@b', role: UserRole.teacher);
      
      expect(student.toJson().containsKey('usn'), isTrue);
      expect(teacher.toJson().containsKey('usn'), isFalse);
    });
  });
}
