# Comprehensive Production-Grade Application Audit: Quizify
**Date**: May 2026
**Role**: Senior Engineering Team Review

This document contains a systematic, module-by-module audit of the Quizify full-stack application. Our review covers architecture, backend SQL/RPCs, Flutter frontend code, UI/UX consistency, and security vulnerabilities.

---

## 1. BUG DETECTION

### 1.1 Aggressive Background Auto-Submit Bug
- **Severity:** Critical
- **File:** `lib/screens/exam/exam_screen.dart`
- **Why it exists:** `didChangeAppLifecycleState` triggers `_triggerAutoSubmit` immediately if the app state is `paused` or `hidden`.
- **Real-world impact:** If a student receives a phone call, low battery warning, system notification, or accidentally minimizes the app, their exam is instantly and irreversibly submitted.
- **Exact fix:** Only increment `tabSwitchCount` (which already exists in `exam_sessions`) on background, and display a warning upon return. Submit only if the limit (`AppLimits.maxTabSwitches`) is exceeded.
- **Improved code example:**
```dart
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isSubmitting || _autoSubmitting || _isLoading || _loadError != null) return;
    
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _incrementTabSwitchCount(); // Custom method to call an RPC or update state
      if (_currentTabSwitches > AppLimits.maxTabSwitches) {
        _triggerAutoSubmit(reason: 'Maximum background switches exceeded. Submitting exam.');
      } else {
        _showWarningDialog('You switched apps. Do not do this again.');
      }
    }
  }
```

### 1.2 Time Skew Crash (Client/Server Time Mismatch)
- **Severity:** High
- **File:** `lib/screens/exam/exam_screen.dart`
- **Why it exists:** The countdown calculates elapsed time by diffing local device time (`DateTime.now()`) with the server-provided timestamp (`_sessionStartTime` from DB).
- **Real-world impact:** If the device clock is ahead of the server, `elapsed` will instantly exceed duration, auto-submitting the exam. If the device clock is behind, `elapsed` is negative.
- **Exact fix:** Diff local time against a locally captured `_localStartTime` set at the moment the session response is received.

### 1.3 State De-sync on Top Bar Timer
- **Severity:** Medium
- **File:** `lib/screens/exam/exam_screen.dart`
- **Why it exists:** The `ValueListenableBuilder<int>` wraps the Top Bar and Progress bar, reading `_answeredCount`. But `_answeredCount` doesn't trigger the builder—only the ticking timer does.
- **Real-world impact:** When a user selects an answer, the top bar progress might not update immediately until the next timer tick.

---

## 2. HARD-CODED VALUES & INCONSISTENCIES

- **Hardcoded Secrets:** `lib/config/secrets.dart` contains hardcoded `supabaseUrl` and `supabaseAnonKey`. While `env.dart` attempts to use `--dart-define`, it falls back to these hardcoded values, which could be accidentally pushed to public source control.
- **App Signature:** `lib/services/integrity_service.dart` has a hardcoded `_expectedSignature = '30820...'`. This needs to be strictly managed in CI/CD environments, not source code.
- **Exam Policy Defaults:** `lib/config/exam_policy.dart` hardcodes `defaultPassingMarks = 40`.
- **Database constraints:** `supabase_schema.sql` (Line 73) checks `question_type IN ('mcq', 'multiple_choice', 'true_false', 'short_answer', 'mixed')`, but the Dart models default solely to `mcq` and don't parse `mixed`.

---

## 3. SECURITY AUDIT

### 3.1 Device ID Forgery
- **Severity:** High
- **File:** `lib/screens/exam/exam_screen.dart` & `session_service.dart`
- **Why it exists:** The client generates `deviceId` using `DeviceInfoPlugin` and passes it to the RPC `start_exam_session_secure`.
- **Attack scenario:** A compromised client or intercepted request could easily alter the `deviceId` payload or pass `'unknown'`, bypassing the multi-device cheating protection.
- **Fix:** Device ID should be generated cryptographically (e.g., using a signed payload) or validated securely. 

### 3.2 Brute-Forcing Exam Access
- **Severity:** Medium
- **File:** `verify_exam_access` (RPC)
- **Attack scenario:** There is no rate limiting on the `verify_exam_access` RPC. An attacker could brute-force 8-character exam codes.
- **Fix:** Implement a rate-limit table or use Supabase / Edge functions to throttle IP addresses.

### 3.3 Excellent RLS & Anti-Cheat Measures (Kudos)
- **Severity:** N/A
- **Note:** The server-side time calculation (`submit_exam_securely`), consistent `MD5` user-seeded shuffle (`get_shuffled_questions`), and omission of direct `INSERT` access to `results` and `student_answers` are **excellent**. These prevent answer key leakage and client-side time manipulation.

---

## 4. DATABASE & BACKEND REVIEW

### 4.1 N+1 Query in `submit_exam_securely` RPC
- **Severity:** High
- **File:** `supabase_schema.sql`
- **Why it exists:** Inside the `submit_exam_securely` function, there is a `FOR v_ans_row IN SELECT * FROM jsonb_array_elements(p_answers) LOOP` that executes a `SELECT id, correct_option ... FROM public.questions WHERE id = v_q_id` for EVERY question.
- **Real-world impact:** For a 100-question exam, submission executes 100 sequential queries in the PL/pgSQL block, severely impacting database performance under load.
- **Fix:** Rewrite the logic to load all relevant questions into a temporary table or use a single JOIN against the JSONB array before grading.

### 4.2 Missing Foreign Key Indexes
- **Severity:** Low
- **File:** `supabase_schema.sql`
- **Why it exists:** While there are indexes for `results(user_id)` and `questions(exam_id)`, there's no index for `student_answers(question_id)`.
- **Real-world impact:** Deleting a question (which cascades to `student_answers`) will trigger a full table scan on `student_answers`.

---

## 5. FRONTEND & UI/UX REVIEW

### 5.1 Monolithic Architecture in `ExamScreen`
- **Severity:** High
- **File:** `lib/screens/exam/exam_screen.dart`
- **Why it exists:** `ExamScreen` is over 700 lines long. It manually handles UI rendering, timers, network autosaves, clipboard wiping, jailbreak detection, device ID harvesting, and error popups.
- **Real-world impact:** Impossible to unit test. Very high maintenance cost.
- **Fix:** Extract business logic into an `ExamViewModel` or BLoC, separating state from UI.

### 5.2 Network Error Swallowing on Autosave
- **Severity:** Medium
- **Why it exists:** If `_saveProgress()` fails due to connection issues, the app merely shows a SnackBar. It does not queue the save or implement exponential backoff.
- **Real-world impact:** Students on spotty Wi-Fi will lose their progress if they switch away or submit while offline.
- **Fix:** Implement a local SQLite or Hive cache. Cache the answers locally and sync aggressively when connectivity is restored.

---

## 6. PERFORMANCE REVIEW

### 6.1 Unnecessary Full-Page Re-renders
- **Severity:** Medium
- **File:** `lib/screens/exam/exam_screen.dart`
- **Why it exists:** Tapping an MCQ option triggers `setState(() => _answers[_currentIndex] = idx);` on the top-level Stateful Widget.
- **Real-world impact:** Every tap rebuilds the entire scaffold: the top bar, progress indicator, images, options, and bottom navigation. On lower-end Android devices, this can cause stuttering.
- **Fix:** Localize state using smaller `StatefulWidget` components or `Consumer` widgets just for the options grid.

---

## 7. TESTING & EDGE CASES

**Edge Cases Likely to Fail:**
1. **The "Spotty Connection" Submit:** User hits submit on a bad connection. `submitResult` throws a timeout/PostgrestException. `_submitExam` catches it, sets `_autoSubmitting = false`, and reschedules. However, `_submitExam` cancelled the timer but never restarted it if `_isLockedOut` is false.
2. **Missing Profile Lockout:** `auth_service.dart` throws `PROFILE_MISSING` if email is verified but no user row exists. The user cannot get past this screen without signing up *again*, which fails because their email is already taken in `auth.users`. This requires immediate manual DB intervention.

---

# FINAL REPORT SUMMARY

**Overall Ratings:**
- Overall App Rating: **7.5 / 10**
- Production Readiness Score: **6.0 / 10** (Requires fixes for the aggressive background submit and N+1 query)
- Security Score: **9.0 / 10** (Incredible use of RLS and RPCs)
- Scalability Score: **6.0 / 10** (N+1 query will crash the DB at scale)
- Code Quality Score: **6.5 / 10** (`ExamScreen` needs refactoring)
- UX Consistency Score: **8.0 / 10**

### Top 3 Most Critical Issues to Fix Before Launch
1. **Background Auto-Submit:** Remove immediate auto-submit on app pause; use a threshold (`tabSwitchCount`).
2. **Time Skew Crash:** Stop comparing `DateTime.now()` with the DB's `started_at` timestamp on the client side.
3. **N+1 RPC Performance:** Rewrite the `submit_exam_securely` grading loop to do a bulk join against the `questions` table.

### Refactoring Roadmap
1. **Phase 1 (Pre-Launch):** Fix the top 3 critical bugs and resolve the `PROFILE_MISSING` login lock-out logic.
2. **Phase 2 (Immediate Post-Launch):** Break down `ExamScreen.dart` into `ExamController`, `TimerWidget`, and `QuestionView`. Implement offline caching using Hive.
3. **Phase 3 (Scale):** Move device attestation completely server-side via Google Play Integrity / iOS App Attest instead of trusting client strings.
