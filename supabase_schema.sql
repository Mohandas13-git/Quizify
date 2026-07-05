-- ================================================================
-- QUIZIFY CONSOLIDATED SECURE DATABASE SCHEMA
-- ================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Clean up any accidental or legacy tables
DROP TABLE IF EXISTS public.correct_answers;

-- Drop all legacy RLS policies to prevent duplicates/conflicts
DO $$
BEGIN
  DROP POLICY IF EXISTS "users_select_own"        ON public.users;
  DROP POLICY IF EXISTS "users_insert_own"        ON public.users;
  DROP POLICY IF EXISTS "users_update_own"        ON public.users;
  DROP POLICY IF EXISTS "users_select_auth"       ON public.users;
  DROP POLICY IF EXISTS "users_select_teacher_students" ON public.users;
  DROP POLICY IF EXISTS "exams_teacher_all"       ON public.exams;
  DROP POLICY IF EXISTS "exams_student_active"    ON public.exams;
  DROP POLICY IF EXISTS "questions_teacher_all"   ON public.questions;
  DROP POLICY IF EXISTS "questions_student_read"  ON public.questions;
  DROP POLICY IF EXISTS "sessions_own"            ON public.exam_sessions;
  DROP POLICY IF EXISTS "sessions_teacher_read"   ON public.exam_sessions;
  DROP POLICY IF EXISTS "results_insert_own"      ON public.results;
  DROP POLICY IF EXISTS "results_select_own"      ON public.results;
  DROP POLICY IF EXISTS "results_teacher_read"    ON public.results;
  DROP POLICY IF EXISTS "answers_insert_own"      ON public.student_answers;
  DROP POLICY IF EXISTS "answers_select_own"      ON public.student_answers;
  DROP POLICY IF EXISTS "answers_teacher_read"    ON public.student_answers;
  DROP POLICY IF EXISTS "notif_own"               ON public.notifications;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;


-- ================================================================
-- 1. TABLES DEFINITIONS
-- ================================================================

-- 1.1 USERS
CREATE TABLE IF NOT EXISTS public.users (
  id         UUID        REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name  TEXT        NOT NULL DEFAULT '',
  email      TEXT        NOT NULL DEFAULT '',
  usn        TEXT        UNIQUE,
  role       TEXT        NOT NULL DEFAULT 'student'
                         CHECK (role IN ('student','teacher')),
  course     TEXT,
  semester   TEXT,
  section    TEXT,
  phone      TEXT,
  avatar_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.2 EXAMS
CREATE TABLE IF NOT EXISTS public.exams (
  id               UUID        DEFAULT uuid_generate_v4() PRIMARY KEY,
  title            TEXT        NOT NULL,
  course           TEXT        NOT NULL,
  duration_minutes INTEGER     NOT NULL DEFAULT 60,
  total_questions  INTEGER     NOT NULL DEFAULT 20,
  passing_marks    INTEGER     NOT NULL DEFAULT 40,
  instructions     TEXT,
  exam_code        TEXT        NOT NULL UNIQUE,
  exam_password    TEXT,
  created_by       UUID        NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  scheduled_at     TIMESTAMPTZ,
  start_at         TIMESTAMPTZ,
  end_at           TIMESTAMPTZ,
  is_active        BOOLEAN     NOT NULL DEFAULT FALSE,
  question_type    TEXT        NOT NULL DEFAULT 'multiple_choice'
                               CHECK (question_type IN ('mcq', 'multiple_choice', 'true_false', 'short_answer', 'mixed')),
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.3 QUESTIONS
CREATE TABLE IF NOT EXISTS public.questions (
  id             UUID    DEFAULT uuid_generate_v4() PRIMARY KEY,
  exam_id        UUID    NOT NULL REFERENCES public.exams(id) ON DELETE CASCADE,
  question_text  TEXT    NOT NULL,
  options        JSONB   NOT NULL DEFAULT '[]',
  correct_option INTEGER NOT NULL DEFAULT 0,
  correct_answer TEXT,
  type           TEXT    NOT NULL DEFAULT 'mcq' CHECK (type IN ('mcq', 'true_false', 'short_answer')),
  marks          INTEGER NOT NULL DEFAULT 1,
  order_index    INTEGER NOT NULL DEFAULT 0,
  image_url      TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.4 EXAM SESSIONS
CREATE TABLE IF NOT EXISTS public.exam_sessions (
  id               UUID        DEFAULT uuid_generate_v4() PRIMARY KEY,
  exam_id          UUID        NOT NULL REFERENCES public.exams(id)  ON DELETE CASCADE,
  user_id          UUID        NOT NULL REFERENCES public.users(id)  ON DELETE CASCADE,
  device_id        TEXT,
  started_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  answers          JSONB       NOT NULL DEFAULT '[]',
  tab_switch_count INTEGER     NOT NULL DEFAULT 0,
  is_completed     BOOLEAN     NOT NULL DEFAULT FALSE,
  UNIQUE (exam_id, user_id)
);

-- 1.5 RESULTS
CREATE TABLE IF NOT EXISTS public.results (
  id                 UUID        DEFAULT uuid_generate_v4() PRIMARY KEY,
  exam_id            UUID        NOT NULL REFERENCES public.exams(id)  ON DELETE CASCADE,
  user_id            UUID        NOT NULL REFERENCES public.users(id)  ON DELETE CASCADE,
  exam_title         TEXT        NOT NULL DEFAULT '',
  total_questions    INTEGER     NOT NULL DEFAULT 0,
  correct_answers    INTEGER     NOT NULL DEFAULT 0,
  wrong_answers      INTEGER     NOT NULL DEFAULT 0,
  skipped_answers    INTEGER     NOT NULL DEFAULT 0,
  score              INTEGER     NOT NULL DEFAULT 0,
  accuracy           FLOAT       NOT NULL DEFAULT 0,
  time_taken_seconds INTEGER     NOT NULL DEFAULT 0,
  submitted_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (exam_id, user_id)
);

-- 1.6 STUDENT ANSWERS
CREATE TABLE IF NOT EXISTS public.student_answers (
  id              UUID    DEFAULT uuid_generate_v4() PRIMARY KEY,
  result_id       UUID    NOT NULL REFERENCES public.results(id)   ON DELETE CASCADE,
  question_id     UUID    NOT NULL REFERENCES public.questions(id) ON DELETE CASCADE,
  selected_option INTEGER,
  selected_answer TEXT,
  is_correct      BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE (result_id, question_id)
);

-- 1.7 NOTIFICATIONS
CREATE TABLE IF NOT EXISTS public.notifications (
  id         UUID        DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id    UUID        NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  title      TEXT        NOT NULL DEFAULT '',
  body       TEXT        NOT NULL DEFAULT '',
  type       TEXT        NOT NULL DEFAULT 'system'
                         CHECK (type IN ('exam_scheduled','result_published','system')),
  is_read    BOOLEAN     NOT NULL DEFAULT FALSE,
  metadata   JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- ================================================================
-- 2. ROW LEVEL SECURITY (RLS) POLICIES
-- ================================================================

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
CREATE POLICY "users_insert_own"   ON public.users FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "users_select_own"   ON public.users FOR SELECT USING (auth.uid() = id);
CREATE POLICY "users_update_own"   ON public.users FOR UPDATE  USING (auth.uid() = id);

CREATE POLICY "users_select_teacher_students" ON public.users
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1
      FROM public.results res
      JOIN public.exams ex ON ex.id = res.exam_id
      WHERE res.user_id = users.id
        AND ex.created_by = auth.uid()
    )
  );

ALTER TABLE public.exams ENABLE ROW LEVEL SECURITY;
CREATE POLICY "exams_teacher_all"      ON public.exams USING (auth.uid() = created_by) WITH CHECK (auth.uid() = created_by);
CREATE POLICY "exams_student_active"   ON public.exams FOR SELECT USING (is_active = TRUE OR auth.uid() = created_by);

ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "questions_teacher_all"  ON public.questions
  USING   (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = questions.exam_id AND exams.created_by = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = questions.exam_id AND exams.created_by = auth.uid()));
-- Note: direct student SELECT RLS is omitted! Students must query public.student_questions view.

ALTER TABLE public.exam_sessions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "sessions_own"          ON public.exam_sessions USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "sessions_teacher_read" ON public.exam_sessions FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = exam_sessions.exam_id AND exams.created_by = auth.uid()));

ALTER TABLE public.results ENABLE ROW LEVEL SECURITY;
CREATE POLICY "results_select_own"    ON public.results FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "results_teacher_read"  ON public.results FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = results.exam_id AND exams.created_by = auth.uid()));
-- Note: results_insert_own is omitted so direct client INSERT is blocked. Only submit_exam_securely RPC is allowed to insert.

ALTER TABLE public.student_answers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "answers_select_own"   ON public.student_answers FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.results WHERE results.id = student_answers.result_id AND results.user_id = auth.uid()));
CREATE POLICY "answers_teacher_read" ON public.student_answers FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM public.results JOIN public.exams ON exams.id = results.exam_id
    WHERE results.id = student_answers.result_id AND exams.created_by = auth.uid()
  ));
-- Note: answers_insert_own is omitted so direct client INSERT is blocked.

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
CREATE POLICY "notif_own" ON public.notifications USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);


-- ================================================================
-- 3. SECURE STUDENT VIEW (STOP ANSWER KEY LEAKAGE)
-- ================================================================

-- Functions must be dropped before views they depend on (RETURNS SETOF view type)
DROP FUNCTION IF EXISTS public.get_shuffled_questions(UUID);
DROP FUNCTION IF EXISTS public.get_student_exam_by_id(UUID);

DROP VIEW IF EXISTS public.student_exams CASCADE;
CREATE VIEW public.student_exams
WITH (security_invoker = true) AS
SELECT
  id, title, course, duration_minutes, total_questions, passing_marks,
  instructions, exam_code, created_by, scheduled_at, start_at, end_at,
  is_active, question_type, created_at,
  (exam_password IS NOT NULL AND TRIM(exam_password) <> '') AS has_password
FROM public.exams;

REVOKE ALL ON public.student_exams FROM PUBLIC, anon;
GRANT SELECT ON public.student_exams TO authenticated;

DROP VIEW IF EXISTS public.student_questions CASCADE;
CREATE VIEW public.student_questions
WITH (security_invoker = true) AS
SELECT 
    id, 
    exam_id, 
    question_text, 
    options, 
    type, 
    marks, 
    order_index,
    image_url,
    created_at
FROM public.questions;

REVOKE ALL ON public.student_questions FROM PUBLIC, anon;
GRANT SELECT ON public.student_questions TO authenticated;

DROP POLICY IF EXISTS "questions_student_session_read" ON public.questions;
CREATE POLICY "questions_student_session_read" ON public.questions
FOR SELECT
USING (
  EXISTS (
    SELECT 1 FROM public.exam_sessions s
    WHERE s.exam_id = questions.exam_id
      AND s.user_id = auth.uid()
      AND s.is_completed = FALSE
  )
);


-- ================================================================
-- 4. DATABASE TRIGGERS
-- ================================================================

-- Auto update updated_at
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS users_updated_at ON public.users;
CREATE TRIGGER users_updated_at BEFORE UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS exams_updated_at ON public.exams;
CREATE TRIGGER exams_updated_at BEFORE UPDATE ON public.exams
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Role Immutability Trigger (Prevents privilege escalation)
CREATE OR REPLACE FUNCTION public.prevent_role_update() 
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'Security Violation: Cannot modify role directly.';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS enforce_role_immutability ON public.users;
CREATE TRIGGER enforce_role_immutability
BEFORE UPDATE ON public.users
FOR EACH ROW EXECUTE FUNCTION public.prevent_role_update();

-- Auto-update exam question count
CREATE OR REPLACE FUNCTION public.update_exam_question_count()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE public.exams SET total_questions = (SELECT COUNT(*) FROM public.questions WHERE exam_id = NEW.exam_id) WHERE id = NEW.exam_id;
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE public.exams SET total_questions = (SELECT COUNT(*) FROM public.questions WHERE exam_id = OLD.exam_id) WHERE id = OLD.exam_id;
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trigger_update_exam_question_count ON public.questions;
CREATE TRIGGER trigger_update_exam_question_count
AFTER INSERT OR DELETE ON public.questions
FOR EACH ROW EXECUTE FUNCTION public.update_exam_question_count();


-- ================================================================
-- 5. INDEXES
-- ================================================================

CREATE INDEX IF NOT EXISTS idx_exams_created_by    ON public.exams(created_by);
CREATE INDEX IF NOT EXISTS idx_exams_code          ON public.exams(exam_code);
CREATE INDEX IF NOT EXISTS idx_exams_password      ON public.exams(exam_password);
CREATE INDEX IF NOT EXISTS idx_exams_is_active     ON public.exams(is_active);
CREATE INDEX IF NOT EXISTS idx_questions_exam      ON public.questions(exam_id, order_index);
CREATE INDEX IF NOT EXISTS idx_results_user        ON public.results(user_id);
CREATE INDEX IF NOT EXISTS idx_results_exam        ON public.results(exam_id);
CREATE INDEX IF NOT EXISTS idx_results_score       ON public.results(score DESC);
CREATE INDEX IF NOT EXISTS idx_sessions_user_exam  ON public.exam_sessions(user_id, exam_id);
CREATE INDEX IF NOT EXISTS idx_answers_result      ON public.student_answers(result_id);
CREATE INDEX IF NOT EXISTS idx_notif_unread        ON public.notifications(user_id, is_read);
CREATE INDEX IF NOT EXISTS idx_users_usn           ON public.users(usn);


-- ================================================================
-- 6. RPC FUNCTIONS & ANTI-CHEAT SECURITY DEFINERS
-- ================================================================

-- 6.1 Check Exam Timing Window
CREATE OR REPLACE FUNCTION public.check_exam_timing(p_exam_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now TIMESTAMPTZ := NOW();
  v_start TIMESTAMPTZ;
  v_end TIMESTAMPTZ;
  v_active BOOLEAN;
BEGIN
  SELECT start_at, end_at, is_active INTO v_start, v_end, v_active 
  FROM public.exams WHERE id = p_exam_id;

  IF NOT v_active THEN
    RETURN jsonb_build_object('ok', false, 'error', 'This exam is currently not active.');
  END IF;

  IF v_start IS NOT NULL AND v_now < v_start THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Exam has not started yet. Starts at ' || v_start::text);
  END IF;

  IF v_end IS NOT NULL AND v_now > v_end THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Exam has already ended.');
  END IF;

  RETURN jsonb_build_object('ok', true);
END;
$$;

-- 6.2 Securely Start Session (Handles device binding & timings)
CREATE OR REPLACE FUNCTION public.start_exam_session_secure(
  p_exam_id UUID,
  p_device_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_existing_id UUID;
  v_existing_device TEXT;
  v_timing JSONB;
BEGIN
  -- Check timing window first
  v_timing := public.check_exam_timing(p_exam_id);
  IF NOT (v_timing->>'ok')::BOOLEAN THEN
    RAISE EXCEPTION '%', (v_timing->>'error');
  END IF;

  -- Check existing session
  SELECT id, device_id INTO v_existing_id, v_existing_device 
  FROM public.exam_sessions 
  WHERE exam_id = p_exam_id AND user_id = v_user_id;

  IF v_existing_id IS NOT NULL THEN
    -- Block secondary devices
    IF v_existing_device IS NOT NULL AND v_existing_device <> p_device_id THEN
      RAISE EXCEPTION 'Access Denied: You already started this exam on another device.';
    END IF;
    RETURN (SELECT (row_to_json(s)::jsonb || jsonb_build_object('server_now', NOW())) FROM public.exam_sessions s WHERE id = v_existing_id);
  END IF;

  -- Start session and bind device
  INSERT INTO public.exam_sessions (exam_id, user_id, device_id, started_at)
  VALUES (p_exam_id, v_user_id, p_device_id, NOW())
  RETURNING row_to_json(exam_sessions)::jsonb INTO v_timing;
  
  RETURN v_timing || jsonb_build_object('server_now', NOW());
END;
$$;

-- 6.3 Securely Verify Password
DROP FUNCTION IF EXISTS public.verify_exam_password_and_get_id(TEXT);
CREATE OR REPLACE FUNCTION public.verify_exam_password_and_get_id(p_password TEXT)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN (
    SELECT id FROM public.exams 
    WHERE exam_password = p_password AND is_active = TRUE
    LIMIT 1
  );
END;
$$;

-- 6.4 Securely Verify Access (Supports both code and password verification)
CREATE OR REPLACE FUNCTION public.verify_exam_access(
  p_exam_id UUID,
  p_input TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_exists BOOLEAN := FALSE;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM public.exams
    WHERE id = p_exam_id
      AND (
        UPPER(exam_code) = UPPER(TRIM(p_input)) 
        OR (exam_password IS NOT NULL AND LENGTH(TRIM(exam_password)) > 0 AND exam_password = TRIM(p_input))
      )
      AND is_active = TRUE
  ) INTO v_exists;
  
  RETURN v_exists;
END;
$$;

GRANT EXECUTE ON FUNCTION public.verify_exam_access(UUID, TEXT) TO authenticated;

-- 6.5 Secure Shuffled Questions (Stops answer key leakage while keeping persistent randomness per student)
CREATE OR REPLACE FUNCTION public.get_shuffled_questions(p_exam_id UUID)
RETURNS SETOF public.student_questions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_user_id UUID := auth.uid();
BEGIN
  RETURN QUERY 
  SELECT id, exam_id, question_text, options, type, marks, order_index, image_url, created_at
  FROM public.questions 
  WHERE exam_id = p_exam_id
  ORDER BY md5(v_user_id::text || id::text);
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_shuffled_questions(UUID) TO authenticated;

-- 6.5b Resolve USN or email for login
CREATE OR REPLACE FUNCTION public.resolve_login_email(p_identifier TEXT)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_trimmed TEXT := TRIM(p_identifier);
  v_email   TEXT;
BEGIN
  IF v_trimmed IS NULL OR v_trimmed = '' THEN RETURN NULL; END IF;
  IF POSITION('@' IN v_trimmed) > 0 THEN RETURN LOWER(v_trimmed); END IF;
  SELECT LOWER(email) INTO v_email FROM public.users
  WHERE UPPER(TRIM(usn)) = UPPER(v_trimmed) LIMIT 1;
  RETURN v_email;
END;
$$;
GRANT EXECUTE ON FUNCTION public.resolve_login_email(TEXT) TO anon, authenticated;

DROP FUNCTION IF EXISTS public.get_student_exam_by_id(TEXT);
DROP FUNCTION IF EXISTS public.get_student_exam_by_id(UUID);
CREATE OR REPLACE FUNCTION public.get_student_exam_by_id(p_exam_id UUID)
RETURNS SETOF public.student_exams
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT * FROM public.student_exams WHERE id = p_exam_id AND is_active = TRUE;
$$;
GRANT EXECUTE ON FUNCTION public.get_student_exam_by_id(UUID) TO authenticated;

DROP FUNCTION IF EXISTS public.get_exam_leaderboard(UUID);
CREATE OR REPLACE FUNCTION public.get_exam_leaderboard(p_exam_id UUID)
RETURNS TABLE (rank BIGINT, user_id UUID, full_name TEXT, usn TEXT, avatar_url TEXT, score INTEGER)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  WITH ranked AS (
    SELECT r.user_id, u.full_name, u.usn, u.avatar_url, r.score::INTEGER AS score,
      ROW_NUMBER() OVER (ORDER BY r.score DESC, r.submitted_at ASC) AS rn
    FROM public.results r
    JOIN public.users u ON u.id = r.user_id
    WHERE r.exam_id = p_exam_id
  )
  SELECT rn, user_id, full_name, usn, avatar_url, score FROM ranked ORDER BY rn LIMIT 20;
$$;
GRANT EXECUTE ON FUNCTION public.get_exam_leaderboard(UUID) TO authenticated;

DROP FUNCTION IF EXISTS public.get_global_leaderboard();
CREATE OR REPLACE FUNCTION public.get_global_leaderboard()
RETURNS TABLE (rank BIGINT, user_id UUID, full_name TEXT, usn TEXT, avatar_url TEXT, score INTEGER)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  WITH best AS (
    SELECT user_id, MAX(score)::INTEGER AS best_score FROM public.results GROUP BY user_id
  ),
  ranked AS (
    SELECT b.user_id, u.full_name, u.usn, u.avatar_url, b.best_score AS score,
      ROW_NUMBER() OVER (ORDER BY b.best_score DESC) AS rn
    FROM best b JOIN public.users u ON u.id = b.user_id
  )
  SELECT rn, user_id, full_name, usn, avatar_url, score FROM ranked ORDER BY rn LIMIT 20;
$$;
GRANT EXECUTE ON FUNCTION public.get_global_leaderboard() TO authenticated;

-- 6.6 Secure Grading & Submission (Server-side time calculation, short answer & MCQ integration, grace period)
CREATE OR REPLACE FUNCTION public.submit_exam_securely(
  p_exam_id UUID,
  p_answers JSONB -- Array of selected indices (int) OR text answers (string)
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_user_id UUID;
  v_exam_title TEXT;
  v_total_questions INTEGER;
  v_passing_marks INTEGER;
  v_correct_count INTEGER := 0;
  v_skipped_count INTEGER := 0;
  v_wrong_count INTEGER := 0;
  v_total_marks INTEGER := 0;
  v_earned_marks INTEGER := 0;
  v_score INTEGER := 0;
  v_accuracy FLOAT := 0;
  v_result_id UUID;
  v_ans_row JSONB;
  v_q_id UUID;
  v_selected_val JSONB;
  v_q RECORD;
  v_selected_idx INTEGER;
  v_selected_text TEXT;
  v_result_row RECORD;
  v_time_taken_seconds INTEGER;
  v_session RECORD;
  v_timing JSONB;
  v_idx INTEGER := 0;
BEGIN
  v_user_id := auth.uid();
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'User not authenticated';
  END IF;

  -- Timing validation with 2-minute late grace period
  v_timing := public.check_exam_timing(p_exam_id);
  IF NOT (v_timing->>'ok')::BOOLEAN THEN
    IF v_timing->>'error' = 'Exam has already ended.' THEN
       IF NOW() > (SELECT end_at + interval '2 minutes' FROM public.exams WHERE id = p_exam_id) THEN
         RAISE EXCEPTION 'Submission window closed.';
       END IF;
    ELSE
       RAISE EXCEPTION '%', (v_timing->>'error');
    END IF;
  END IF;

  SELECT title, passing_marks INTO v_exam_title, v_passing_marks
  FROM public.exams WHERE id = p_exam_id;
  
  SELECT COUNT(*)::INTEGER INTO v_total_questions 
  FROM public.questions WHERE exam_id = p_exam_id;
  
  SELECT COALESCE(SUM(marks), 0)::INTEGER INTO v_total_marks
  FROM public.questions WHERE exam_id = p_exam_id;
  
  IF NOT FOUND OR v_exam_title IS NULL THEN
    RAISE EXCEPTION 'Exam not found';
  END IF;

  IF EXISTS (SELECT 1 FROM public.results WHERE exam_id = p_exam_id AND user_id = v_user_id) THEN
    RAISE EXCEPTION 'You have already submitted this exam';
  END IF;

  -- CALCULATE TIME SECURELY ON SERVER
  SELECT * INTO v_session FROM public.exam_sessions 
  WHERE exam_id = p_exam_id AND user_id = v_user_id;
  
  IF NOT FOUND THEN
    v_time_taken_seconds := 0;
  ELSE
    v_time_taken_seconds := EXTRACT(EPOCH FROM (NOW() - v_session.started_at))::INTEGER;
    IF v_time_taken_seconds < 0 THEN
       v_time_taken_seconds := 0;
    END IF;
  END IF;

  -- Grade the submission
  -- Supports both format A: [selected_option/selected_answer, ...]
  -- and format B: [{"q": "q_id", "a": value}, ...]
  IF jsonb_typeof(p_answers) = 'array' THEN
    IF jsonb_typeof(p_answers->0) = 'object' AND (p_answers->0)->'q' IS NOT NULL THEN
      -- Format B Grading
      FOR v_q IN 
        SELECT q.type, q.marks, q.correct_option, q.correct_answer, ans.a AS selected_val
        FROM public.questions q
        LEFT JOIN jsonb_to_recordset(p_answers) AS ans(q UUID, a JSONB) ON q.id = ans.q
        WHERE q.exam_id = p_exam_id
      LOOP
        v_selected_val := v_q.selected_val;
        IF v_selected_val IS NULL OR jsonb_typeof(v_selected_val) = 'null' OR 
           (jsonb_typeof(v_selected_val) = 'string' AND v_selected_val->>0 = '') THEN
          v_skipped_count := v_skipped_count + 1;
        ELSE
          IF v_q.type = 'mcq' OR v_q.type = 'true_false' THEN
            v_selected_idx := v_selected_val::INTEGER;
            IF v_selected_idx = v_q.correct_option THEN
              v_correct_count := v_correct_count + 1;
              v_earned_marks := v_earned_marks + v_q.marks;
            ELSE
              v_wrong_count := v_wrong_count + 1;
            END IF;
          ELSIF v_q.type = 'short_answer' THEN
            v_selected_text := v_selected_val::TEXT;
            v_selected_text := TRIM(BOTH '"' FROM v_selected_text);
            IF TRIM(LOWER(v_selected_text)) = TRIM(LOWER(v_q.correct_answer)) THEN
              v_correct_count := v_correct_count + 1;
              v_earned_marks := v_earned_marks + v_q.marks;
            ELSE
              v_wrong_count := v_wrong_count + 1;
            END IF;
          END IF;
        END IF;
      END LOOP;
    ELSE
      -- Format A Grading
      FOR v_q IN 
        SELECT q.type, q.marks, q.correct_option, q.correct_answer, arr.val AS selected_val
        FROM public.questions q
        LEFT JOIN jsonb_array_elements(p_answers) WITH ORDINALITY AS arr(val, idx) 
          ON q.order_index = (arr.idx - 1)::INTEGER
        WHERE q.exam_id = p_exam_id
      LOOP
        v_selected_val := v_q.selected_val;
        IF v_selected_val IS NULL OR jsonb_typeof(v_selected_val) = 'null' OR 
           (jsonb_typeof(v_selected_val) = 'string' AND v_selected_val->>0 = '') THEN
          v_skipped_count := v_skipped_count + 1;
        ELSE
          IF v_q.type = 'short_answer' THEN
            v_selected_text := v_selected_val::TEXT;
            v_selected_text := TRIM(BOTH '"' FROM v_selected_text);
            IF TRIM(LOWER(v_selected_text)) = TRIM(LOWER(v_q.correct_answer)) THEN
              v_correct_count := v_correct_count + 1;
              v_earned_marks := v_earned_marks + v_q.marks;
            ELSE
              v_wrong_count := v_wrong_count + 1;
            END IF;
          ELSE
            v_selected_idx := v_selected_val::INTEGER;
            IF v_selected_idx = v_q.correct_option THEN
              v_correct_count := v_correct_count + 1;
              v_earned_marks := v_earned_marks + v_q.marks;
            ELSE
              v_wrong_count := v_wrong_count + 1;
            END IF;
          END IF;
        END IF;
      END LOOP;
    END IF;
  END IF;

  v_skipped_count := v_total_questions - v_correct_count - v_wrong_count;

  IF v_total_marks > 0 THEN
    v_score := ROUND((v_earned_marks::FLOAT / v_total_marks::FLOAT) * 100);
    v_accuracy := (v_earned_marks::FLOAT / v_total_marks::FLOAT) * 100;
  END IF;

  INSERT INTO public.results (
    exam_id, user_id, exam_title, total_questions, 
    correct_answers, wrong_answers, skipped_answers, 
    score, accuracy, time_taken_seconds
  ) VALUES (
    p_exam_id, v_user_id, v_exam_title, v_total_questions,
    v_correct_count, v_wrong_count, v_skipped_count,
    v_score, v_accuracy, v_time_taken_seconds
  ) RETURNING id INTO v_result_id;

  -- Save granular student answers using single bulk inserts
  IF jsonb_typeof(p_answers) = 'array' THEN
    IF jsonb_typeof(p_answers->0) = 'object' AND (p_answers->0)->'q' IS NOT NULL THEN
      -- Format B bulk insert
      INSERT INTO public.student_answers (result_id, question_id, is_correct, selected_answer, selected_option)
      SELECT 
        v_result_id, 
        q.id, 
        CASE 
          WHEN ans.a IS NULL OR jsonb_typeof(ans.a) = 'null' OR (jsonb_typeof(ans.a) = 'string' AND ans.a->>0 = '') THEN FALSE
          WHEN q.type = 'short_answer' THEN TRIM(LOWER(TRIM(BOTH '"' FROM ans.a::TEXT))) = TRIM(LOWER(q.correct_answer))
          ELSE ans.a::INTEGER = q.correct_option
        END,
        CASE 
          WHEN q.type = 'short_answer' AND ans.a IS NOT NULL AND jsonb_typeof(ans.a) != 'null' AND NOT (jsonb_typeof(ans.a) = 'string' AND ans.a->>0 = '') THEN TRIM(BOTH '"' FROM ans.a::TEXT)
          ELSE NULL
        END,
        CASE 
          WHEN q.type != 'short_answer' AND ans.a IS NOT NULL AND jsonb_typeof(ans.a) != 'null' AND NOT (jsonb_typeof(ans.a) = 'string' AND ans.a->>0 = '') THEN ans.a::INTEGER
          ELSE NULL
        END
      FROM public.questions q
      LEFT JOIN jsonb_to_recordset(p_answers) AS ans(q UUID, a JSONB) ON q.id = ans.q
      WHERE q.exam_id = p_exam_id;
    ELSE
      -- Format A bulk insert
      INSERT INTO public.student_answers (result_id, question_id, is_correct, selected_answer, selected_option)
      SELECT 
        v_result_id, 
        q.id, 
        CASE 
          WHEN arr.val IS NULL OR jsonb_typeof(arr.val) = 'null' OR (jsonb_typeof(arr.val) = 'string' AND arr.val->>0 = '') THEN FALSE
          WHEN q.type = 'short_answer' THEN TRIM(LOWER(TRIM(BOTH '"' FROM arr.val::TEXT))) = TRIM(LOWER(q.correct_answer))
          ELSE arr.val::INTEGER = q.correct_option
        END,
        CASE 
          WHEN q.type = 'short_answer' AND arr.val IS NOT NULL AND jsonb_typeof(arr.val) != 'null' AND NOT (jsonb_typeof(arr.val) = 'string' AND arr.val->>0 = '') THEN TRIM(BOTH '"' FROM arr.val::TEXT)
          ELSE NULL
        END,
        CASE 
          WHEN q.type != 'short_answer' AND arr.val IS NOT NULL AND jsonb_typeof(arr.val) != 'null' AND NOT (jsonb_typeof(arr.val) = 'string' AND arr.val->>0 = '') THEN arr.val::INTEGER
          ELSE NULL
        END
      FROM public.questions q
      LEFT JOIN jsonb_array_elements(p_answers) WITH ORDINALITY AS arr(val, idx) 
        ON q.order_index = (arr.idx - 1)::INTEGER
      WHERE q.exam_id = p_exam_id;
    END IF;
  END IF;

  UPDATE public.exam_sessions 
  SET is_completed = TRUE, answers = p_answers
  WHERE exam_id = p_exam_id AND user_id = v_user_id;

  SELECT * FROM public.results WHERE id = v_result_id INTO v_result_row;
  RETURN to_jsonb(v_result_row) || jsonb_build_object('passing_marks', v_passing_marks);
END;
$$;

GRANT EXECUTE ON FUNCTION public.submit_exam_securely(UUID, JSONB) TO authenticated;

-- 6.7 Secure Teacher Dashboard Analytics (Pre-aggregates data on the server)
CREATE OR REPLACE FUNCTION public.get_teacher_dashboard_stats(p_teacher_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total_exams INTEGER;
  v_active_exams INTEGER;
  v_total_students INTEGER;
  v_avg_score FLOAT;
  v_pass_count INTEGER;
  v_pass_rate FLOAT;
  v_total_attempts INTEGER;
BEGIN
  IF auth.uid() IS NULL OR p_teacher_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  -- Total created exams by this teacher
  SELECT COUNT(id) INTO v_total_exams 
  FROM public.exams 
  WHERE created_by = p_teacher_id;

  -- Active exams owned by this teacher
  SELECT COUNT(id) INTO v_active_exams 
  FROM public.exams 
  WHERE created_by = p_teacher_id AND is_active = TRUE;

  -- Total distinct students and overall average score across all exams
  SELECT 
    COUNT(DISTINCT r.user_id), 
    COALESCE(AVG(r.score), 0)
  INTO v_total_students, v_avg_score
  FROM public.results r
  JOIN public.exams e ON r.exam_id = e.id
  WHERE e.created_by = p_teacher_id;

  -- Calculate pass rate (assuming pass is >= passing_marks)
  SELECT COUNT(r.id) INTO v_pass_count
  FROM public.results r
  JOIN public.exams e ON r.exam_id = e.id
  WHERE e.created_by = p_teacher_id AND r.score >= e.passing_marks;

  SELECT COUNT(r.id) INTO v_total_attempts
  FROM public.results r
  JOIN public.exams e ON r.exam_id = e.id
  WHERE e.created_by = p_teacher_id;
  
  IF v_total_attempts > 0 THEN
    v_pass_rate := (v_pass_count::FLOAT / v_total_attempts::FLOAT) * 100;
  ELSE
    v_pass_rate := 0;
  END IF;

  RETURN jsonb_build_object(
    'active_exams', v_active_exams,
    'total_exams', v_total_exams,
    'total_students', v_total_students,
    'avg_score', ROUND(v_avg_score::numeric, 1),
    'pass_rate', ROUND(v_pass_rate::numeric, 1)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_teacher_dashboard_stats(UUID) TO authenticated;

-- 6.8 Securely get all students for a teacher's exams (Bypasses RLS users_select_own limitation)
CREATE OR REPLACE FUNCTION public.get_teacher_students(p_teacher_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR p_teacher_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  RETURN (
    SELECT COALESCE(jsonb_agg(row_to_json(u)), '[]'::jsonb)
    FROM (
      SELECT DISTINCT ON (u.id) u.id, u.full_name, u.email, u.usn, u.role, u.course, u.semester, u.section, u.phone, u.avatar_url
      FROM public.results r
      JOIN public.exams e ON r.exam_id = e.id
      JOIN public.users u ON r.user_id = u.id
      WHERE e.created_by = p_teacher_id
    ) u
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_teacher_students(UUID) TO authenticated;

-- Force PostgREST to reload schema cache immediately
NOTIFY pgrst, 'reload schema';
