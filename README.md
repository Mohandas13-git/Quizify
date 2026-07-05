# QUIZIFY — Secure Exam Platform
### BMS College of Engineering

Flutter exam app with Supabase backend, anti-cheat proctoring, and role-based dashboards.

---

## Quick start

```bash
flutter pub get
cp lib/config/secrets.example.dart lib/config/secrets.dart
# Edit secrets.dart with your Supabase URL and anon key
flutter run
```

**Supabase:** Run `supabase_schema.sql` then `supabase_fixes_v5.sql` in the SQL Editor. See [DEPLOY.md](DEPLOY.md).

---

## Features

- Student / teacher roles (`@bmsce.ac.in` emails)
- OTP registration and password reset
- **USN or email** student login
- Live exams with timer, autosave, tab-switch detection
- Server-side grading via `submit_exam_securely`
- Leaderboard (per exam + global best scores)
- Teacher CSV export (share sheet)
- Offline banner blocks interaction when disconnected

---

## Project structure

```
lib/
  config/          env, secrets, app_config, service_locator
  models/          app_models.dart
  services/        auth, exam, session, result, notifications
  screens/         auth, student, teacher, exam
  widgets/         glow_widgets, offline_overlay
  theme/           app_theme.dart
supabase_schema.sql
supabase_fixes_v5.sql
```

---

## Demo credentials

Create accounts via the app (OTP email) or Supabase Auth dashboard. For presentations, **pre-verify** accounts before the live demo.

---

## Build

```bash
flutter build apk --release
```

Release builds enable strict device/network checks. Debug builds relax checks for emulators and college Wi‑Fi.

---

## License

Academic project — BMS College of Engineering.
