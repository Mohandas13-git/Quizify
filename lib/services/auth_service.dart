import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_client.dart';
import '../config/env.dart';
import '../models/app_models.dart';
import 'app_exceptions.dart';
import 'profile_cache.dart';



class AuthService {
  User?             get currentAuthUser => db.auth.currentUser;
  bool              get isLoggedIn      => currentAuthUser != null;
  bool              get hasSession      => db.auth.currentSession != null;
  Stream<AuthState> get authChanges     => db.auth.onAuthStateChange;

  Future<AppUser?> restoreSession() async {
    final session = db.auth.currentSession;
    if (session == null) return null;
    
    // Do NOT manually call refreshSession() here. Supabase SDK handles it automatically.
    // Calling it manually can cause a race condition that invalidates the session.

    final authUser = db.auth.currentUser;
    if (authUser == null) return null;

    if (authUser.emailConfirmedAt == null) {
      // Proactively destroy ghost session so it doesn't block future login attempts.
      await db.auth.signOut();
      return null;
    }

    try {
      final profile = await _fetchProfile(authUser.id);
      if (profile != null) return profile;
    } catch (_) {
      final cached = await ProfileCache.load();
      if (cached != null && cached.id == authUser.id) return cached;
    }

    return _userFromAuth(authUser);
  }

  AppUser _userFromAuth(User u) {
    final meta = u.userMetadata ?? {};
    final detectedRole = meta['role'] == 'teacher'
        ? UserRole.teacher
        : meta['role'] == 'student'
            ? UserRole.student
            : (detectRoleFromEmail(u.email ?? '') ?? UserRole.student);
    return AppUser(
      id:       u.id,
      fullName: meta['full_name'] as String? ?? u.email?.split('@').first ?? 'User',
      email:    u.email ?? '',
      role:     detectedRole,
      usn:      meta['usn']    as String?,
      course:   meta['course'] as String?,
    );
  }

  /// Resolves a USN or email to the actual login email.
  ///
  /// Uses the SECURITY DEFINER RPC `resolve_login_email` which is granted to
  /// both `anon` and `authenticated` roles, so it works before sign-in.
  /// 
  /// The old fallback that queried `users` table directly was removed because
  /// the `users_select_own` RLS policy requires `auth.uid() = id`, which is
  /// null for unauthenticated users — causing every USN login to fail.
  Future<String> _resolveLoginEmail(String emailOrUsn) async {
    final trimmed = emailOrUsn.trim();
    if (trimmed.contains('@')) return trimmed.toLowerCase();

    try {
      final resolved = await db.rpc('resolve_login_email',
          params: {'p_identifier': trimmed});
      if (resolved is String && resolved.isNotEmpty) {
        return resolved.toLowerCase();
      }
    } on PostgrestException catch (e) {
      // RPC missing — give a clear error instead of silently failing
      throw AppException(
        'USN login is not available. '
        'Please use your @${Env.allowedEmailDomain} email instead.\n'
        'Technical: ${e.message}',
      );
    }

    throw AppException(
      'USN not found. Use your @${Env.allowedEmailDomain} email or check your USN.',
    );
  }

  Future<AppUser> signIn({
    required String emailOrUsn,
    required String password,
  }) async {
    try {
      final email = await _resolveLoginEmail(emailOrUsn);
      final res = await db.auth.signInWithPassword(email: email, password: password);
      if (res.user == null) throw AppException('Sign in failed. Please try again.');

      // PRO FIX: Strictly enforce email confirmation
      if (res.user!.emailConfirmedAt == null) {
        await db.auth.signOut();
        throw AppException('Please verify your email first. Check your inbox for the OTP.');
      }

      // PRO FIX: Verify that the profile exists.
      final profile = await _fetchProfile(res.user!.id);
      if (profile == null) {
        await db.auth.signOut();
        throw AppException(
          'Your email is verified but your profile is incomplete. Please sign up again with the same email to complete it.',
          code: 'PROFILE_MISSING',
        );
      }

      await ProfileCache.save(profile);
      return profile;
    } on AuthException catch (e) {
      throw AppException.fromAuth(e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException('Sign in error: $e');
    }
  }

  Future<void> signUp({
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
    try {
      final cleanEmail = email.trim().toLowerCase();

      // ── Domain guard ─────────────────────────────────────────
      if (!cleanEmail.endsWith('@${Env.allowedEmailDomain}')) {
        throw AppException(
          'Registration is restricted to @${Env.allowedEmailDomain} email addresses only.',
        );
      }


      // signUp ONLY sends the OTP email. It does NOT create a public.users row.
      // Profile creation happens in createProfile(), called only after OTP is verified.
      final res = await db.auth.signUp(
        email: cleanEmail,
        password: password,
      );

      if (res.user == null) {
        throw AppException('Registration failed. Please check your details and try again.');
      }
      // Immediately sign out to prevent any auto-session that could trigger profile creation.
      await db.auth.signOut();
    } on AuthException catch (e) {
      throw AppException.fromAuth(e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException('Registration error: $e');
    }
  }

  Future<void> signOut() async {
    try {
      await db.auth.signOut();
    } catch (_) {
      // Continue with local cache clear even if Supabase signOut fails
      // (e.g. network error, expired token — not actionable for the user)
    }
    await ProfileCache.clear();
  }

  Future<AuthResponse> verifyOtp({required String email, required String token}) async {
    try {
      return await db.auth.verifyOTP(
        email: email.trim().toLowerCase(),
        token: token.trim(),
        type: OtpType.signup,
      );
    } on AuthException catch (e) {
      throw AppException.fromAuth(e);
    }
  }

  Future<void> resendOtp(String email) async {
    try {
      await db.auth.resend(type: OtpType.signup, email: email.trim().toLowerCase());
    } on AuthException catch (e) {
      throw AppException.fromAuth(e);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await db.auth.resetPasswordForEmail(email.trim().toLowerCase());
    } on AuthException catch (e) {
      throw AppException.fromAuth(e);
    }
  }

  Future<void> verifyOtpForRecovery({
    required String email,
    required String token,
  }) async {
    try {
      await db.auth.verifyOTP(
        email: email.trim().toLowerCase(),
        token: token.trim(),
        type: OtpType.recovery,
      );
    } on AuthException catch (e) {
      throw AppException.fromAuth(e);
    }
  }

  Future<void> resetPassword(String newPassword) async {
    try {
      await db.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (e) {
      throw AppException.fromAuth(e);
    }
  }

  Future<AppUser?> getProfile(String userId) async {
    try {
      return await _fetchProfile(userId);
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    } catch (e) {
      throw AppException('Error fetching profile: $e');
    }
  }

  Future<AppUser> updateProfile(AppUser user) async {
    try {
      final data = await db.from('users').update({
        'full_name':                          user.fullName,
        if (user.course   != null) 'course':   user.course,
        if (user.semester != null) 'semester': user.semester,
        if (user.section  != null) 'section':  user.section,
        if (user.phone    != null) 'phone':    user.phone,
      }).eq('id', user.id).select().single();
      final updated = AppUser.fromJson(data);
      await ProfileCache.save(updated);
      return updated;
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    }
  }

  /// Called ONCE right after OTP verification succeeds.
  /// Uses upsert so it INSERTs the row if it doesn't exist yet.
  Future<void> createProfile({
    required String userId,
    required String email,
    required String fullName,
    required UserRole role,
    String? usn,
    String? course,
    String? semester,
    String? section,
    String? phone,
  }) async {
    try {

      await db.from('users').upsert({
        'id':        userId,
        'full_name': fullName.isNotEmpty ? fullName : email.split('@').first,
        'email':     email,
        'role':      role == UserRole.teacher ? 'teacher' : 'student',
        if (usn      != null && usn.isNotEmpty)      'usn':      usn,
        if (course   != null && course.isNotEmpty)   'course':   course,
        if (semester != null && semester.isNotEmpty) 'semester': semester,
        if (section  != null && section.isNotEmpty)  'section':  section,
        if (phone    != null && phone.isNotEmpty)    'phone':    phone,
      }, onConflict: 'id');
    } on PostgrestException catch (e) {
      throw AppException.fromPostgrest(e);
    }
  }



  Future<AppUser?> _fetchProfile(String userId) async {
    final data = await db.from('users').select().eq('id', userId).maybeSingle();
    if (data == null) return null;
    final user = AppUser.fromJson(data);
    await ProfileCache.save(user);
    return user;
  }
}
