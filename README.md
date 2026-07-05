# QUIZIFY — Secure Exam Platform
### BMS College of Engineering

Flutter exam app with Supabase backend, anti-cheat proctoring, and role-based dashboards.

---

## 📸 Screenshots

<p align="center">
  <img src="screenshots/welcome_screen.png" alt="Welcome Screen" width="230" />
  <img src="screenshots/student_login.png" alt="Student Login" width="230" />
  <img src="screenshots/student_dashboard.png" alt="Student Dashboard" width="230" />
</p>

<p align="center">
  <img src="screenshots/exam_screen.png" alt="Live Exam" width="230" />
  <img src="screenshots/leaderboard.png" alt="Leaderboard" width="230" />
  <img src="screenshots/teacher_dashboard.png" alt="Teacher Dashboard" width="230" />
</p>

<p align="center">
  <em>Welcome Screen &nbsp;•&nbsp; Student Login &nbsp;•&nbsp; Student Dashboard &nbsp;•&nbsp; Live Exam &nbsp;•&nbsp; Leaderboard &nbsp;•&nbsp; Teacher Dashboard</em>
</p>

---

## 🚀 Quick Start

```bash
flutter pub get
cp lib/config/secrets.example.dart lib/config/secrets.dart
# Edit secrets.dart with your Supabase URL and anon key
flutter run
```

---

## ✨ Features

- **Role-based access** — Student / Teacher roles with `@bmsce.ac.in` email verification
- **Dual login support** — Students can log in with USN or email
- **OTP registration** — Secure sign-up with email OTP verification and password reset
- **Live exam engine** — Real-time timer, autosave, tab-switch detection, and proctored mode
- **Server-side grading** — Tamper-proof scoring via Supabase `submit_exam_securely` RPC
- **Leaderboard** — Per-exam rankings and global best scores
- **Teacher dashboard** — Create exams, manage questions, CSV export, and student analytics
- **Offline detection** — Blocks interaction when disconnected with overlay banner

---

## 📁 Project Structure

```
lib/
  config/          env, secrets, app_config, service_locator
  models/          app_models.dart
  services/        auth, exam, session, result, notifications
  screens/
    auth/          student_login, teacher_login, register, OTP
    student/       dashboard, results, leaderboard, profile
    teacher/       dashboard, create_exam, question_editor, results
    exam/          exam_screen (proctored)
  widgets/         glow_widgets, offline_overlay
  theme/           app_theme.dart
```

---

## 🔐 Demo Credentials

Create accounts via the app (OTP email) or Supabase Auth dashboard. For presentations, **pre-verify** accounts before the live demo.

---

## 🏗️ Build

```bash
flutter build apk --release
```

Release builds enable strict device/network checks. Debug builds relax checks for emulators and college Wi‑Fi.

---

## 🛠️ Tech Stack

| Layer | Technology |
|-------|-----------|
| Frontend | Flutter (Dart) |
| Backend | Supabase (PostgreSQL, Auth, RPC) |
| State Management | Provider + GetIt |
| UI Framework | Material Design with custom Glow theme |
| Animations | flutter_animate |
| Charts | fl_chart |
| Security | Jailbreak detection, kiosk mode, OTP |

---

## 📄 License

Academic project — BMS College of Engineering.
