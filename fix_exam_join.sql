-- ============================================================
-- FIX: Remove the bcrypt password hashing trigger
-- Run this ENTIRE script in the Supabase SQL Editor
-- ============================================================

-- 1. Drop the trigger that hashes passwords on INSERT/UPDATE
DROP TRIGGER IF EXISTS exam_password_trigger ON public.exams;

-- 2. Drop the hashing function itself
DROP FUNCTION IF EXISTS public.hash_exam_password();

-- 3. Clear ALL existing hashed passwords (they are bcrypt, irreversible)
--    Teachers will need to re-enter their exam passwords after this.
UPDATE public.exams SET exam_password = NULL WHERE exam_password LIKE '$2a$%';

-- 4. Verify: all passwords should now be NULL
SELECT id, title, exam_code, exam_password, is_active FROM public.exams ORDER BY created_at DESC;
