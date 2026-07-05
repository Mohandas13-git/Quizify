// Copy this file to secrets.dart and fill in your Supabase credentials.
// secrets.dart is gitignored — never commit real keys to version control.
//
//   cp lib/config/secrets.example.dart lib/config/secrets.dart
//
// Or pass at build time:
//   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...

class Secrets {
  static const String supabaseUrl =
      'https://YOUR_PROJECT.supabase.co';
  static const String supabaseAnonKey =
      'YOUR_SUPABASE_ANON_KEY';
}
