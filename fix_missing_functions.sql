-- ================================================================
-- QUIZIFY: ONE-SHOT FIX — Run this ONCE in Supabase SQL Editor
-- Drops ALL conflicting overloads, recreates every RPC the app needs.
-- ================================================================

-- ============================================================
-- STEP 1: DROP every function that has duplicate/conflicting overloads
-- ============================================================
DROP FUNCTION IF EXISTS public.start_exam_session_secure(UUID, TEXT, TEXT);
DROP FUNCTION IF EXISTS public.start_exam_session_secure(UUID, TEXT);
DROP FUNCTION IF EXISTS public.submit_exam_securely(UUID, JSONB, INTEGER);
DROP FUNCTION IF EXISTS public.submit_exam_securely(UUID, JSONB);
DROP FUNCTION IF EXISTS public.get_shuffled_questions(UUID);
DROP FUNCTION IF EXISTS public.check_exam_timing(UUID);
DROP FUNCTION IF EXISTS public.verify_exam_password_and_get_id(TEXT);
DROP FUNCTION IF EXISTS public.verify_exam_access(UUID, TEXT);
DROP FUNCTION IF EXISTS public.get_exam_leaderboard(UUID);
DROP FUNCTION IF EXISTS public.get_global_leaderboard();
DROP FUNCTION IF EXISTS public.get_teacher_dashboard_stats(UUID);
DROP FUNCTION IF EXISTS public.get_teacher_students(UUID);
DROP FUNCTION IF EXISTS public.get_student_exam_by_id(TEXT);
DROP FUNCTION IF EXISTS public.get_student_exam_by_id(UUID);
DROP FUNCTION IF EXISTS public.get_server_time();
DROP FUNCTION IF EXISTS public.resolve_login_email(TEXT);


-- ============================================================
-- STEP 2: Recreate ALL RPC functions (clean, no overloads)
-- ============================================================

-- 1. check_exam_timing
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

-- 2. start_exam_session_secure (2 params only — app sends p_exam_id + p_device_id)
CREATE OR REPLACE FUNCTION public.start_exam_session_secure(
  p_exam_id UUID,
  p_device_id TEXT
)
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
    RETURN (SELECT (row_to_json(s)::jsonb || jsonb_build_object('server_now', NOW())) FROM public.exam_sessions s WHERE id = v_existing_id);
  END IF;

  INSERT INTO public.exam_sessions (exam_id, user_id, device_id, started_at)
  VALUES (p_exam_id, v_user_id, p_device_id, NOW())
  RETURNING row_to_json(exam_sessions)::jsonb INTO v_timing;
  
  RETURN v_timing || jsonb_build_object('server_now', NOW());
END;
$$;

-- 3. verify_exam_password_and_get_id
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

-- 4. verify_exam_access
CREATE OR REPLACE FUNCTION public.verify_exam_access(p_exam_id UUID, p_input TEXT)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_exists BOOLEAN := FALSE;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM public.exams
    WHERE id = p_exam_id
      AND (
        UPPER(exam_code) = UPPER(TRIM(p_input)) 
        OR (exam_password IS NOT NULL AND LENGTH(TRIM(exam_password)) > 0 AND TRIM(exam_password) = TRIM(p_input))
      )
      AND is_active = TRUE
  ) INTO v_exists;
  RETURN v_exists;
END;
$$;

-- 5. get_shuffled_questions
CREATE OR REPLACE FUNCTION public.get_shuffled_questions(p_exam_id UUID)
RETURNS SETOF public.student_questions LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_user_id UUID := auth.uid();
BEGIN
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

-- 6. get_student_exam_by_id
CREATE OR REPLACE FUNCTION public.get_student_exam_by_id(p_exam_id UUID)
RETURNS SETOF public.student_exams LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  SELECT * FROM public.student_exams WHERE id = p_exam_id AND is_active = TRUE;
$$;

-- 7. get_exam_leaderboard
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

-- 8. get_global_leaderboard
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

-- 9. get_teacher_dashboard_stats
CREATE OR REPLACE FUNCTION public.get_teacher_dashboard_stats(p_teacher_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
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

-- 10. get_teacher_students
CREATE OR REPLACE FUNCTION public.get_teacher_students(p_teacher_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL OR p_teacher_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  RETURN (
    SELECT COALESCE(jsonb_agg(row_to_json(u)), '[]'::jsonb)
    FROM (
      SELECT DISTINCT ON (u.id) u.id, u.full_name, u.email, u.usn, u.role,
             u.course, u.semester, u.section, u.phone, u.avatar_url
      FROM public.results r
      JOIN public.exams e ON r.exam_id = e.id
      JOIN public.users u ON r.user_id = u.id
      WHERE e.created_by = p_teacher_id
    ) u
  );
END;
$$;

-- 11. resolve_login_email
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

-- 12. get_server_time
CREATE OR REPLACE FUNCTION public.get_server_time()
RETURNS TEXT LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  SELECT NOW()::TEXT;
$$;

-- 13. submit_exam_securely
CREATE OR REPLACE FUNCTION public.submit_exam_securely(p_exam_id UUID, p_answers JSONB)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_user_id UUID := auth.uid();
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
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'User not authenticated'; END IF;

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
  
  IF v_exam_title IS NULL THEN
    RAISE EXCEPTION 'Exam not found';
  END IF;

  IF EXISTS (SELECT 1 FROM public.results WHERE exam_id = p_exam_id AND user_id = v_user_id) THEN
    RAISE EXCEPTION 'You have already submitted this exam';
  END IF;

  SELECT * INTO v_session FROM public.exam_sessions 
  WHERE exam_id = p_exam_id AND user_id = v_user_id;
  
  IF NOT FOUND THEN
    v_time_taken_seconds := 0;
  ELSE
    v_time_taken_seconds := GREATEST(EXTRACT(EPOCH FROM (NOW() - v_session.started_at))::INTEGER, 0);
  END IF;

  -- Grade using format B: [{q: uuid, a: value}, ...] or format A: [value, value, ...]
  IF jsonb_typeof(p_answers) = 'array' THEN
    IF jsonb_typeof(p_answers->0) = 'object' AND (p_answers->0)->'q' IS NOT NULL THEN
      -- Format B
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
            v_selected_text := TRIM(BOTH '"' FROM v_selected_val::TEXT);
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
      -- Format A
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
            v_selected_text := TRIM(BOTH '"' FROM v_selected_val::TEXT);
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
    score, accuracy, passing_marks, passed, time_taken_seconds
  ) VALUES (
    p_exam_id, v_user_id, v_exam_title, v_total_questions,
    v_correct_count, v_wrong_count, v_skipped_count,
    v_score, v_accuracy, v_passing_marks, (v_score >= v_passing_marks), v_time_taken_seconds
  ) RETURNING id INTO v_result_id;

  -- Bulk insert student answers
  IF jsonb_typeof(p_answers) = 'array' THEN
    IF jsonb_typeof(p_answers->0) = 'object' AND (p_answers->0)->'q' IS NOT NULL THEN
      INSERT INTO public.student_answers (result_id, question_id, is_correct, selected_answer, selected_option)
      SELECT v_result_id, q.id,
        CASE 
          WHEN ans.a IS NULL OR jsonb_typeof(ans.a) = 'null' OR (jsonb_typeof(ans.a) = 'string' AND ans.a->>0 = '') THEN FALSE
          WHEN q.type = 'short_answer' THEN TRIM(LOWER(TRIM(BOTH '"' FROM ans.a::TEXT))) = TRIM(LOWER(q.correct_answer))
          ELSE ans.a::INTEGER = q.correct_option
        END,
        CASE WHEN q.type = 'short_answer' AND ans.a IS NOT NULL AND jsonb_typeof(ans.a) != 'null' THEN TRIM(BOTH '"' FROM ans.a::TEXT) ELSE NULL END,
        CASE WHEN q.type != 'short_answer' AND ans.a IS NOT NULL AND jsonb_typeof(ans.a) != 'null' THEN ans.a::INTEGER ELSE NULL END
      FROM public.questions q
      LEFT JOIN jsonb_to_recordset(p_answers) AS ans(q UUID, a JSONB) ON q.id = ans.q
      WHERE q.exam_id = p_exam_id;
    ELSE
      INSERT INTO public.student_answers (result_id, question_id, is_correct, selected_answer, selected_option)
      SELECT v_result_id, q.id,
        CASE 
          WHEN arr.val IS NULL OR jsonb_typeof(arr.val) = 'null' OR (jsonb_typeof(arr.val) = 'string' AND arr.val->>0 = '') THEN FALSE
          WHEN q.type = 'short_answer' THEN TRIM(LOWER(TRIM(BOTH '"' FROM arr.val::TEXT))) = TRIM(LOWER(q.correct_answer))
          ELSE arr.val::INTEGER = q.correct_option
        END,
        CASE WHEN q.type = 'short_answer' AND arr.val IS NOT NULL AND jsonb_typeof(arr.val) != 'null' THEN TRIM(BOTH '"' FROM arr.val::TEXT) ELSE NULL END,
        CASE WHEN q.type != 'short_answer' AND arr.val IS NOT NULL AND jsonb_typeof(arr.val) != 'null' THEN arr.val::INTEGER ELSE NULL END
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


-- ============================================================
-- STEP 3: GRANT permissions to authenticated users
-- ============================================================
GRANT EXECUTE ON FUNCTION public.check_exam_timing(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_exam_session_secure(UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.verify_exam_password_and_get_id(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.verify_exam_access(UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_shuffled_questions(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_student_exam_by_id(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_exam_leaderboard(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_global_leaderboard() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_teacher_dashboard_stats(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_teacher_students(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_exam_securely(UUID, JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_server_time() TO authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_login_email(TEXT) TO anon, authenticated;

-- Force-- Trigger NOTIFY to clear PostgREST cache
NOTIFY pgrst, 'reload schema';

-- ============================================================
-- STEP 4: Fix student_questions view security
-- ============================================================
ALTER VIEW public.student_questions SET (security_invoker = true);

REVOKE ALL ON public.student_questions FROM PUBLIC, anon;
GRANT SELECT ON public.student_questions TO authenticated;

-- Add RLS policy for students
DROP POLICY IF EXISTS "questions_student_read" ON public.questions;
CREATE POLICY "questions_student_read" ON public.questions
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.exam_sessions WHERE exam_sessions.exam_id = questions.exam_id AND exam_sessions.user_id = auth.uid())
    OR 
    EXISTS (SELECT 1 FROM public.results WHERE results.exam_id = questions.exam_id AND results.user_id = auth.uid())
  );

-- ============================================================
-- DONE. All 13 RPC functions are now clean with no conflicts.
-- ============================================================
