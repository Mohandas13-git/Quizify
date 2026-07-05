# Quizify Security Rules

Every change to this project MUST follow these rules. No exceptions.

## 1. Secrets and Environment Variables
- **Never** hardcode API keys, tokens, or database URLs in source code.
- All secrets live in `.env` files only. The `.env` file is registered as a Flutter asset and loaded via `flutter_dotenv`.
- `.env`, `.env.local`, and `.env.*.local` are listed in `.gitignore`.
- Frontend/client code must never contain raw secret values.
- The `lib/config/secrets.dart` file is deprecated and gitignored. Use `lib/config/env.dart` which reads from `dotenv`.
- Always maintain `.env.example` with variable names but empty values.

## 2. Rate Limiting
- Supabase Auth rate limits are configured in the Supabase Dashboard.
- Auth endpoints: **5 requests per 5 minutes per IP** (sign-up, sign-in, password reset).
- Token verifications: **5 per 5 minutes per IP**.
- Never silently swallow rate limit errors. Show the user a clear message.

## 3. Input Validation and Sanitization
- All input validation happens **server-side** via Supabase RPC functions and RLS policies.
- The `submit_exam_securely` RPC validates JSON array length (max 200 answers) to prevent DoS.
- Never interpolate user input into raw SQL. All queries use parameterized RPC calls.
- Client-side validation is for UX only, never for security.

## 4. Authentication and Authorization
- Supabase Auth handles all authentication. Never roll custom auth.
- Verify user identity (`auth.uid()`) and permissions on **every** RPC call.
- The `users` table has a `prevent_role_update()` trigger that blocks client-side role escalation.
- Direct `INSERT` on `results` and `student_answers` tables is blocked via RLS (`WITH CHECK (false)`).
- All sensitive operations go through `SECURITY DEFINER` RPC functions.

## 5. SQL and Database Security
- Never construct queries via string concatenation with user data.
- All client-database interaction goes through Supabase RPCs or RLS-protected table access.
- Database errors are never returned raw to the client. Catch exceptions and show generic messages.
- The database user has least-privilege access enforced by RLS policies.

## 6. CORS Configuration
- CORS origins must be explicitly set in the Supabase Dashboard to production domains only.
- Never use wildcard (`*`) CORS in production.

## 7. Views Must Use security_invoker
- All Postgres views MUST be created with `WITH (security_invoker = true)`.
- This ensures RLS policies of the **querying user** are enforced, not the view creator.
- Example: `CREATE VIEW public.student_exams WITH (security_invoker = true) AS ...`

## 8. Error Handling
- Never return stack traces or internal error details to the client.
- Use generic error messages in the UI: "Something went wrong" is sufficient.
- Log errors with full context server-side (Supabase logs).

## 9. Exam Security
- Android: Use `kiosk_mode` package to pin the screen during exams (`startKioskMode()` / `stopKioskMode()`).
- iOS: Require Guided Access to be enabled before starting an exam. Check via the `com.bmsce.quizify/guided_access` MethodChannel.
- Jailbreak/root detection runs before exam start. Block if detected and `AppConfig.strictSecurityChecks` is true.
- The `didChangeAppLifecycleState` handler auto-submits if the app is backgrounded during an exam.

## 10. Dependency Security
- Run `flutter pub upgrade` regularly.
- Avoid packages with no updates in 2+ years for security-relevant functionality.
- Pin dependency versions via `pubspec.lock` (always commit this file).

## 11. Database RPC Rules
- Every new RPC function MUST:
  - Check `auth.uid() IS NOT NULL` at the top.
  - Validate ownership/permissions before mutating data.
  - Use `SECURITY DEFINER` with explicit `SET search_path`.
  - Have `GRANT EXECUTE` only to `authenticated` role (never `PUBLIC` or `anon`).
- Bulk operations preferred over loops. Never use `FOR ... LOOP` with individual `SELECT`/`INSERT` inside.

## 12. Deployment Checklist
Before every deploy:
- [ ] `.env` is NOT committed to git
- [ ] All secrets are set in the hosting platform / `.env` file
- [ ] Debug mode is off (`kDebugMode` checks are in place)
- [ ] Database is not publicly exposed (RLS enabled on all tables)
- [ ] HTTPS is enforced
- [ ] Rate limiting is active in Supabase Dashboard
- [ ] CORS is restricted to known origins
- [ ] `flutter analyze` passes with zero errors
- [ ] Supabase database linter shows zero errors

## 13. Flutter-Specific Rules
- Never use `dart:mirrors` or `eval()`-equivalent dynamic code execution.
- All network calls go through `SupabaseService`. No direct `http.get()` calls.
- Sensitive data (tokens, session info) must never be logged in debug output.
- Use `if (mounted)` checks before calling `setState` after async operations.
