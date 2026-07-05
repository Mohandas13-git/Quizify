// lib/services/pending_registration_store.dart
//
// Saves registration details locally so that if a user closes the app before
// completing OTP verification, they can resume from the OTP screen without
// having to fill the entire registration form again.
//
// Data is cleared once OTP is successfully verified and profile is created.
// ─────────────────────────────────────────────────────────────────────────────
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PendingRegistrationStore {
  static const _kData = 'pending_registration_data';

  /// Saves pending registration data to local storage.
  static Future<void> save({
    required String email,
    required String fullName,
    required String role,
    String? usn,
    String? course,
    String? semester,
    String? section,
    String? phone,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    
    final data = json.encode({
      'email': email,
      'fullName': fullName,
      'role': role,
      'usn': usn,
      'course': course,
      'semester': semester,
      'section': section,
      'phone': phone,
    });
    await prefs.setString(_kData, data);
  }

  /// Returns pending registration data, or null if none exists.
  static Future<Map<String, dynamic>?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final dataStr = prefs.getString(_kData);
    if (dataStr == null) return null;
    try {
      return json.decode(dataStr) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Checks if there is a pending (unverified) registration.
  static Future<bool> hasPending() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_kData);
  }

  /// Clears all pending registration data after successful verification.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kData);
  }
}
