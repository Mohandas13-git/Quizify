-- ================================================================
-- QUIZIFY PRODUCTION DATABASE SCHEMA (UNIFIED)
-- Replaces all legacy migration files and fixes structural/security bugs.
-- ================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ================================================================
-- 1. CLEANUP (Drop legacy conflicts)
-- ================================================================
DO $$ 
BEGIN
  -- Drop tables that were accidentally created in older migrations
  DROP TABLE IF EXISTS public.correct_answers CASCADE;
  
  -- Drop overloaded functions to prevent PGRST203 ambiguity errors
  DROP FUNCTION IF EXISTS public.start_exam_session_secure(UUID, TEXT);
  DROP FUNCTION IF EXISTS public.start_exam_session_secure(UUID, TEXT, TEXT);
  
  -- Drop existing views to prevent schema binding errors
  DROP VIEW IF EXISTS public.student_exams CASCADE;
  DROP VIEW IF EXISTS public.student_questions CASCADE;

  -- Drop all existing policies to ensure a clean slate
  DROP POLICY IF EXISTS "users_insert_own" ON public.users;
  DROP POLICY IF EXISTS "users_select_own" ON public.users;
  DROP POLICY IF EXISTS "users_update_own" ON public.users;
  DROP POLICY IF EXISTS "users_select_auth" ON public.users;
  DROP POLICY IF EXISTS "users_select_teacher_students" ON public.users;
  
  DROP POLICY IF EXISTS "exams_teacher_all" ON public.exams;
  DROP POLICY IF EXISTS "exams_student_active" ON public.exams;
  
  DROP POLICY IF EXISTS "questions_teacher_all" ON public.questions;
  DROP POLICY IF EXISTS "questions_student_read" ON public.questions;
  DROP POLICY IF EXISTS "questions_student_session_read" ON public.questions;
  
  DROP POLICY IF EXISTS "sessions_own" ON public.exam_sessions;
  DROP POLICY IF EXISTS "sessions_teacher_read" ON public.exam_sessions;
  
  DROP POLICY IF EXISTS "results_insert_own" ON public.results;
  DROP POLICY IF EXISTS "results_select_own" ON public.results;
  DROP POLICY IF EXISTS "results_teacher_read" ON public.results;
  DROP POLICY IF EXISTS "results_no_direct_insert" ON public.results;
  
  DROP POLICY IF EXISTS "answers_insert_own" ON public.student_answers;
  DROP POLICY IF EXISTS "answers_select_own" ON public.student_answers;
  DROP POLICY IF EXISTS "answers_teacher_read" ON public.student_answers;
  DROP POLICY IF EXISTS "answers_no_direct_insert" ON public.student_answers;
  
  DROP POLICY IF EXISTS "notif_own" ON public.notifications;

  -- Drop overloaded legacy functions to prevent signature collisions
  DROP FUNCTION IF EXISTS public.submit_exam_securely(UUID, JSONB, INTEGER);
  DROP FUNCTION IF EXISTS public.submit_exam_securely_v2(UUID, JSONB, INTEGER);
  DROP FUNCTION IF EXISTS public.get_shuffled_questions(UUID);
  DROP FUNCTION IF EXISTS public.check_exam_timing(UUID);
EXCEPTION WHEN OTHERS THEN 
  -- Ignore missing objects
END $$;


-- ================================================================
-- 2. CORE TABLES & ALTERATIONS
-- ================================================================

-- USERS
CREATE TABLE IF NOT EXISTS public.users (
  id         UUID        REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name  TEXT        NOT NULL DEFAULT '',
  email      TEXT        NOT NULL DEFAULT '',
  usn        TEXT        UNIQUE,
  role       TEXT        NOT NULL DEFAULT 'student' CHECK (role IN ('student','teacher')),
  course     TEXT,
  semester   TEXT,
  section    TEXT,
  phone      TEXT,
  avatar_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- EXAMS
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
  question_type    TEXT        NOT NULL DEFAULT 'mcq',
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Ensure exams table has missing fields from various migrations
ALTER TABLE public.exams ADD COLUMN IF NOT EXISTS passing_marks INTEGER NOT NULL DEFAULT 40;
ALTER TABLE public.exams ADD COLUMN IF NOT EXISTS start_at TIMESTAMPTZ;
ALTER TABLE public.exams ADD COLUMN IF NOT EXISTS end_at TIMESTAMPTZ;
ALTER TABLE public.exams ADD COLUMN IF NOT EXISTS late_grace_seconds INTEGER NOT NULL DEFAULT 120;
ALTER TABLE public.exams ADD COLUMN IF NOT EXISTS max_tab_switches INTEGER NOT NULL DEFAULT 2;

-- Safely fix the question type constraint on exams
ALTER TABLE public.exams DROP CONSTRAINT IF EXISTS exams_question_type_check;
ALTER TABLE public.exams ADD CONSTRAINT exams_question_type_check 
  CHECK (question_type IN ('mcq', 'multiple_choice', 'true_false', 'short_answer', 'mixed'));

-- QUESTIONS
CREATE TABLE IF NOT EXISTS public.questions (
  id             UUID    DEFAULT uuid_generate_v4() PRIMARY KEY,
  exam_id        UUID    NOT NULL REFERENCES public.exams(id) ON DELETE CASCADE,
  question_text  TEXT    NOT NULL,
  options        JSONB   NOT NULL DEFAULT '[]',
  correct_option INTEGER NOT NULL DEFAULT 0,
  correct_answer TEXT,
  type           TEXT    NOT NULL DEFAULT 'mcq',
  marks          INTEGER NOT NULL DEFAULT 1,
  order_index    INTEGER NOT NULL DEFAULT 0,
  image_url      TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS correct_answer TEXT;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS image_url TEXT;

ALTER TABLE public.questions DROP CONSTRAINT IF EXISTS questions_type_check;
ALTER TABLE public.questions ADD CONSTRAINT questions_type_check 
  CHECK (type IN ('mcq', 'true_false', 'short_answer'));

-- EXAM SESSIONS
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

ALTER TABLE public.exam_sessions ADD COLUMN IF NOT EXISTS device_id TEXT;

-- RESULTS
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
  passing_marks      INTEGER     NOT NULL DEFAULT 40,
  passed             BOOLEAN     NOT NULL DEFAULT FALSE,
  time_taken_seconds INTEGER     NOT NULL DEFAULT 0,
  submitted_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (exam_id, user_id)
);

ALTER TABLE public.results ADD COLUMN IF NOT EXISTS passing_marks INTEGER NOT NULL DEFAULT 40;
ALTER TABLE public.results ADD COLUMN IF NOT EXISTS passed BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.results ADD COLUMN IF NOT EXISTS correct_answers INTEGER NOT NULL DEFAULT 0;
ALTER TABLE public.results ADD COLUMN IF NOT EXISTS wrong_answers INTEGER NOT NULL DEFAULT 0;
ALTER TABLE public.results ADD COLUMN IF NOT EXISTS skipped_answers INTEGER NOT NULL DEFAULT 0;
ALTER TABLE public.results ADD COLUMN IF NOT EXISTS accuracy FLOAT NOT NULL DEFAULT 0;

-- STUDENT ANSWERS
CREATE TABLE IF NOT EXISTS public.student_answers (
  id              UUID    DEFAULT uuid_generate_v4() PRIMARY KEY,
  result_id       UUID    NOT NULL REFERENCES public.results(id)   ON DELETE CASCADE,
  question_id     UUID    NOT NULL REFERENCES public.questions(id) ON DELETE CASCADE,
  selected_option INTEGER,
  selected_answer TEXT,
  is_correct      BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE (result_id, question_id)
);

ALTER TABLE public.student_answers ADD COLUMN IF NOT EXISTS selected_answer TEXT;

-- NOTIFICATIONS
CREATE TABLE IF NOT EXISTS public.notifications (
  id         UUID        DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id    UUID        NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  title      TEXT        NOT NULL DEFAULT '',
  body       TEXT        NOT NULL DEFAULT '',
  type       TEXT        NOT NULL DEFAULT 'system' CHECK (type IN ('exam_scheduled','result_published','system')),
  is_read    BOOLEAN     NOT NULL DEFAULT FALSE,
  metadata   JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- ================================================================
-- 3. SECURE VIEWS
-- ================================================================

-- Student Exams View (Exposes public exam info securely, MUST bypass RLS to hide password)
CREATE VIEW public.student_exams AS
SELECT
  id, title, course, duration_minutes, total_questions, passing_marks,
  instructions, exam_code, created_by, scheduled_at, start_at, end_at,
  is_active, question_type, created_at, late_grace_seconds, max_tab_switches,
  (exam_password IS NOT NULL AND TRIM(exam_password) <> '') AS has_password
FROM public.exams;

REVOKE ALL ON public.student_exams FROM PUBLIC, anon;
GRANT SELECT ON public.student_exams TO authenticated;

-- Student Questions View (Hides correct answers/options)
CREATE VIEW public.student_questions WITH (security_invoker = true) AS
SELECT 
    id, exam_id, question_text, options, type, marks, order_index, image_url, created_at
FROM public.questions;

REVOKE ALL ON public.student_questions FROM PUBLIC, anon;
GRANT SELECT ON public.student_questions TO authenticated;


-- ================================================================
-- 4. TRIGGERS
-- ================================================================

CREATE OR REPLACE FUNCTION public.set_updated_at() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$;

DROP TRIGGER IF EXISTS users_updated_at ON public.users;
CREATE TRIGGER users_updated_at BEFORE UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS exams_updated_at ON public.exams;
CREATE TRIGGER exams_updated_at BEFORE UPDATE ON public.exams
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE OR REPLACE FUNCTION public.prevent_role_update() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'Security Violation: Cannot modify role directly.';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS enforce_role_immutability ON public.users;
CREATE TRIGGER enforce_role_immutability BEFORE UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.prevent_role_update();


-- ================================================================
-- 5. ROW LEVEL SECURITY (RLS)
-- ================================================================

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
CREATE POLICY "users_insert_own" ON public.users FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "users_select_own" ON public.users FOR SELECT USING (auth.uid() = id);
CREATE POLICY "users_update_own" ON public.users FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "users_select_teacher_students" ON public.users FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM public.results res
    JOIN public.exams ex ON ex.id = res.exam_id
    WHERE res.user_id = users.id AND ex.created_by = auth.uid()
  ));

ALTER TABLE public.exams ENABLE ROW LEVEL SECURITY;
CREATE POLICY "exams_teacher_all" ON public.exams 
  USING (auth.uid() = created_by) WITH CHECK (auth.uid() = created_by);

ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "questions_teacher_all" ON public.questions
  USING (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = questions.exam_id AND exams.created_by = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = questions.exam_id AND exams.created_by = auth.uid()));

CREATE POLICY "questions_student_read" ON public.questions
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.exam_sessions WHERE exam_sessions.exam_id = questions.exam_id AND exam_sessions.user_id = auth.uid())
    OR 
    EXISTS (SELECT 1 FROM public.results WHERE results.exam_id = questions.exam_id AND results.user_id = auth.uid())
  );

CREATE POLICY "questions_student_session_read" ON public.questions FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM public.exam_sessions s
    WHERE s.exam_id = questions.exam_id AND s.user_id = auth.uid() AND s.is_completed = FALSE
  ));

ALTER TABLE public.exam_sessions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "sessions_own" ON public.exam_sessions USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "sessions_teacher_read" ON public.exam_sessions FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = exam_sessions.exam_id AND exams.created_by = auth.uid()));

ALTER TABLE public.results ENABLE ROW LEVEL SECURITY;
CREATE POLICY "results_select_own" ON public.results FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "results_teacher_read" ON public.results FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.exams WHERE exams.id = results.exam_id AND exams.created_by = auth.uid()));
CREATE POLICY "results_no_direct_insert" ON public.results FOR INSERT WITH CHECK (false);

ALTER TABLE public.student_answers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "answers_select_own" ON public.student_answers FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.results WHERE results.id = student_answers.result_id AND results.user_id = auth.uid()));
CREATE POLICY "answers_teacher_read" ON public.student_answers FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM public.results JOIN public.exams ON exams.id = results.exam_id
    WHERE results.id = student_answers.result_id AND exams.created_by = auth.uid()
  ));
CREATE POLICY "answers_no_direct_insert" ON public.student_answers FOR INSERT WITH CHECK (false);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
CREATE POLICY "notif_own" ON public.notifications USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);


-- ================================================================
-- 6. RPC FUNCTIONS (Production Secure Logic)
-- ================================================================

-- Time validation
CREATE OR REPLACE FUNCTION public.check_exam_timing(p_exam_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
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

-- Secure session initializer
CREATE OR REPLACE FUNCTION public.start_exam_session_secure(p_exam_id UUID, p_device_id TEXT, p_password TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_existing_id UUID;
  v_existing_device TEXT;
  v_timing JSONB;
  v_actual_password TEXT;
BEGIN
  v_timing := public.check_exam_timing(p_exam_id);
  IF NOT (v_timing->>'ok')::BOOLEAN THEN
    RAISE EXCEPTION '%', (v_timing->>'error');
  END IF;

  SELECT id, device_id INTO v_existing_id, v_existing_device 
  FROM public.exam_sessions WHERE exam_id = p_exam_id AND user_id = v_user_id;

  IF v_existing_id IS NOT NULL THEN
    IF v_existing_device IS NOT NULL AND v_existing_device <> p_device_id THEN
      RAISE EXCEPTION 'Access Denied: You already started this exam on another device.';
    END IF;
    RETURN (SELECT row_to_json(s)::jsonb FROM public.exam_sessions s WHERE id = v_existing_id);
  END IF;

  -- CRITICAL SECURITY FIX: Enforce password validation on session creation
  SELECT exam_password INTO v_actual_password FROM public.exams WHERE id = p_exam_id;
  IF v_actual_password IS NOT NULL AND TRIM(v_actual_password) <> '' THEN
    IF p_password IS NULL OR TRIM(p_password) <> TRIM(v_actual_password) THEN
      RAISE EXCEPTION 'Access Denied: Invalid or missing exam password.';
    END IF;
  END IF;

  INSERT INTO public.exam_sessions (exam_id, user_id, device_id, started_at)
  VALUES (p_exam_id, v_user_id, p_device_id, NOW())
  RETURNING row_to_json(exam_sessions)::jsonb INTO v_timing;
  
  RETURN v_timing;
END;
$$;

-- Password validator
CREATE OR REPLACE FUNCTION public.verify_exam_password_and_get_id(p_password TEXT)
RETURNS UUID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  RETURN (
    SELECT id FROM public.exams 
    WHERE TRIM(exam_password) = TRIM(p_password) AND is_active = TRUE
    LIMIT 1
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.verify_exam_access(p_exam_id UUID, p_input TEXT)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_exists BOOLEAN := FALSE;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM public.exams
    WHERE id = p_exam_id
      AND (UPPER(exam_code) = UPPER(TRIM(p_input)) OR TRIM(exam_password) = TRIM(p_input))
      AND is_active = TRUE
  ) INTO v_exists;
  RETURN v_exists;
END;
$$;

-- Shuffled Questions (Stops answer leakage)
CREATE OR REPLACE FUNCTION public.get_shuffled_questions(p_exam_id UUID)
RETURNS SETOF public.student_questions LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_user_id UUID := auth.uid();
BEGIN
  -- Strict validation to ensure user has an active session before fetching
  IF NOT EXISTS (
    SELECT 1 FROM public.exam_sessions s 
    WHERE s.exam_id = p_exam_id AND s.user_id = v_user_id AND s.is_completed = FALSE
  ) THEN
    RAISE EXCEPTION 'You must have an active session to view questions.';
  END IF;

  RETURN QUERY 
  SELECT id, exam_id, question_text, options, type, marks, order_index, image_url, created_at
  FROM public.questions 
  WHERE exam_id = p_exam_id
  ORDER BY md5(v_user_id::text || id::text);
END;
$$;

-- Leaderboards
CREATE OR REPLACE FUNCTION public.get_exam_leaderboard(p_exam_id UUID)
RETURNS TABLE (rank BIGINT, user_id UUID, full_name TEXT, usn TEXT, avatar_url TEXT, score INTEGER)
LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  WITH ranked AS (
    SELECT r.user_id, u.full_name, u.usn, u.avatar_url, r.score::INTEGER AS score,
      ROW_NUMBER() OVER (ORDER BY r.score DESC, r.submitted_at ASC) AS rn
    FROM public.results r
    JOIN public.users u ON u.id = r.user_id
    WHERE r.exam_id = p_exam_id
  )
  SELECT rn, user_id, full_name, usn, avatar_url, score FROM ranked ORDER BY rn LIMIT 20;
$$;

CREATE OR REPLACE FUNCTION public.get_global_leaderboard()
RETURNS TABLE (rank BIGINT, user_id UUID, full_name TEXT, usn TEXT, avatar_url TEXT, score INTEGER)
LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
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

CREATE OR REPLACE FUNCTION public.get_teacher_dashboard_stats(p_teacher_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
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

  SELECT COUNT(id) INTO v_total_exams FROM public.exams WHERE created_by = p_teacher_id;
  SELECT COUNT(id) INTO v_active_exams FROM public.exams WHERE created_by = p_teacher_id AND is_active = TRUE;
  
  SELECT COUNT(DISTINCT r.user_id), COALESCE(AVG(r.score), 0)
  INTO v_total_students, v_avg_score
  FROM public.results r JOIN public.exams e ON r.exam_id = e.id
  WHERE e.created_by = p_teacher_id;

  SELECT COUNT(r.id) INTO v_pass_count
  FROM public.results r JOIN public.exams e ON r.exam_id = e.id
  WHERE e.created_by = p_teacher_id AND r.score >= e.passing_marks;

  SELECT COUNT(r.id) INTO v_total_attempts
  FROM public.results r JOIN public.exams e ON r.exam_id = e.id
  WHERE e.created_by = p_teacher_id;
  
  IF v_total_attempts > 0 THEN v_pass_rate := (v_pass_count::FLOAT / v_total_attempts::FLOAT) * 100;
  ELSE v_pass_rate := 0; END IF;

  RETURN jsonb_build_object(
    'active_exams', v_active_exams,
    'total_exams', v_total_exams,
    'total_students', v_total_students,
    'avg_score', ROUND(v_avg_score::numeric, 1),
    'pass_rate', ROUND(v_pass_rate::numeric, 1)
  );
END;
$$;

-- Secure Submission Core Fix
CREATE OR REPLACE FUNCTION public.submit_exam_securely(p_exam_id UUID, p_answers JSONB)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_exam_title TEXT;
  v_total_questions INTEGER;
  v_passing_marks INTEGER;
  v_correct_count INTEGER := 0;
  v_skipped_count INTEGER := 0;
  v_score INTEGER := 0;
  v_accuracy FLOAT := 0;
  v_passed BOOLEAN := FALSE;
  v_result_id UUID;
  v_result_row RECORD;
  v_time_taken_seconds INTEGER;
  v_session RECORD;
  v_late_grace INTEGER;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'User not authenticated'; END IF;

  SELECT title, total_questions, passing_marks, COALESCE(late_grace_seconds, 120) 
  INTO v_exam_title, v_total_questions, v_passing_marks, v_late_grace
  FROM public.exams WHERE id = p_exam_id;
  
  IF NOT FOUND THEN RAISE EXCEPTION 'Exam not found'; END IF;

  IF EXISTS (SELECT 1 FROM public.results WHERE exam_id = p_exam_id AND user_id = v_user_id) THEN
    RAISE EXCEPTION 'You have already submitted this exam';
  END IF;

  SELECT * INTO v_session FROM public.exam_sessions 
  WHERE exam_id = p_exam_id AND user_id = v_user_id;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active session not found. Please start the exam first.';
  END IF;

  v_time_taken_seconds := GREATEST(EXTRACT(EPOCH FROM (NOW() - v_session.started_at))::INTEGER, 0);

  IF jsonb_typeof(p_answers) = 'array' AND jsonb_array_length(p_answers) > 200 THEN
    RAISE EXCEPTION 'Payload too large: maximum 200 answers allowed.';
  END IF;

  -- 1. Create a temp table to process all answers in bulk
  CREATE TEMP TABLE temp_graded_answers ON COMMIT DROP AS
  WITH parsed_answers AS (
    SELECT 
      COALESCE(ans->>'question_id', ans->>'questionId', ans->>'q')::UUID AS q_id,
      COALESCE(ans->'selected_answer', ans->'selectedAnswer', ans->'selectedOption', ans->'a') AS selected_val
    FROM jsonb_array_elements(p_answers) AS ans
  )
  SELECT
    pa.q_id,
    pa.selected_val,
    q.correct_option,
    q.correct_answer,
    q.type,
    (pa.selected_val IS NULL OR jsonb_typeof(pa.selected_val) = 'null' OR (jsonb_typeof(pa.selected_val) = 'string' AND pa.selected_val->>0 = '')) AS is_skipped,
    CASE 
      WHEN q.type = 'short_answer' THEN
        (TRIM(LOWER(TRIM(BOTH '"' FROM pa.selected_val::TEXT))) = TRIM(LOWER(q.correct_answer)))
      ELSE
        (pa.selected_val::INTEGER = q.correct_option)
    END AS is_correct,
    CASE WHEN q.type = 'short_answer' THEN TRIM(BOTH '"' FROM pa.selected_val::TEXT) ELSE NULL END AS selected_text,
    CASE WHEN q.type != 'short_answer' THEN pa.selected_val::INTEGER ELSE NULL END AS selected_idx
  FROM parsed_answers pa
  JOIN public.questions q ON q.id = pa.q_id AND q.exam_id = p_exam_id;

  -- 2. Aggregate the results
  SELECT 
    COALESCE(SUM(CASE WHEN is_correct THEN 1 ELSE 0 END), 0),
    COALESCE(SUM(CASE WHEN is_skipped THEN 1 ELSE 0 END), 0)
  INTO v_correct_count, v_skipped_count
  FROM temp_graded_answers;

  IF v_total_questions > 0 THEN
    v_accuracy := (v_correct_count::FLOAT / v_total_questions::FLOAT) * 100;
    v_score := ROUND(v_accuracy::numeric, 0)::INTEGER;
  END IF;

  IF v_score >= v_passing_marks THEN
    v_passed := TRUE;
  END IF;

  -- 3. Insert the results
  INSERT INTO public.results (
    exam_id, user_id, exam_title, total_questions, 
    correct_answers, wrong_answers, skipped_answers, 
    score, accuracy, passing_marks, passed, time_taken_seconds
  ) VALUES (
    p_exam_id, v_user_id, v_exam_title, v_total_questions,
    v_correct_count, GREATEST(0, v_total_questions - v_correct_count - v_skipped_count), v_skipped_count,
    v_score, v_accuracy, v_passing_marks, v_passed, v_time_taken_seconds
  ) RETURNING id INTO v_result_id;

  -- 4. Bulk Insert Student Answers
  INSERT INTO public.student_answers (result_id, question_id, selected_option, selected_answer, is_correct)
  SELECT 
    v_result_id, 
    q_id, 
    selected_idx, 
    selected_text, 
    (is_correct = TRUE AND is_skipped = FALSE)
  FROM temp_graded_answers;

  -- 5. Mark Session Completed
  UPDATE public.exam_sessions 
  SET is_completed = TRUE, answers = p_answers
  WHERE exam_id = p_exam_id AND user_id = v_user_id;

  SELECT * FROM public.results WHERE id = v_result_id INTO v_result_row;
  RETURN to_jsonb(v_result_row);
END;
$$;

-- Grant permissions explicitly
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.verify_exam_access(UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.verify_exam_password_and_get_id(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_shuffled_questions(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.check_exam_timing(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_exam_session_secure(UUID, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_exam_securely(UUID, JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_exam_leaderboard(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_global_leaderboard() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_teacher_dashboard_stats(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.resolve_login_email(p_identifier TEXT)
RETURNS TEXT LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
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

-- Ensure auth hooks are executable
GRANT EXECUTE ON FUNCTION public.resolve_login_email(TEXT) TO anon, authenticated;

-- ================================================================
-- END OF SCRIPT
-- ================================================================
