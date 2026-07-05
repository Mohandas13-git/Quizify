-- ================================================================
-- Migration: Add get_questions_for_review RPC
-- ================================================================
-- This function allows students who have ALREADY submitted an exam
-- to read the full question data (including correct answers) for
-- review purposes. This is safe because:
--   1. The student has already seen all questions during the exam
--   2. Their answers are already graded in student_answers
--   3. The UI only shows review after the exam is deactivated
-- ================================================================

CREATE OR REPLACE FUNCTION public.get_questions_for_review(p_exam_id UUID)
RETURNS TABLE (
  id UUID,
  exam_id UUID,
  question_text TEXT,
  options JSONB,
  correct_option INTEGER,
  correct_answer TEXT,
  type TEXT,
  marks INTEGER,
  order_index INTEGER,
  image_url TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  -- Only return questions if the student has already submitted this exam
  IF NOT EXISTS (
    SELECT 1 FROM public.results
    WHERE results.exam_id = p_exam_id
      AND results.user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'No result found for this exam';
  END IF;

  RETURN QUERY
  SELECT q.id, q.exam_id, q.question_text, q.options,
         q.correct_option, q.correct_answer, q.type,
         q.marks, q.order_index, q.image_url
  FROM public.questions q
  WHERE q.exam_id = p_exam_id
  ORDER BY q.order_index;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_questions_for_review(UUID) TO authenticated;
