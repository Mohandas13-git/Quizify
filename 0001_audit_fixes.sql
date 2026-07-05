-- 0001_audit_fixes.sql
-- Run this script in the Supabase SQL Editor to apply security and performance fixes.

-- 1. Enable pgcrypto for hashing
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 2. Update existing plain-text passwords to bcrypt hashes
UPDATE public.exams 
SET exam_password = crypt(exam_password, gen_salt('bf')) 
WHERE exam_password IS NOT NULL 
  AND exam_password <> ''
  AND exam_password NOT LIKE '$2a$%';

-- 3. Create a trigger to hash exam_password on insert or update
CREATE OR REPLACE FUNCTION public.hash_exam_password()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.exam_password IS NOT NULL AND NEW.exam_password <> '' AND NEW.exam_password NOT LIKE '$2a$%' THEN
        NEW.exam_password = crypt(NEW.exam_password, gen_salt('bf'));
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS exam_password_trigger ON public.exams;
CREATE TRIGGER exam_password_trigger
BEFORE INSERT OR UPDATE ON public.exams
FOR EACH ROW
EXECUTE FUNCTION public.hash_exam_password();

-- 4. Replace verify_exam_password_and_get_id with atomic verify_and_get_exam
-- This resolves the TOCTOU race condition (HIGH 1) by returning the row directly.
DROP FUNCTION IF EXISTS public.verify_exam_password_and_get_id(TEXT);

CREATE OR REPLACE FUNCTION public.verify_and_get_exam(p_input TEXT)
RETURNS SETOF public.student_exams
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_input TEXT := trim(p_input);
BEGIN
    -- First try matching by exam_code (which doesn't use passwords)
    RETURN QUERY
    SELECT * FROM public.student_exams
    WHERE upper(exam_code) = upper(v_input) AND is_active = TRUE
    LIMIT 1;

    -- If no match found, try matching against exam_password using crypt()
    IF NOT FOUND THEN
        RETURN QUERY
        SELECT se.* FROM public.exams e
        JOIN public.student_exams se ON e.id = se.id
        WHERE e.exam_password IS NOT NULL 
          AND e.exam_password <> ''
          AND e.exam_password = crypt(v_input, e.exam_password)
          AND e.is_active = TRUE
        LIMIT 1;
    END IF;
END;
$$;
GRANT EXECUTE ON FUNCTION public.verify_and_get_exam(TEXT) TO authenticated;

-- 5. Fix verify_exam_access to use crypt()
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
  v_is_valid BOOLEAN;
BEGIN
  -- Check if the input matches exam_code OR hashed exam_password
  v_is_valid := EXISTS (
    SELECT 1 FROM public.exams
    WHERE id = p_exam_id
      AND is_active = TRUE
      AND (
        upper(exam_code) = upper(TRIM(p_input)) OR
        (exam_password IS NOT NULL AND exam_password <> '' AND exam_password = crypt(TRIM(p_input), exam_password))
      )
  );
  
  RETURN v_is_valid;
END;
$$;
