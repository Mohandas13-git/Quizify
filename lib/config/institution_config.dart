/// College / institution rules (domain, branding).
class InstitutionConfig {
  InstitutionConfig._();

  static const String allowedEmailDomain = 'bmsce.ac.in';
  static const String collegeName = 'BMS College of Engineering';
  static const String expectedPackageName = 'com.bmsce.quizify';

  static final RegExp studentLocalPartPattern =
      RegExp(r'^([a-z\.]+)(\d{2})$');

  static bool isAllowedEmail(String email) {
    final parts = email.trim().toLowerCase().split('@');
    return parts.length == 2 && parts[1] == allowedEmailDomain;
  }
}
