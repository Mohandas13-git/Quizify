// lib/services/app_state.dart
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import 'app_exceptions.dart';
import 'integrity_service.dart';
import 'network_security_service.dart';
import 'pending_registration_store.dart';

import 'auth_service.dart';
import 'exam_service.dart';
import 'exam_lifecycle_service.dart';
import 'result_service.dart';
import 'session_service.dart';
import 'notification_service.dart';

import 'package:get_it/get_it.dart';

enum AppStatus { initial, loading, authenticated, unauthenticated, error }

class AppState extends ChangeNotifier {
  // Services injected via get_it (cached references)
  final AuthService            auth                = GetIt.I<AuthService>();
  final ExamService            examService         = GetIt.I<ExamService>();
  final ExamLifecycleService   examLifecycle       = GetIt.I<ExamLifecycleService>();
  final ResultService          resultService       = GetIt.I<ResultService>();
  final SessionService         sessionService      = GetIt.I<SessionService>();
  final NotificationService    notificationService = GetIt.I<NotificationService>();
  final IntegrityService       integrity           = GetIt.I<IntegrityService>();
  final NetworkSecurityService network             = GetIt.I<NetworkSecurityService>();



  // State
  AppStatus _status = AppStatus.initial;
  AppUser?  _user;
  String?   _error;

  AppStatus get status          => _status;
  AppUser?  get currentUser     => _user;
  String?   get errorMessage    => _error;
  bool      get isLoading       => _status == AppStatus.loading;
  bool      get isAuthenticated => _status == AppStatus.authenticated && _user != null;
  bool      get isTeacher       => _user?.role == UserRole.teacher;
  bool      get isStudent       => _user?.role == UserRole.student;

  // ── Called on app launch ───────────────────────────────────────────────────
  Future<void> initialize() async {
    _setStatus(AppStatus.loading);
    try {
      // 🚨 SECURITY Phase 3: Hardware & Network Integrity
      await integrity.performFullIntegrityCheck();
      await network.verifyNetworkIntegrity();

      final user = await auth.restoreSession();
      if (user != null) {
        _user = user;
        _setStatus(AppStatus.authenticated);
      } else {
        _setStatus(AppStatus.unauthenticated);
      }
    } on SecurityException catch (e) {
      _setError(e.message);
    } catch (e) {
      // Log the error but show a user-friendly message
      _setError('Failed to initialize app: ${e.toString().split(':').last}');
      _setStatus(AppStatus.unauthenticated); // allow retry
    }
  }

  // ── Sign In ────────────────────────────────────────────────────────────────
  Future<bool> signIn({
    required String emailOrUsn,
    required String password,
  }) async {
    _setLoading();
    try {
      _user = await auth.signIn(emailOrUsn: emailOrUsn, password: password);
      _setStatus(AppStatus.authenticated);
      return true;
    } on AppException catch (e) {
      _setAuthError(e.message);
      return false;
    } catch (e) {
      _setAuthError('Unexpected error: $e');
      return false;
    }
  }

  // ── Sign Up ────────────────────────────────────────────────────────────────
  // NOTE: signUp only triggers the OTP email. It does NOT create a profile row
  // in public.users. Profile creation only happens in verifyOtp() after the
  // user enters the correct OTP code.
  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? usn,
    String? course,
    String? semester,
    String? section,
    String? phone,
  }) async {
    _setLoading();
    try {
      // We call auth.signUp ONLY to trigger the OTP email.
      // We intentionally do NOT set _user here.
      await auth.signUp(
        email: email, password: password, fullName: fullName, role: role,
        usn: usn, course: course, semester: semester,
        section: section, phone: phone,
      );
      // Save registration details locally so the user can resume OTP
      // verification even if they close the app before entering the code.
      await PendingRegistrationStore.save(
        email:    email.trim().toLowerCase(),
        fullName: fullName,
        role:     role == UserRole.teacher ? 'teacher' : 'student',
        usn:      usn,
        course:   course,
        semester: semester,
        section:  section,
        phone:    phone,
      );
      // Stay unauthenticated — OTP confirmation required
      _setStatus(AppStatus.unauthenticated);
      return true;
    } on AppException catch (e) {
      _setAuthError(e.message);
      return false;
    } catch (e) {
      _setAuthError('Registration failed: $e');
      return false;
    }
  }

  // ── Verify OTP ─────────────────────────────────────────────────────────────
  Future<bool> verifyOtp({
    required String email,
    required String token,
    String? fullName,
    UserRole? role,
    String? usn,
    String? course,
    String? semester,
    String? section,
    String? phone,
  }) async {
    _setLoading();
    try {
      final res = await auth.verifyOtp(email: email, token: token);
      if (res.session == null && res.user == null) {
        _setAuthError('Verification failed. No session established.');
        return false;
      }

      // Resolve profile data: prefer what was passed in, then fall back to
      // whatever was saved locally when the user first registered.
      String?   resolvedFullName = fullName;
      UserRole? resolvedRole     = role;
      String?   resolvedUsn      = usn;
      String?   resolvedCourse   = course;
      String?   resolvedSemester = semester;
      String?   resolvedSection  = section;
      String?   resolvedPhone    = phone;

      if (resolvedFullName == null || resolvedRole == null) {
        final saved = await PendingRegistrationStore.load();
        if (saved != null && saved['email'] == email) {
          resolvedFullName = saved['fullName'];
          resolvedRole     = saved['role'] == 'teacher' ? UserRole.teacher : UserRole.student;
          resolvedUsn      = saved['usn'];
          resolvedCourse   = saved['course'];
          resolvedSemester = saved['semester'];
          resolvedSection  = saved['section'];
          resolvedPhone    = saved['phone'];
        }
      }

      // 🚨 CRITICAL: If we still don't have basic profile info, we can't create the user row.
      if (resolvedFullName == null || resolvedRole == null) {
        throw AppException('Verification succeeded, but registration data is missing. Please register again.');
      }

      // Create the profile row NOW — only reached if OTP was correct.
      if (res.user != null) {
        await auth.createProfile(
          userId:   res.user!.id,
          email:    email,
          fullName: resolvedFullName,
          role:     resolvedRole,
          usn:      resolvedUsn,
          course:   resolvedCourse,
          semester: resolvedSemester,
          section:  resolvedSection,
          phone:    resolvedPhone,
        );
        // Clear the locally saved registration data now that profile is created.
        await PendingRegistrationStore.clear();
      }

      final user = await auth.restoreSession();
      if (user != null) {
        _user = user;
        _setStatus(AppStatus.authenticated);
        return true;
      }
      _setAuthError('Verified but profile not found. Try signing in.');
      return false;
    } on AppException catch (e) {
      await auth.signOut();
      _setAuthError(e.message);
      return false;
    } catch (e) {
      await auth.signOut();
      _setAuthError('Verification error: $e');
      return false;
    }
  }

  // ── Sign Out ───────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    await auth.signOut();
    _user = null;
    _setStatus(AppStatus.unauthenticated);
  }

  // ── Update Profile ─────────────────────────────────────────────────────────
  Future<bool> updateProfile(AppUser updated) async {
    _setLoading();
    try {
      _user = await auth.updateProfile(updated);
      _setStatus(AppStatus.authenticated);
      return true;
    } on AppException catch (e) {
      _setAuthError(e.message);
      return false;
    }
  }

  // ── Password Reset ─────────────────────────────────────────────────────────
  Future<bool> sendPasswordReset(String email) async {
    _setLoading();
    try {
      await auth.sendPasswordReset(email);
      _setStatus(AppStatus.unauthenticated);
      return true;
    } on AppException catch (e) {
      _setAuthError(e.message);
      return false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Used by Google/OAuth sign-in to set user directly after external auth.
  void setUserDirectly(AppUser user) {
    _user = user;
    _setStatus(AppStatus.authenticated);
  }

  void _setStatus(AppStatus s) { _status = s; _error = null; notifyListeners(); }
  void _setLoading()            { _status = AppStatus.loading; _error = null; notifyListeners(); }
  void _setError(String msg)    { _status = AppStatus.error; _error = msg; notifyListeners(); }
  void _setAuthError(String msg) {
    _status = AppStatus.unauthenticated;
    _error = msg;
    notifyListeners();
  }
}
