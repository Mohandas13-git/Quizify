import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quizify/services/pending_registration_store.dart';


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Storage Module - PendingRegistrationStore Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
    });

    test('Should save and retrieve pending metadata correctly', () async {
      await PendingRegistrationStore.save(
        email: 'test@bmsce.ac.in',
        fullName: 'John Doe',
        role: 'student',
        usn: '1BM21CS001',
      );
      
      final retrieved = await PendingRegistrationStore.load();
      expect(retrieved?['email'], 'test@bmsce.ac.in');
      expect(retrieved?['usn'], '1BM21CS001');
    });

    test('Clear() should remove all keys', () async {
      await PendingRegistrationStore.save(
        email: 'test@bmsce.ac.in',
        fullName: 'John Doe',
        role: 'student'
      );
      await PendingRegistrationStore.clear();
      
      final retrieved = await PendingRegistrationStore.load();
      expect(retrieved, isNull);
    });

    test('Saving new data should explicitly clear old data (Persistence Hardening)', () async {
      // 1. Save student 1
      await PendingRegistrationStore.save(
        email: 's1@b.in',
        fullName: 'S1',
        role: 'student',
        usn: 'USN1',
      );
      
      // 2. Save teacher (who has no USN)
      await PendingRegistrationStore.save(
        email: 't2@b.in',
        fullName: 'T2',
        role: 'teacher',
      );
      
      final retrieved = await PendingRegistrationStore.load();
      expect(retrieved?['email'], 't2@b.in');
      expect(retrieved?['usn'], isNull, reason: 'Old USN should have been cleared');
    });
  });
}
