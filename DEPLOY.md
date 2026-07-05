# Quizify — Deployment Checklist

## 1. Supabase (required)

1. Create a project at [supabase.com](https://supabase.com).
2. **SQL Editor → New query → Run** `supabase_schema.sql` (full schema).
3. If the project already exists, also run **`supabase_fixes_v5.sql`** once.
4. **Authentication → Providers → Email**: enable email confirmations / OTP as needed.
5. **Storage**: create bucket `question_images` (public read if using `getPublicUrl`).
6. Copy **Project URL** and **anon key** into `lib/config/secrets.dart` (from `secrets.example.dart`).

## 2. Flutter app

```bash
flutter pub get
flutter analyze
flutter run
```

Optional build-time secrets (instead of `secrets.dart`):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your_anon_key
```

## 3. Internet required

Quizify is **online-only**. It needs a live connection to Supabase for login, exams, grading, and leaderboards. The app shows a blocking overlay when the device reports no connectivity.

## 4. Demo presentation

- Pre-create **teacher** and **2 student** accounts (verified emails).
- Do **not** register live during demo (OTP email rate limits).
- Teacher: Create exam → add questions → **Activate (Go Live)** → share **exam code**.
- Student: **Join** with code or USN/email login → complete exam on **one device**.
- Run **`supabase_fixes_v5.sql`** before demo if leaderboard/USN login/images fail.

## 5. Security notes

- Rotate Supabase anon key if it was ever committed publicly.
- Release builds enable strict integrity checks; debug builds skip proxy/jailbreak blocks for campus Wi‑Fi.
