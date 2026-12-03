/*
  СХЕМА САЙТА «Квантовый кружок» — без демо-данных.

  Запускайте ВСЕГДА при деплое / обновлении БД (Supabase SQL Editor, Bolt и т.д.).
  Идемпотентно: повторный запуск безопасен.

  Демо-данные (опционально): supabase/demo/apply.sql
  Удалить демо:              supabase/demo/remove.sql
  Сбросить демо:             supabase/demo/reset.sql

  Сгенерировано: node scripts/build-schema.mjs
  Источник: supabase/migrations/ (все .sql по порядку)
*/


-- ══════════════════════════════════════════════════════════════
-- 20260524171843_001_quantum_school_schema.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Quantum School Database Schema

  1. New Tables
    - `courses` - Stores course information for quantum technology programs
      - `id` (uuid, primary key)
      - `title` (text) - Course name
      - `description` (text) - Course description
      - `duration` (text) - Course duration (e.g., "8 weeks")
      - `level` (text) - Difficulty level (Beginner, Intermediate, Advanced)
      - `price` (decimal) - Course price
      - `image_url` (text) - Course cover image from Pexels
      - `instructor_id` (uuid, foreign key) - Reference to instructor
      - `features` (jsonb) - List of course features
      - `created_at` (timestamp)
      - `is_active` (boolean) - Whether course is available
    
    - `instructors` - Stores instructor information
      - `id` (uuid, primary key)
      - `name` (text) - Instructor name
      - `title` (text) - Professional title
      - `bio` (text) - Short biography
      - `image_url` (text) - Profile photo from Pexels
      - `specialization` (text) - Area of expertise
      - `created_at` (timestamp)
    
    - `testimonials` - Stores student testimonials
      - `id` (uuid, primary key)
      - `name` (text) - Student name
      - `role` (text) - Student role/background
      - `content` (text) - Testimonial text
      - `avatar_url` (text) - Student photo from Pexels
      - `rating` (integer) - Star rating (1-5)
      - `created_at` (timestamp)
    
    - `enrollments` - Stores course enrollment requests
      - `id` (uuid, primary key)
      - `name` (text) - Student name
      - `email` (text) - Contact email
      - `phone` (text) - Contact phone
      - `course_id` (uuid, foreign key) - Reference to course
      - `message` (text) - Optional message
      - `status` (text) - Enrollment status (pending, approved, rejected)
      - `created_at` (timestamp)

  2. Security
    - Enable RLS on all tables
    - Public read access for courses, instructors, testimonials
    - Public insert access for enrollments (registration form)
    - No update/delete policies for public access

  3. Important Notes
    - All tables use UUID primary keys
    - Timestamps track creation time
    - RLS policies allow public access to display data
    - Enrollment submissions are public, status management requires authentication
*/

-- Create instructors table
CREATE TABLE IF NOT EXISTS instructors (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  title text NOT NULL,
  bio text NOT NULL,
  image_url text NOT NULL,
  specialization text NOT NULL,
  created_at timestamptz DEFAULT now()
);

-- Create courses table
CREATE TABLE IF NOT EXISTS courses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text NOT NULL,
  duration text NOT NULL,
  level text NOT NULL,
  price decimal(10,2) NOT NULL DEFAULT 0,
  image_url text NOT NULL,
  instructor_id uuid REFERENCES instructors(id) ON DELETE SET NULL,
  features jsonb DEFAULT '[]'::jsonb,
  created_at timestamptz DEFAULT now(),
  is_active boolean DEFAULT true
);

-- Create testimonials table
CREATE TABLE IF NOT EXISTS testimonials (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  role text NOT NULL,
  content text NOT NULL,
  avatar_url text NOT NULL,
  rating integer DEFAULT 5 CHECK (rating >= 1 AND rating <= 5),
  created_at timestamptz DEFAULT now()
);

-- Create enrollments table
CREATE TABLE IF NOT EXISTS enrollments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  email text NOT NULL,
  phone text,
  course_id uuid REFERENCES courses(id) ON DELETE SET NULL,
  message text,
  status text DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  created_at timestamptz DEFAULT now()
);

-- Enable RLS on all tables
ALTER TABLE instructors ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE testimonials ENABLE ROW LEVEL SECURITY;
ALTER TABLE enrollments ENABLE ROW LEVEL SECURITY;

-- RLS Policies for instructors (public read only)
DROP POLICY IF EXISTS "Public can view instructors" ON instructors;
CREATE POLICY "Public can view instructors" ON instructors FOR SELECT
  TO public
  USING (true);

-- RLS Policies for courses (public read only for active courses)
DROP POLICY IF EXISTS "Public can view active courses" ON courses;
CREATE POLICY "Public can view active courses" ON courses FOR SELECT
  TO public
  USING (is_active = true);

-- RLS Policies for testimonials (public read only)
DROP POLICY IF EXISTS "Public can view testimonials" ON testimonials;
CREATE POLICY "Public can view testimonials" ON testimonials FOR SELECT
  TO public
  USING (true);

-- RLS Policies for enrollments (public insert, no read/update/delete for public)
DROP POLICY IF EXISTS "Public can submit enrollments" ON enrollments;
CREATE POLICY "Public can submit enrollments" ON enrollments FOR INSERT
  TO public
  WITH CHECK (true);

-- Преподавателей и контент главной добавляют через админку (SiteContentTab), не через schema.sql.

-- ══════════════════════════════════════════════════════════════
-- 20260524182508_002_user_dashboard.sql
-- ══════════════════════════════════════════════════════════════

/*
  # User Dashboard Schema

  Creates tables for the participant personal cabinet:

  1. New Tables
    - `user_profiles` — extended profile (display name, avatar, enrolled course)
    - `schedule_items` — lessons/events with date, time, title, type, status
    - `course_progress` — per-module progress for each enrolled user
    - `achievements` — badges/achievements earned by users

  2. Security
    - RLS enabled on all tables
    - Users can only read/write their own data
*/

-- User profiles (extends auth.users)
CREATE TABLE IF NOT EXISTS user_profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name text NOT NULL DEFAULT '',
  avatar_url text DEFAULT '',
  enrolled_course_id uuid REFERENCES courses(id),
  bio text DEFAULT '',
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can read own profile" ON user_profiles;
CREATE POLICY "Users can read own profile" ON user_profiles FOR SELECT
  TO authenticated
  USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can insert own profile" ON user_profiles;
CREATE POLICY "Users can insert own profile" ON user_profiles FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON user_profiles;
CREATE POLICY "Users can update own profile" ON user_profiles FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- Schedule items
CREATE TABLE IF NOT EXISTS schedule_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL,
  description text DEFAULT '',
  event_type text NOT NULL DEFAULT 'lesson' CHECK (event_type IN ('lesson', 'webinar', 'homework', 'exam', 'consultation')),
  status text NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'completed', 'missed', 'cancelled')),
  scheduled_at timestamptz NOT NULL,
  duration_minutes int NOT NULL DEFAULT 60,
  meeting_url text DEFAULT '',
  created_at timestamptz DEFAULT now()
);

ALTER TABLE schedule_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can read own schedule" ON schedule_items;
CREATE POLICY "Users can read own schedule" ON schedule_items FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own schedule" ON schedule_items;
CREATE POLICY "Users can insert own schedule" ON schedule_items FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own schedule" ON schedule_items;
CREATE POLICY "Users can update own schedule" ON schedule_items FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Course progress (per module)
CREATE TABLE IF NOT EXISTS course_progress (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id uuid NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  module_title text NOT NULL,
  module_index int NOT NULL DEFAULT 0,
  completed boolean NOT NULL DEFAULT false,
  score int DEFAULT NULL CHECK (score IS NULL OR (score >= 0 AND score <= 100)),
  completed_at timestamptz DEFAULT NULL,
  created_at timestamptz DEFAULT now(),
  UNIQUE(user_id, course_id, module_index)
);

ALTER TABLE course_progress ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can read own progress" ON course_progress;
CREATE POLICY "Users can read own progress" ON course_progress FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own progress" ON course_progress;
CREATE POLICY "Users can insert own progress" ON course_progress FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own progress" ON course_progress;
CREATE POLICY "Users can update own progress" ON course_progress FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Achievements
CREATE TABLE IF NOT EXISTS achievements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL,
  description text DEFAULT '',
  icon text NOT NULL DEFAULT 'award',
  earned_at timestamptz DEFAULT now()
);

ALTER TABLE achievements ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can read own achievements" ON achievements;
CREATE POLICY "Users can read own achievements" ON achievements FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

-- INSERT только через award_achievement (раздел «Достижения»); клиентам запрещено.

-- Seed demo data function (called after user registers)
-- When a new user registers we auto-create their profile
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger AS $$
BEGIN
  INSERT INTO public.user_profiles (id, display_name)
  VALUES (new.id, COALESCE(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)));
  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- ══════════════════════════════════════════════════════════════
-- 20260526205007_003_instructor_role.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Add role field to instructors table

  1. Changes
    - `instructors` table: add `role` column with values 'lecturer' | 'seminar'
    - Default existing instructors to 'lecturer'
*/

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'instructors' AND column_name = 'role'
  ) THEN
    ALTER TABLE instructors ADD COLUMN role text NOT NULL DEFAULT 'lecturer'
      CHECK (role IN ('lecturer', 'seminar'));
  END IF;
END $$;

-- ══════════════════════════════════════════════════════════════
-- 20260526210543_004_instructor_specializations_array.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Add specializations array to instructors

  ## Summary
  Adds support for multiple specializations per instructor.

  ## Changes
  - New column `specializations` (text[]) added to `instructors` table
  - Existing `specialization` values migrated into the new array column
  - Dr. Андрей Стрельцов gets a second specialization "Квантовые вычисления"
  - Old `specialization` column kept for backwards compatibility but array is now primary

  ## Notes
  - No data is lost — existing values are preserved in the new array
*/

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'instructors' AND column_name = 'specializations'
  ) THEN
    ALTER TABLE instructors ADD COLUMN specializations text[] NOT NULL DEFAULT '{}';
  END IF;
END $$;

-- Migrate existing single specialization into array
UPDATE instructors
SET specializations = ARRAY[specialization]
WHERE specializations = '{}' AND specialization IS NOT NULL AND specialization != '';

-- Add second specialization for Dr. Андрей Стрельцов
UPDATE instructors
SET specializations = ARRAY['Нелинейная и квантовая оптика', 'Квантовые вычисления']
WHERE id = 'e8a236f5-5ad5-4040-88bd-95ac5b2efb18';

-- Also update specialization text field for consistency
UPDATE instructors
SET specialization = 'Нелинейная и квантовая оптика'
WHERE id = 'e8a236f5-5ad5-4040-88bd-95ac5b2efb18';

-- ══════════════════════════════════════════════════════════════
-- 20260526211906_005_add_sort_order_to_instructors.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Add sort_order to instructors

  1. Changes
    - Add `sort_order` integer column to `instructors` table with default 0
    - Set sort order: Дарья Сокол = 1, Dr. Дмитрий = 2, Dr. Елена = 3 (last)
*/

ALTER TABLE instructors ADD COLUMN IF NOT EXISTS sort_order integer DEFAULT 0;

UPDATE instructors SET sort_order = 1 WHERE id = '4d6f4b0b-9b26-48f7-9a09-376466467bca';
UPDATE instructors SET sort_order = 2 WHERE id = 'e8a236f5-5ad5-4040-88bd-95ac5b2efb18';
UPDATE instructors SET sort_order = 3 WHERE id = 'e0608e84-bea0-4a18-b2e9-9f5e122ee242';

-- ══════════════════════════════════════════════════════════════
-- 20260529200339_006_essay_submissions.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Essay Submissions

  1. New Tables
    - `essay_submissions`
      - `id` (uuid, primary key)
      - `user_id` (uuid, references auth.users)
      - `file_path` (text) — path inside the essay-uploads storage bucket
      - `status` (text) — 'submitted' | 'reviewed' | 'accepted' | 'rejected'
      - `submitted_at` (timestamptz)
      - `created_at` (timestamptz)

  2. Storage
    - Creates the `essay-uploads` bucket (private)
    - Creates the `avatars` bucket (public, one file per user in `{user_id}/`)

  3. Security
    - RLS enabled on essay_submissions
    - Users can insert/select their own submission
    - Storage policies: users can upload to their own folder
*/

CREATE TABLE IF NOT EXISTS essay_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  file_path text NOT NULL,
  status text NOT NULL DEFAULT 'submitted',
  submitted_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE essay_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can insert own essay" ON essay_submissions;
CREATE POLICY "Users can insert own essay" ON essay_submissions FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can select own essay" ON essay_submissions;
CREATE POLICY "Users can select own essay" ON essay_submissions FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own essay" ON essay_submissions;
CREATE POLICY "Users can update own essay" ON essay_submissions FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Storage bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('essay-uploads', 'essay-uploads', false)
ON CONFLICT (id) DO NOTHING;

-- Storage policies
DROP POLICY IF EXISTS "Users upload to own folder" ON storage.objects;
CREATE POLICY "Users upload to own folder" ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'essay-uploads'
    AND (storage.foldername(name))[1] = 'essays'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users read own files" ON storage.objects;
CREATE POLICY "Users read own files" ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'essay-uploads'
    AND (storage.foldername(name))[1] = 'essays'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users update own files" ON storage.objects;
CREATE POLICY "Users update own files" ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'essay-uploads'
    AND (storage.foldername(name))[1] = 'essays'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

-- User avatars (public bucket, one folder per user)
INSERT INTO storage.buckets (id, name, public)
VALUES ('avatars', 'avatars', true)
ON CONFLICT (id) DO NOTHING;

-- Bucket public=true: прямой URL (/object/public/avatars/…) работает без SELECT-политики.
-- Намеренно нет политики «read all avatars» — иначе любой может листить bucket через API.

DROP POLICY IF EXISTS "Public read avatars" ON storage.objects;

DROP POLICY IF EXISTS "Users read own avatar" ON storage.objects;
CREATE POLICY "Users read own avatar" ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'avatars'
    AND split_part(name, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users upload own avatar" ON storage.objects;
CREATE POLICY "Users upload own avatar" ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'avatars'
    AND auth.role() = 'authenticated'
    AND split_part(name, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users update own avatar" ON storage.objects;
CREATE POLICY "Users update own avatar" ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'avatars'
    AND split_part(name, '/', 1) = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'avatars'
    AND split_part(name, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users delete own avatar" ON storage.objects;
CREATE POLICY "Users delete own avatar" ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'avatars'
    AND split_part(name, '/', 1) = auth.uid()::text
  );

-- ══════════════════════════════════════════════════════════════
-- 20260529202102_007_security_fixes.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Security Fixes

  1. Fix mutable search_path on handle_new_user function
     - Recreate the function with SET search_path = '' and fully qualified table names
     - This prevents search_path injection attacks

  2. Revoke EXECUTE on handle_new_user from anon and authenticated roles
     - The function is a trigger, it should only be callable by the system (postgres role)
     - Public roles should not be able to call it directly via RPC

  3. Fix RLS policy on enrollments INSERT
     - Replace the always-true WITH CHECK (true) with a meaningful check
     - Validate that required fields are non-empty to prevent junk submissions
     - The enrollment form is public (no auth required) but we add field validation
*/

-- 1. Recreate handle_new_user with fixed search_path and fully qualified names
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.user_profiles (id, display_name)
  VALUES (
    new.id,
    COALESCE(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1))
  );
  RETURN new;
END;
$$;

-- 2. Revoke EXECUTE from anon and authenticated (trigger functions should only run as system)
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM public;

-- 3. Drop the overly permissive enrollments INSERT policy
DROP POLICY IF EXISTS "Public can submit enrollments" ON public.enrollments;

-- Recreate with meaningful validation: name and email must be non-empty strings
DROP POLICY IF EXISTS "Public can submit enrollments" ON public.enrollments;
CREATE POLICY "Public can submit enrollments" ON public.enrollments FOR INSERT
  TO public
  WITH CHECK (
    name IS NOT NULL AND length(trim(name)) > 0
    AND email IS NOT NULL AND length(trim(email)) > 0
    AND email LIKE '%@%'
  );

-- ══════════════════════════════════════════════════════════════
-- 20260618210000_008_mvp_roles_groups.sql
-- ══════════════════════════════════════════════════════════════

/*
  # MVP: Roles, enrollment status, groups

  - user_profiles: role, is_enrolled, selection stage statuses/scores
  - groups + group_members (one group per student)
  - RLS helpers for staff access
*/

-- ── Profile extensions ──────────────────────────────────────

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS role text NOT NULL DEFAULT 'student'
    CHECK (role IN ('superadmin', 'admin', 'student'));

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS is_enrolled boolean NOT NULL DEFAULT false;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage1_status text NOT NULL DEFAULT 'pending'
    CHECK (stage1_status IN ('pending', 'submitted', 'passed', 'failed'));

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage2_status text NOT NULL DEFAULT 'pending'
    CHECK (stage2_status IN ('pending', 'submitted', 'passed', 'failed'));

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage1_score smallint
    CHECK (stage1_score IS NULL OR (stage1_score >= 0 AND stage1_score <= 10));

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage2_score smallint
    CHECK (stage2_score IS NULL OR (stage2_score >= 0 AND stage2_score <= 10));

-- ── Groups ────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS public.groups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  group_type text NOT NULL CHECK (group_type IN ('enrolled', 'teacher')),
  teacher_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.group_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id)
);

ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_members ENABLE ROW LEVEL SECURITY;

-- ── Private schema: RLS-хелперы (не в Exposed Schemas → нет /rest/v1/rpc/…) ──
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated;

-- ── RLS helpers ─────────────────────────────────────────────

CREATE OR REPLACE FUNCTION private.is_staff()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_profiles
    WHERE id = auth.uid() AND role IN ('admin', 'superadmin')
  );
$$;

CREATE OR REPLACE FUNCTION private.is_superadmin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_profiles
    WHERE id = auth.uid() AND role = 'superadmin'
  );
$$;

-- Для интерфейса кабинета: совпадает с private.is_superadmin() и с allowlist-синхронизацией роли.
CREATE OR REPLACE FUNCTION public.current_user_is_superadmin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_profiles
    WHERE id = auth.uid() AND role = 'superadmin'
  );
$$;

REVOKE ALL ON FUNCTION public.current_user_is_superadmin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.current_user_is_superadmin() TO authenticated;

-- ── user_profiles policies ────────────────────────────────────

DROP POLICY IF EXISTS "Staff can read all profiles" ON public.user_profiles;
DROP POLICY IF EXISTS "Staff can read all profiles" ON public.user_profiles;
CREATE POLICY "Staff can read all profiles" ON public.user_profiles FOR SELECT
  TO authenticated
  USING (private.is_staff());

DROP POLICY IF EXISTS "Staff can update student profiles" ON public.user_profiles;
DROP POLICY IF EXISTS "Staff can update student profiles" ON public.user_profiles;
CREATE POLICY "Staff can update student profiles" ON public.user_profiles FOR UPDATE
  TO authenticated
  USING (private.is_staff())
  WITH CHECK (private.is_staff());

-- ── groups policies ───────────────────────────────────────────

DROP POLICY IF EXISTS "Staff can read groups" ON public.groups;
CREATE POLICY "Staff can read groups" ON public.groups FOR SELECT
  TO authenticated
  USING (private.is_staff());

DROP POLICY IF EXISTS "Superadmin manages groups" ON public.groups;
CREATE POLICY "Superadmin manages groups" ON public.groups FOR INSERT
  TO authenticated
  WITH CHECK (private.is_superadmin());

DROP POLICY IF EXISTS "Superadmin updates groups" ON public.groups;
CREATE POLICY "Superadmin updates groups" ON public.groups FOR UPDATE
  TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

DROP POLICY IF EXISTS "Superadmin deletes groups" ON public.groups;
CREATE POLICY "Superadmin deletes groups" ON public.groups FOR DELETE
  TO authenticated
  USING (private.is_superadmin());

DROP POLICY IF EXISTS "Staff read group members" ON public.group_members;
CREATE POLICY "Staff read group members" ON public.group_members FOR SELECT
  TO authenticated
  USING (private.is_staff());

DROP POLICY IF EXISTS "Staff manage group members" ON public.group_members;
CREATE POLICY "Staff manage group members" ON public.group_members FOR INSERT
  TO authenticated
  WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Staff update group members" ON public.group_members;
CREATE POLICY "Staff update group members" ON public.group_members FOR UPDATE
  TO authenticated
  USING (private.is_staff())
  WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Staff remove group members" ON public.group_members;
CREATE POLICY "Staff remove group members" ON public.group_members FOR DELETE
  TO authenticated
  USING (private.is_staff());

-- ── Default enrolled group ────────────────────────────────────

INSERT INTO public.groups (name, group_type)
SELECT 'Зачисленные', 'enrolled'
WHERE NOT EXISTS (
  SELECT 1 FROM public.groups WHERE group_type = 'enrolled'
);

-- ── Auto profile on signup ────────────────────────────────────

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.user_profiles (id, display_name, role)
  VALUES (
    new.id,
    COALESCE(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    COALESCE(new.raw_user_meta_data->>'role', 'student')
  );
  RETURN new;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM public;

-- ══════════════════════════════════════════════════════════════
-- 20260618220000_009_privacy_consent.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Privacy consent and enrollment fields

  - city, grade on enrollments
  - privacy consent tracking on enrollments and user_profiles
  - RLS: require consent on public enrollment insert
*/

ALTER TABLE public.enrollments
  ADD COLUMN IF NOT EXISTS city text,
  ADD COLUMN IF NOT EXISTS grade text,
  ADD COLUMN IF NOT EXISTS privacy_consent boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS privacy_consent_at timestamptz,
  ADD COLUMN IF NOT EXISTS privacy_policy_version text,
  ADD COLUMN IF NOT EXISTS parental_confirm boolean NOT NULL DEFAULT false;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS privacy_consent_at timestamptz,
  ADD COLUMN IF NOT EXISTS privacy_policy_version text;

DROP POLICY IF EXISTS "Public can submit enrollments" ON public.enrollments;

DROP POLICY IF EXISTS "Public can submit enrollments" ON public.enrollments;
CREATE POLICY "Public can submit enrollments" ON public.enrollments FOR INSERT
  TO public
  WITH CHECK (
    name IS NOT NULL AND length(trim(name)) > 0
    AND email IS NOT NULL AND length(trim(email)) > 0
    AND email LIKE '%@%'
    AND privacy_consent = true
    AND parental_confirm = true
    AND privacy_consent_at IS NOT NULL
    AND privacy_policy_version IS NOT NULL
  );

-- ══════════════════════════════════════════════════════════════
-- 20260618230000_010_admin_improvements.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Admin panel improvements

  - email on user_profiles (for staff student list)
  - staff can only UPDATE student profiles (not other staff)
  - staff can read enrollments
*/

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS email text;

UPDATE public.user_profiles p
SET email = u.email
FROM auth.users u
WHERE p.id = u.id AND (p.email IS NULL OR p.email = '');

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.user_profiles (id, display_name, role, email)
  VALUES (
    new.id,
    COALESCE(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    COALESCE(new.raw_user_meta_data->>'role', 'student'),
    new.email
  );
  RETURN new;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM public;

DROP POLICY IF EXISTS "Staff can update student profiles" ON public.user_profiles;

DROP POLICY IF EXISTS "Staff can update student profiles" ON public.user_profiles;
CREATE POLICY "Staff can update student profiles" ON public.user_profiles FOR UPDATE
  TO authenticated
  USING (private.is_staff() AND role = 'student')
  WITH CHECK (private.is_staff() AND role = 'student');

DROP POLICY IF EXISTS "Staff can read enrollments" ON public.enrollments;
DROP POLICY IF EXISTS "Staff can read enrollments" ON public.enrollments;
CREATE POLICY "Staff can read enrollments" ON public.enrollments FOR SELECT
  TO authenticated
  USING (private.is_staff());

-- Admins see only their teacher groups; superadmins see all
DROP POLICY IF EXISTS "Staff can read groups" ON public.groups;
DROP POLICY IF EXISTS "Staff can read groups" ON public.groups;
CREATE POLICY "Staff can read groups" ON public.groups FOR SELECT
  TO authenticated
  USING (
    private.is_superadmin()
    OR (private.is_staff() AND group_type = 'enrolled')
    OR (private.is_staff() AND group_type = 'teacher' AND teacher_id = auth.uid())
  );

-- Admins can create/update teacher groups assigned to themselves
DROP POLICY IF EXISTS "Superadmin manages groups" ON public.groups;
DROP POLICY IF EXISTS "Staff create teacher groups" ON public.groups;
CREATE POLICY "Staff create teacher groups" ON public.groups FOR INSERT
  TO authenticated
  WITH CHECK (
    private.is_superadmin()
    OR (private.is_staff() AND group_type = 'teacher' AND teacher_id = auth.uid())
  );

DROP POLICY IF EXISTS "Superadmin updates groups" ON public.groups;
DROP POLICY IF EXISTS "Staff update groups" ON public.groups;
CREATE POLICY "Staff update groups" ON public.groups FOR UPDATE
  TO authenticated
  USING (
    private.is_superadmin()
    OR (teacher_id = auth.uid() AND group_type = 'teacher')
  )
  WITH CHECK (
    private.is_superadmin()
    OR (teacher_id = auth.uid() AND group_type = 'teacher')
  );

DROP POLICY IF EXISTS "Superadmin deletes groups" ON public.groups;
DROP POLICY IF EXISTS "Staff delete groups" ON public.groups;
CREATE POLICY "Staff delete groups" ON public.groups FOR DELETE
  TO authenticated
  USING (
    private.is_superadmin()
    OR (teacher_id = auth.uid() AND group_type = 'teacher')
  );

-- ══════════════════════════════════════════════════════════════
-- 20260618240000_011_bootstrap_first_admin.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Bootstrap: first registered user becomes superadmin
*/

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_role text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.user_profiles WHERE role = 'superadmin') THEN
    v_role := 'superadmin';
  ELSE
    v_role := COALESCE(new.raw_user_meta_data->>'role', 'student');
  END IF;

  INSERT INTO public.user_profiles (id, display_name, role, email)
  VALUES (
    new.id,
    COALESCE(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    v_role,
    new.email
  );
  RETURN new;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon, authenticated, public;

CREATE OR REPLACE FUNCTION public.needs_setup()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT NOT EXISTS (SELECT 1 FROM public.user_profiles WHERE role = 'superadmin');
$$;

REVOKE EXECUTE ON FUNCTION public.needs_setup() FROM PUBLIC;

-- ══════════════════════════════════════════════════════════════
-- 20260619000000_012_schedule_events.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Расписание: общие события курса (лекции, семинары)

  Запустите в Supabase SQL Editor, если проект уже создан через apply_all.sql.
*/

CREATE TABLE IF NOT EXISTS public.schedule_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text NOT NULL DEFAULT '',
  event_type text NOT NULL DEFAULT 'lecture'
    CHECK (event_type IN ('lecture', 'seminar', 'webinar', 'homework', 'exam', 'consultation')),
  scheduled_at timestamptz NOT NULL,
  duration_minutes int NOT NULL DEFAULT 60 CHECK (duration_minutes > 0 AND duration_minutes <= 480),
  meeting_url text NOT NULL DEFAULT '',
  group_id uuid REFERENCES public.groups(id) ON DELETE SET NULL,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.schedule_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff read schedule events" ON public.schedule_events;
DROP POLICY IF EXISTS "Staff read schedule events" ON public.schedule_events;
CREATE POLICY "Staff read schedule events" ON public.schedule_events
  FOR SELECT TO authenticated USING (private.is_staff());

DROP POLICY IF EXISTS "Staff insert schedule events" ON public.schedule_events;
DROP POLICY IF EXISTS "Staff insert schedule events" ON public.schedule_events;
CREATE POLICY "Staff insert schedule events" ON public.schedule_events
  FOR INSERT TO authenticated WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Staff update schedule events" ON public.schedule_events;
DROP POLICY IF EXISTS "Staff update schedule events" ON public.schedule_events;
CREATE POLICY "Staff update schedule events" ON public.schedule_events
  FOR UPDATE TO authenticated USING (private.is_staff()) WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Staff delete schedule events" ON public.schedule_events;
DROP POLICY IF EXISTS "Staff delete schedule events" ON public.schedule_events;
CREATE POLICY "Staff delete schedule events" ON public.schedule_events
  FOR DELETE TO authenticated USING (private.is_staff());

DROP POLICY IF EXISTS "Enrolled students read schedule events" ON public.schedule_events;
DROP POLICY IF EXISTS "Enrolled students read schedule events" ON public.schedule_events;
CREATE POLICY "Enrolled students read schedule events" ON public.schedule_events
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles
      WHERE id = auth.uid() AND is_enrolled = true
    )
    AND (
      group_id IS NULL
      OR EXISTS (
        SELECT 1 FROM public.group_members gm
        WHERE gm.user_id = auth.uid() AND gm.group_id = schedule_events.group_id
      )
    )
  );

CREATE INDEX IF NOT EXISTS idx_schedule_events_scheduled_at ON public.schedule_events (scheduled_at);
CREATE INDEX IF NOT EXISTS idx_schedule_events_group_id ON public.schedule_events (group_id);

-- ══════════════════════════════════════════════════════════════
-- 20260619100000_013_homework_learning.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Домашние задания, прогресс, достижения (фаза 5)

  Запустите в Supabase SQL Editor после миграции schedule_events.
*/

CREATE TABLE IF NOT EXISTS public.homework_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  lesson_summary text NOT NULL DEFAULT '',
  materials text NOT NULL DEFAULT '',
  tasks text NOT NULL DEFAULT '',
  external_url text NOT NULL DEFAULT '',
  due_at timestamptz,
  schedule_event_id uuid REFERENCES public.schedule_events(id) ON DELETE SET NULL,
  group_id uuid REFERENCES public.groups(id) ON DELETE SET NULL,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  is_published boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.homework_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  assignment_id uuid NOT NULL REFERENCES public.homework_assignments(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  answer_text text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'submitted', 'graded')),
  score smallint CHECK (score IS NULL OR (score >= 0 AND score <= 10)),
  feedback text NOT NULL DEFAULT '',
  graded_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  submitted_at timestamptz,
  graded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (assignment_id, user_id)
);

ALTER TABLE public.homework_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.homework_submissions ENABLE ROW LEVEL SECURITY;

-- Assignments: staff full access
DROP POLICY IF EXISTS "Staff read homework assignments" ON public.homework_assignments;
DROP POLICY IF EXISTS "Staff read homework assignments" ON public.homework_assignments;
CREATE POLICY "Staff read homework assignments" ON public.homework_assignments
  FOR SELECT TO authenticated USING (private.is_staff());

DROP POLICY IF EXISTS "Staff insert homework assignments" ON public.homework_assignments;
DROP POLICY IF EXISTS "Staff insert homework assignments" ON public.homework_assignments;
CREATE POLICY "Staff insert homework assignments" ON public.homework_assignments
  FOR INSERT TO authenticated WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Staff update homework assignments" ON public.homework_assignments;
DROP POLICY IF EXISTS "Staff update homework assignments" ON public.homework_assignments;
CREATE POLICY "Staff update homework assignments" ON public.homework_assignments
  FOR UPDATE TO authenticated USING (private.is_staff()) WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Staff delete homework assignments" ON public.homework_assignments;
DROP POLICY IF EXISTS "Staff delete homework assignments" ON public.homework_assignments;
CREATE POLICY "Staff delete homework assignments" ON public.homework_assignments
  FOR DELETE TO authenticated USING (private.is_staff());

DROP POLICY IF EXISTS "Enrolled students read homework assignments" ON public.homework_assignments;
DROP POLICY IF EXISTS "Enrolled students read homework assignments" ON public.homework_assignments;
CREATE POLICY "Enrolled students read homework assignments" ON public.homework_assignments
  FOR SELECT TO authenticated
  USING (
    is_published = true
    AND EXISTS (
      SELECT 1 FROM public.user_profiles
      WHERE id = auth.uid() AND is_enrolled = true
    )
    AND (
      group_id IS NULL
      OR EXISTS (
        SELECT 1 FROM public.group_members gm
        WHERE gm.user_id = auth.uid() AND gm.group_id = homework_assignments.group_id
      )
    )
  );

-- Submissions: staff read/update all
DROP POLICY IF EXISTS "Staff read homework submissions" ON public.homework_submissions;
DROP POLICY IF EXISTS "Staff read homework submissions" ON public.homework_submissions;
CREATE POLICY "Staff read homework submissions" ON public.homework_submissions
  FOR SELECT TO authenticated USING (private.is_staff());

DROP POLICY IF EXISTS "Staff update homework submissions" ON public.homework_submissions;
DROP POLICY IF EXISTS "Staff update homework submissions" ON public.homework_submissions;
CREATE POLICY "Staff update homework submissions" ON public.homework_submissions
  FOR UPDATE TO authenticated USING (private.is_staff()) WITH CHECK (private.is_staff());

-- Submissions: students own
DROP POLICY IF EXISTS "Students read own submissions" ON public.homework_submissions;
DROP POLICY IF EXISTS "Students read own submissions" ON public.homework_submissions;
CREATE POLICY "Students read own submissions" ON public.homework_submissions
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Students insert own submissions" ON public.homework_submissions;
DROP POLICY IF EXISTS "Students insert own submissions" ON public.homework_submissions;
CREATE POLICY "Students insert own submissions" ON public.homework_submissions
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Students update own draft submissions" ON public.homework_submissions;
DROP POLICY IF EXISTS "Students update own draft submissions" ON public.homework_submissions;
CREATE POLICY "Students update own draft submissions" ON public.homework_submissions
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_id AND status IN ('draft', 'submitted'))
  WITH CHECK (auth.uid() = user_id);

-- Progress: staff can read/update for enrolled students
DROP POLICY IF EXISTS "Staff read course progress" ON public.course_progress;
DROP POLICY IF EXISTS "Staff read course progress" ON public.course_progress;
CREATE POLICY "Staff read course progress" ON public.course_progress
  FOR SELECT TO authenticated USING (private.is_staff());

DROP POLICY IF EXISTS "Staff manage course progress" ON public.course_progress;
DROP POLICY IF EXISTS "Staff manage course progress" ON public.course_progress;
CREATE POLICY "Staff manage course progress" ON public.course_progress
  FOR ALL TO authenticated USING (private.is_staff()) WITH CHECK (private.is_staff());

-- Achievements: staff can award
DROP POLICY IF EXISTS "Staff read achievements" ON public.achievements;
DROP POLICY IF EXISTS "Staff read achievements" ON public.achievements;
CREATE POLICY "Staff read achievements" ON public.achievements
  FOR SELECT TO authenticated USING (private.is_staff());

CREATE INDEX IF NOT EXISTS idx_homework_assignments_due_at ON public.homework_assignments (due_at);
CREATE INDEX IF NOT EXISTS idx_homework_submissions_assignment ON public.homework_submissions (assignment_id);
CREATE INDEX IF NOT EXISTS idx_homework_submissions_user ON public.homework_submissions (user_id);
CREATE INDEX IF NOT EXISTS idx_homework_submissions_status ON public.homework_submissions (status);

-- ══════════════════════════════════════════════════════════════
-- 20260619120000_014_teacher_applications.sql
-- ══════════════════════════════════════════════════════════════

/*
  Заявки преподавателей + отметки прохождения отбора
*/

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS teacher_application boolean NOT NULL DEFAULT false;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage1_submitted_at timestamptz;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage2_submitted_at timestamptz;

DROP POLICY IF EXISTS "Users update own selection progress" ON public.user_profiles;
DROP POLICY IF EXISTS "Users update own selection progress" ON public.user_profiles;
CREATE POLICY "Users update own selection progress" ON public.user_profiles
  FOR UPDATE TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Superadmin update roles" ON public.user_profiles;
DROP POLICY IF EXISTS "Superadmin update roles" ON public.user_profiles;
CREATE POLICY "Superadmin update roles" ON public.user_profiles
  FOR UPDATE TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

-- ══════════════════════════════════════════════════════════════
-- 20260619130000_015_profile_application_fields.sql
-- ══════════════════════════════════════════════════════════════

/*
  Город, школа, класс в профиле ученика (из формы заявки)
*/

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS city text;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS school text;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS grade text;

UPDATE public.user_profiles up
SET
  city = COALESCE(up.city, e.city),
  grade = COALESCE(up.grade, e.grade)
FROM public.enrollments e
WHERE up.email = e.email;

-- ══════════════════════════════════════════════════════════════
-- 20260619140000_016_selection_tracking.sql
-- ══════════════════════════════════════════════════════════════

/*
  Просмотр этапов отбора + явный отказ в зачислении
*/

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage1_viewed_at timestamptz;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS stage2_viewed_at timestamptz;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS selection_rejected boolean NOT NULL DEFAULT false;

-- Лист ожидания — третье решение рядом с зачислением и отказом: места пока
-- не дали, но и не отказали. Ставит его, как и остальные решения, только
-- staff (см. guard_user_profile_update).
ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS selection_waitlisted boolean NOT NULL DEFAULT false;

-- ══════════════════════════════════════════════════════════════
-- 20260619150000_017_selection_stage_config.sql
-- ══════════════════════════════════════════════════════════════

-- Публикуемые ссылки на форму эссе и контест этапа 2

CREATE TABLE IF NOT EXISTS public.selection_stage_config (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  essay_form_id text NOT NULL DEFAULT '',
  essay_published boolean NOT NULL DEFAULT false,
  questionnaire_form_id text NOT NULL DEFAULT '',
  questionnaire_published boolean NOT NULL DEFAULT false,
  contest_url text NOT NULL DEFAULT '',
  contest_published boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);

INSERT INTO public.selection_stage_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.selection_stage_config ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authenticated read selection config" ON public.selection_stage_config;
DROP POLICY IF EXISTS "Authenticated read selection config" ON public.selection_stage_config;
CREATE POLICY "Authenticated read selection config" ON public.selection_stage_config
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Superadmin manage selection config" ON public.selection_stage_config;
DROP POLICY IF EXISTS "Superadmin manage selection config" ON public.selection_stage_config;
CREATE POLICY "Superadmin manage selection config" ON public.selection_stage_config
  FOR ALL TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

-- ══════════════════════════════════════════════════════════════
-- 20260620120000_019_group_teachers.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Несколько преподавателей на учебную группу

  - group_teachers: many-to-many groups ↔ admins
  - RLS: суперадмин — все группы; админ — только назначенные
*/

CREATE TABLE IF NOT EXISTS public.group_teachers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (group_id, user_id)
);

ALTER TABLE public.group_teachers ENABLE ROW LEVEL SECURITY;

INSERT INTO public.group_teachers (group_id, user_id)
SELECT g.id, g.teacher_id
FROM public.groups g
WHERE g.group_type = 'teacher' AND g.teacher_id IS NOT NULL
ON CONFLICT (group_id, user_id) DO NOTHING;

CREATE OR REPLACE FUNCTION private.is_group_teacher(p_group_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.group_teachers
    WHERE group_id = p_group_id AND user_id = auth.uid()
  )
  OR EXISTS (
    SELECT 1 FROM public.groups
    WHERE id = p_group_id AND teacher_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION private.staff_can_access_student(p_student_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT private.is_superadmin() OR EXISTS (
    SELECT 1
    FROM public.group_members gm
    WHERE gm.user_id = p_student_id
      AND private.is_group_teacher(gm.group_id)
  );
$$;

-- groups
DROP POLICY IF EXISTS "Staff can read groups" ON public.groups;
DROP POLICY IF EXISTS "Staff can read groups" ON public.groups;
CREATE POLICY "Staff can read groups" ON public.groups
  FOR SELECT TO authenticated
  USING (
    private.is_superadmin()
    OR (group_type = 'enrolled' AND private.is_staff())
    OR (group_type = 'teacher' AND private.is_group_teacher(id))
  );

DROP POLICY IF EXISTS "Superadmin manages groups" ON public.groups;
DROP POLICY IF EXISTS "Staff create teacher groups" ON public.groups;
DROP POLICY IF EXISTS "Superadmin creates groups" ON public.groups;
DROP POLICY IF EXISTS "Superadmin creates groups" ON public.groups;
CREATE POLICY "Superadmin creates groups" ON public.groups
  FOR INSERT TO authenticated
  WITH CHECK (private.is_superadmin());

DROP POLICY IF EXISTS "Superadmin updates groups" ON public.groups;
DROP POLICY IF EXISTS "Staff update groups" ON public.groups;
DROP POLICY IF EXISTS "Superadmin updates groups" ON public.groups;
CREATE POLICY "Superadmin updates groups" ON public.groups
  FOR UPDATE TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

DROP POLICY IF EXISTS "Superadmin deletes groups" ON public.groups;
DROP POLICY IF EXISTS "Staff delete groups" ON public.groups;
DROP POLICY IF EXISTS "Superadmin deletes groups" ON public.groups;
CREATE POLICY "Superadmin deletes groups" ON public.groups
  FOR DELETE TO authenticated
  USING (private.is_superadmin());

-- group_teachers
DROP POLICY IF EXISTS "Staff read group teachers" ON public.group_teachers;
DROP POLICY IF EXISTS "Staff read group teachers" ON public.group_teachers;
CREATE POLICY "Staff read group teachers" ON public.group_teachers
  FOR SELECT TO authenticated
  USING (private.is_superadmin() OR private.is_group_teacher(group_id));

DROP POLICY IF EXISTS "Superadmin manage group teachers" ON public.group_teachers;
DROP POLICY IF EXISTS "Superadmin manage group teachers" ON public.group_teachers;
CREATE POLICY "Superadmin manage group teachers" ON public.group_teachers
  FOR ALL TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

-- group_members
DROP POLICY IF EXISTS "Staff read group members" ON public.group_members;
DROP POLICY IF EXISTS "Staff read group members" ON public.group_members;
CREATE POLICY "Staff read group members" ON public.group_members
  FOR SELECT TO authenticated
  USING (
    private.is_superadmin()
    OR private.is_group_teacher(group_id)
  );

DROP POLICY IF EXISTS "Staff manage group members" ON public.group_members;
DROP POLICY IF EXISTS "Staff update group members" ON public.group_members;
DROP POLICY IF EXISTS "Staff remove group members" ON public.group_members;
DROP POLICY IF EXISTS "Staff insert group members" ON public.group_members;
DROP POLICY IF EXISTS "Staff insert group members" ON public.group_members;
CREATE POLICY "Staff insert group members" ON public.group_members
  FOR INSERT TO authenticated
  WITH CHECK (
    private.is_superadmin()
    OR private.is_group_teacher(group_id)
  );

DROP POLICY IF EXISTS "Staff delete group members" ON public.group_members;
DROP POLICY IF EXISTS "Staff update group members" ON public.group_members;
CREATE POLICY "Staff update group members" ON public.group_members
  FOR UPDATE TO authenticated
  USING (private.is_superadmin() OR private.is_group_teacher(group_id))
  WITH CHECK (private.is_superadmin() OR private.is_group_teacher(group_id));

DROP POLICY IF EXISTS "Staff delete group members" ON public.group_members;
CREATE POLICY "Staff delete group members" ON public.group_members
  FOR DELETE TO authenticated
  USING (private.is_superadmin() OR private.is_group_teacher(group_id));

-- homework submissions (staff)
DROP POLICY IF EXISTS "Staff read homework submissions" ON public.homework_submissions;
DROP POLICY IF EXISTS "Staff read homework submissions" ON public.homework_submissions;
CREATE POLICY "Staff read homework submissions" ON public.homework_submissions
  FOR SELECT TO authenticated
  USING (private.staff_can_access_student(user_id));

DROP POLICY IF EXISTS "Staff update homework submissions" ON public.homework_submissions;
DROP POLICY IF EXISTS "Staff update homework submissions" ON public.homework_submissions;
CREATE POLICY "Staff update homework submissions" ON public.homework_submissions
  FOR UPDATE TO authenticated
  USING (private.staff_can_access_student(user_id))
  WITH CHECK (private.staff_can_access_student(user_id));

CREATE INDEX IF NOT EXISTS idx_group_teachers_group ON public.group_teachers (group_id);
CREATE INDEX IF NOT EXISTS idx_group_teachers_user ON public.group_teachers (user_id);

-- ══════════════════════════════════════════════════════════════
-- 20260621120000_020_teacher_application_rejected.sql
-- ══════════════════════════════════════════════════════════════

/*
  Отклонённые заявки преподавателей
*/

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS teacher_application_rejected boolean NOT NULL DEFAULT false;

-- ══════════════════════════════════════════════════════════════
-- 20260622120000_021_student_group_teacher_read.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Student read access to own group and assigned teachers

  Enrolled students can see their group name and officially assigned teachers
  (group_teachers + legacy groups.teacher_id).
*/

DROP POLICY IF EXISTS "Students read own group membership" ON public.group_members;
DROP POLICY IF EXISTS "Students read own group membership" ON public.group_members;
CREATE POLICY "Students read own group membership" ON public.group_members
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students read own teacher group" ON public.groups;
DROP POLICY IF EXISTS "Students read own teacher group" ON public.groups;
CREATE POLICY "Students read own teacher group" ON public.groups
  FOR SELECT TO authenticated
  USING (
    group_type = 'teacher'
    AND EXISTS (
      SELECT 1 FROM public.group_members gm
      WHERE gm.user_id = auth.uid() AND gm.group_id = groups.id
    )
  );

DROP POLICY IF EXISTS "Students read own group teachers" ON public.group_teachers;
DROP POLICY IF EXISTS "Students read own group teachers" ON public.group_teachers;
CREATE POLICY "Students read own group teachers" ON public.group_teachers
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.group_members gm
      WHERE gm.user_id = auth.uid() AND gm.group_id = group_teachers.group_id
    )
  );

DROP POLICY IF EXISTS "Students read group teacher profiles" ON public.user_profiles;
DROP POLICY IF EXISTS "Students read group teacher profiles" ON public.user_profiles;
CREATE POLICY "Students read group teacher profiles" ON public.user_profiles
  FOR SELECT TO authenticated
  USING (
    role IN ('admin', 'superadmin')
    AND (
      EXISTS (
        SELECT 1 FROM public.group_members gm
        JOIN public.group_teachers gt ON gt.group_id = gm.group_id
        WHERE gm.user_id = auth.uid() AND gt.user_id = user_profiles.id
      )
      OR EXISTS (
        SELECT 1 FROM public.group_members gm
        JOIN public.groups g ON g.id = gm.group_id
        WHERE gm.user_id = auth.uid() AND g.teacher_id = user_profiles.id
      )
    )
  );

-- ══════════════════════════════════════════════════════════════
-- 20260623120000_022_idempotent_demo_seed.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Idempotent demo seed — не затирает решения суперадмина при повторном run_now.sql
*/

CREATE OR REPLACE FUNCTION public.profile_has_selection_edits(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_profiles up
    WHERE up.id = p_user_id
      AND (
        up.is_enrolled
        OR up.selection_rejected
        OR up.stage1_score IS NOT NULL
        OR up.stage2_score IS NOT NULL
        OR EXISTS (SELECT 1 FROM public.group_members gm WHERE gm.user_id = up.id)
      )
  );
$$;

DROP FUNCTION IF EXISTS public.seed_demo_student_state(text, text, text, boolean, smallint, smallint, interval, interval);

CREATE OR REPLACE FUNCTION public.seed_demo_student_state(
  p_email text,
  p_stage1_status text,
  p_stage2_status text,
  p_is_enrolled boolean DEFAULT false,
  p_stage1_score integer DEFAULT NULL,
  p_stage2_score integer DEFAULT NULL,
  p_stage1_submitted interval DEFAULT NULL,
  p_stage2_submitted interval DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  UPDATE public.user_profiles up
  SET
    stage1_status = p_stage1_status,
    stage2_status = p_stage2_status,
    is_enrolled = p_is_enrolled,
    stage1_score = p_stage1_score,
    stage2_score = p_stage2_score,
    stage1_submitted_at = CASE
      WHEN p_stage1_submitted IS NOT NULL THEN now() - p_stage1_submitted
      ELSE NULL
    END,
    stage2_submitted_at = CASE
      WHEN p_stage2_submitted IS NOT NULL THEN now() - p_stage2_submitted
      ELSE NULL
    END,
    updated_at = now()
  WHERE up.email = p_email
    AND up.role = 'student'
    AND NOT public.profile_has_selection_edits(up.id);
END;
$$;

-- Demo helpers: no EXECUTE for client roles (functions dropped later in this file)

-- ══════════════════════════════════════════════════════════════
-- 20260624120000_023_lesson_pages.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Страницы лекций и семинаров (блоки, черновик/публикация)
*/

CREATE TABLE IF NOT EXISTS public.lesson_pages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  lesson_type text NOT NULL CHECK (lesson_type IN ('lecture', 'seminar')),
  lesson_date date NOT NULL,
  is_published boolean NOT NULL DEFAULT false,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.lesson_page_blocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  page_id uuid NOT NULL REFERENCES public.lesson_pages(id) ON DELETE CASCADE,
  block_type text NOT NULL CHECK (block_type IN ('recording', 'text', 'materials', 'homework_link')),
  sort_order int NOT NULL DEFAULT 0,
  content jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.lesson_pages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lesson_page_blocks ENABLE ROW LEVEL SECURITY;

CREATE INDEX IF NOT EXISTS idx_lesson_pages_type_date ON public.lesson_pages (lesson_type, lesson_date DESC);
CREATE INDEX IF NOT EXISTS idx_lesson_page_blocks_page ON public.lesson_page_blocks (page_id, sort_order);

DROP POLICY IF EXISTS "Staff manage lesson pages" ON public.lesson_pages;
DROP POLICY IF EXISTS "Staff manage lesson pages" ON public.lesson_pages;
CREATE POLICY "Staff manage lesson pages" ON public.lesson_pages
  FOR ALL TO authenticated
  USING (private.is_staff())
  WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Enrolled read published lesson pages" ON public.lesson_pages;
DROP POLICY IF EXISTS "Enrolled read published lesson pages" ON public.lesson_pages;
CREATE POLICY "Enrolled read published lesson pages" ON public.lesson_pages
  FOR SELECT TO authenticated
  USING (
    is_published
    AND EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_enrolled = true
    )
  );

DROP POLICY IF EXISTS "Staff manage lesson blocks" ON public.lesson_page_blocks;
DROP POLICY IF EXISTS "Staff manage lesson blocks" ON public.lesson_page_blocks;
CREATE POLICY "Staff manage lesson blocks" ON public.lesson_page_blocks
  FOR ALL TO authenticated
  USING (private.is_staff())
  WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Enrolled read published lesson blocks" ON public.lesson_page_blocks;
DROP POLICY IF EXISTS "Enrolled read published lesson blocks" ON public.lesson_page_blocks;
CREATE POLICY "Enrolled read published lesson blocks" ON public.lesson_page_blocks
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.lesson_pages lp
      JOIN public.user_profiles up ON up.id = auth.uid()
      WHERE lp.id = lesson_page_blocks.page_id
        AND lp.is_published
        AND up.is_enrolled = true
    )
  );

-- ══════════════════════════════════════════════════════════════
-- 20260625120000_025_homework_pages.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Страницы домашних заданий (блоки: текст/markdown, изображение, видео)
*/

CREATE TABLE IF NOT EXISTS public.homework_pages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  due_at timestamptz,
  max_score numeric(6,2) NOT NULL DEFAULT 10 CHECK (max_score > 0 AND max_score <= 1000),
  is_published boolean NOT NULL DEFAULT false,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.homework_page_blocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  page_id uuid NOT NULL REFERENCES public.homework_pages(id) ON DELETE CASCADE,
  block_type text NOT NULL CHECK (block_type IN ('text', 'image', 'video')),
  sort_order int NOT NULL DEFAULT 0,
  content jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.homework_pages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.homework_page_blocks ENABLE ROW LEVEL SECURITY;

CREATE INDEX IF NOT EXISTS idx_homework_pages_due_at ON public.homework_pages (due_at DESC NULLS LAST);
CREATE INDEX IF NOT EXISTS idx_homework_page_blocks_page ON public.homework_page_blocks (page_id, sort_order);

ALTER TABLE public.homework_pages
  ADD COLUMN IF NOT EXISTS max_score numeric(6,2) NOT NULL DEFAULT 10;

DROP POLICY IF EXISTS "Staff manage homework pages" ON public.homework_pages;
DROP POLICY IF EXISTS "Staff manage homework pages" ON public.homework_pages;
CREATE POLICY "Staff manage homework pages" ON public.homework_pages
  FOR ALL TO authenticated
  USING (private.is_staff())
  WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Enrolled read published homework pages" ON public.homework_pages;
DROP POLICY IF EXISTS "Enrolled read published homework pages" ON public.homework_pages;
CREATE POLICY "Enrolled read published homework pages" ON public.homework_pages
  FOR SELECT TO authenticated
  USING (
    is_published
    AND EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_enrolled = true
    )
  );

DROP POLICY IF EXISTS "Staff manage homework page blocks" ON public.homework_page_blocks;
DROP POLICY IF EXISTS "Staff manage homework page blocks" ON public.homework_page_blocks;
CREATE POLICY "Staff manage homework page blocks" ON public.homework_page_blocks
  FOR ALL TO authenticated
  USING (private.is_staff())
  WITH CHECK (private.is_staff());

DROP POLICY IF EXISTS "Enrolled read published homework page blocks" ON public.homework_page_blocks;
DROP POLICY IF EXISTS "Enrolled read published homework page blocks" ON public.homework_page_blocks;
CREATE POLICY "Enrolled read published homework page blocks" ON public.homework_page_blocks
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.homework_pages hp
      JOIN public.user_profiles up ON up.id = auth.uid()
      WHERE hp.id = homework_page_blocks.page_id
        AND hp.is_published
        AND up.is_enrolled = true
    )
  );

-- ══════════════════════════════════════════════════════════════
-- 20260626120000_026_lesson_page_covers.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Обложка для страниц лекций и семинаров
*/

ALTER TABLE public.lesson_pages
  ADD COLUMN IF NOT EXISTS cover_url text;

-- ══════════════════════════════════════════════════════════════
-- 20260627120000_027_homework_page_submissions.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Ответы учеников на страницы домашних заданий (homework_pages)
*/

CREATE TABLE IF NOT EXISTS public.homework_page_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  page_id uuid NOT NULL REFERENCES public.homework_pages(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  answer_text text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'submitted', 'graded')),
  score numeric(6,2) CHECK (score IS NULL OR (score >= 0 AND score <= 1000)),
  feedback text NOT NULL DEFAULT '',
  graded_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  submitted_at timestamptz,
  graded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (page_id, user_id)
);

ALTER TABLE public.homework_page_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff read homework page submissions" ON public.homework_page_submissions;
DROP POLICY IF EXISTS "Staff read homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Staff read homework page submissions" ON public.homework_page_submissions
  FOR SELECT TO authenticated
  USING (private.staff_can_access_student(user_id));

DROP POLICY IF EXISTS "Staff update homework page submissions" ON public.homework_page_submissions;
DROP POLICY IF EXISTS "Staff update homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Staff update homework page submissions" ON public.homework_page_submissions
  FOR UPDATE TO authenticated
  USING (private.staff_can_access_student(user_id))
  WITH CHECK (private.staff_can_access_student(user_id));

-- Сдача не через сайт (чат группы или без блока сдачи): оценку ставят и тому,
-- кто не отмечал сдачу на сайте, тогда запись создаёт наставник.
DROP POLICY IF EXISTS "Staff grade unmarked homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Staff grade unmarked homework page submissions" ON public.homework_page_submissions
  FOR INSERT TO authenticated
  WITH CHECK (private.staff_can_access_student(user_id));

DROP POLICY IF EXISTS "Students read own homework page submissions" ON public.homework_page_submissions;
DROP POLICY IF EXISTS "Students read own homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Students read own homework page submissions" ON public.homework_page_submissions
  FOR SELECT TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Students insert own homework page submissions" ON public.homework_page_submissions;
DROP POLICY IF EXISTS "Students insert own homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Students insert own homework page submissions" ON public.homework_page_submissions
  FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Students update own homework page submissions" ON public.homework_page_submissions;
DROP POLICY IF EXISTS "Students update own homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Students update own homework page submissions" ON public.homework_page_submissions
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_id AND status IN ('draft', 'submitted'))
  WITH CHECK (auth.uid() = user_id);

CREATE INDEX IF NOT EXISTS idx_homework_page_submissions_page ON public.homework_page_submissions (page_id);
CREATE INDEX IF NOT EXISTS idx_homework_page_submissions_user ON public.homework_page_submissions (user_id);
CREATE INDEX IF NOT EXISTS idx_homework_page_submissions_status ON public.homework_page_submissions (status);

-- Триггер ссылается на колонку score (UPDATE OF score); иначе ALTER TYPE падает:
-- cannot alter type of a column used in a trigger definition
DROP TRIGGER IF EXISTS homework_page_submission_achievements ON public.homework_page_submissions;

ALTER TABLE public.homework_page_submissions
  DROP CONSTRAINT IF EXISTS homework_page_submissions_score_check;

ALTER TABLE public.homework_page_submissions
  ALTER COLUMN score TYPE numeric(6,2) USING score::numeric(6,2);

ALTER TABLE public.homework_page_submissions
  ADD CONSTRAINT homework_page_submissions_score_check
    CHECK (score IS NULL OR (score >= 0 AND score <= 1000));

-- ══════════════════════════════════════════════════════════════
-- 20260628120000_028_homework_submission_blocks.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Блоки сдачи ДЗ: Яндекс.Форма и Яндекс.Контест
  # document — файлы задания (content.files: загруженные в lesson-documents или ссылки)
  # chat — решение уходит в чат группы, на сайте только отметка и оценка

  Список типов один на всю схему: ниже его не переопределять, иначе повторный
  запуск упадёт на уже сохранённых блоках нового типа.
*/

ALTER TABLE public.homework_page_blocks
  DROP CONSTRAINT IF EXISTS homework_page_blocks_block_type_check;

ALTER TABLE public.homework_page_blocks
  ADD CONSTRAINT homework_page_blocks_block_type_check
  CHECK (block_type IN ('text', 'image', 'video', 'document', 'yandex_form', 'contest', 'chat'));

-- ══════════════════════════════════════════════════════════════
-- 20260629120000_029_landing_content.sql
-- ══════════════════════════════════════════════════════════════

-- Редактируемый контент главной страницы (суперадмин)

CREATE TABLE IF NOT EXISTS public.landing_config (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  hero_badge_text text NOT NULL DEFAULT 'ОТКРЫТ НАБОР НА КУРС 2026-2027 ГОДА',
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);

INSERT INTO public.landing_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.landing_config ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read landing config" ON public.landing_config;
DROP POLICY IF EXISTS "Public read landing config" ON public.landing_config;
CREATE POLICY "Public read landing config" ON public.landing_config
  FOR SELECT TO public USING (true);

DROP POLICY IF EXISTS "Superadmin manage landing config" ON public.landing_config;
DROP POLICY IF EXISTS "Superadmin manage landing config" ON public.landing_config;
CREATE POLICY "Superadmin manage landing config" ON public.landing_config
  FOR ALL TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

DROP POLICY IF EXISTS "Superadmin manage instructors" ON public.instructors;
DROP POLICY IF EXISTS "Superadmin manage instructors" ON public.instructors;
CREATE POLICY "Superadmin manage instructors" ON public.instructors
  FOR ALL TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

-- ══════════════════════════════════════════════════════════════
-- 20260630120000_030_demo_markers.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Маркеры демо-контента (не сами данные)

  is_demo = true — строка создана демо-скриптами (supabase/demo/).
  Удаление: demo/remove.sql — реальные данные (is_demo = false) не затрагиваются.
*/

ALTER TABLE public.groups
  ADD COLUMN IF NOT EXISTS is_demo boolean NOT NULL DEFAULT false;

ALTER TABLE public.schedule_events
  ADD COLUMN IF NOT EXISTS is_demo boolean NOT NULL DEFAULT false;

ALTER TABLE public.homework_assignments
  ADD COLUMN IF NOT EXISTS is_demo boolean NOT NULL DEFAULT false;

ALTER TABLE public.lesson_pages
  ADD COLUMN IF NOT EXISTS is_demo boolean NOT NULL DEFAULT false;

ALTER TABLE public.homework_pages
  ADD COLUMN IF NOT EXISTS is_demo boolean NOT NULL DEFAULT false;

CREATE INDEX IF NOT EXISTS idx_groups_is_demo ON public.groups (is_demo) WHERE is_demo;
CREATE INDEX IF NOT EXISTS idx_schedule_events_is_demo ON public.schedule_events (is_demo) WHERE is_demo;
CREATE INDEX IF NOT EXISTS idx_homework_assignments_is_demo ON public.homework_assignments (is_demo) WHERE is_demo;
CREATE INDEX IF NOT EXISTS idx_lesson_pages_is_demo ON public.lesson_pages (is_demo) WHERE is_demo;
CREATE INDEX IF NOT EXISTS idx_homework_pages_is_demo ON public.homework_pages (is_demo) WHERE is_demo;

COMMENT ON COLUMN public.groups.is_demo IS 'Демо-группа; удаляется через demo/remove.sql';
COMMENT ON COLUMN public.schedule_events.is_demo IS 'Демо-событие расписания';
COMMENT ON COLUMN public.homework_assignments.is_demo IS 'Демо-ДЗ (legacy таблица assignments)';
COMMENT ON COLUMN public.lesson_pages.is_demo IS 'Демо-страница лекции/семинара';
COMMENT ON COLUMN public.homework_pages.is_demo IS 'Демо-страница домашнего задания';

-- ══════════════════════════════════════════════════════════════
-- 20260630120100_031_drop_public_demo_seed_functions.sql
-- ══════════════════════════════════════════════════════════════

/*
  # Убрать демо-функции из public-схемы

  Раньше они жили в run_now.sql / миграции 022. Теперь только в supabase/demo/_helpers.sql
  (создаются на время apply и удаляются в конце).
*/

DROP FUNCTION IF EXISTS public.seed_demo_student_state(text, text, text, boolean, integer, integer, interval, interval);
DROP FUNCTION IF EXISTS public.profile_has_selection_edits(uuid);
DROP FUNCTION IF EXISTS public.create_demo_user(text, text, text, text);
DROP FUNCTION IF EXISTS public.create_test_user(text, text, text, text);

-- ══════════════════════════════════════════════════════════════
-- Анкета на этапе 1, allowlist суперадминов по email
-- ══════════════════════════════════════════════════════════════

ALTER TABLE public.selection_stage_config
  ADD COLUMN IF NOT EXISTS questionnaire_form_id text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS questionnaire_published boolean NOT NULL DEFAULT false;

-- Адреса с правами суперадмина. Должны совпадать с email, который отдаёт Яндекс ID
-- при входе. Хранятся в нижнем регистре; сравнение без учёта регистра.
-- Чтобы добавить суперадмина: допишите адрес в оба списка ниже и прогоните schema.sql.
CREATE TABLE IF NOT EXISTS public.superadmin_allowlist (
  email text PRIMARY KEY,
  CONSTRAINT superadmin_allowlist_email_normalized CHECK (email = lower(trim(email)))
);

-- Возврат к email после периода, когда allowlist хранил логины
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'superadmin_allowlist' AND column_name = 'login'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'superadmin_allowlist' AND column_name = 'email'
  ) THEN
    ALTER TABLE public.superadmin_allowlist RENAME COLUMN login TO email;
    ALTER TABLE public.superadmin_allowlist DROP CONSTRAINT IF EXISTS superadmin_allowlist_login_normalized;
    ALTER TABLE public.superadmin_allowlist
      ADD CONSTRAINT superadmin_allowlist_email_normalized CHECK (email = lower(trim(email)));
  END IF;
END $$;

ALTER TABLE public.superadmin_allowlist ENABLE ROW LEVEL SECURITY;

-- Только SECURITY DEFINER-функции читают allowlist; клиентам доступ закрыт.
REVOKE ALL ON TABLE public.superadmin_allowlist FROM PUBLIC, anon, authenticated;

-- Не удалять строки allowlist: иначе при следующем прогоне сбросятся ручные адреса.
INSERT INTO public.superadmin_allowlist (email) VALUES
  ('marcellau@yandex.ru'),
  ('n.tatarinova@rqc.ru'),
  ('sokol.dm@phystech.edu')
ON CONFLICT (email) DO NOTHING;

CREATE OR REPLACE FUNCTION private.is_allowlisted_superadmin_email(p_email text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.superadmin_allowlist
    WHERE email = lower(trim(p_email))
  );
$$;

DROP FUNCTION IF EXISTS public.is_allowlisted_superadmin_login(text);
DROP FUNCTION IF EXISTS public.is_superadmin_email(text);

-- Повышение до суперадмина по allowlist (только вверх; понижать «чужих»
-- суперадминов нельзя — иначе после ручного назначения в БД следующий прогон
-- схемы сбрасывает роль и пропадают вкладки вроде «Награды»).
UPDATE public.user_profiles p
SET role = 'superadmin', updated_at = now()
WHERE private.is_allowlisted_superadmin_email(p.email)
  AND p.role IS DISTINCT FROM 'superadmin';

CREATE OR REPLACE FUNCTION public.needs_setup()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NOT EXISTS (SELECT 1 FROM public.user_profiles WHERE role = 'superadmin');
$$;

REVOKE EXECUTE ON FUNCTION public.needs_setup() FROM PUBLIC;

-- Паролей больше нет: вход только через Яндекс ID
DROP FUNCTION IF EXISTS public.superadmin_reset_user_password(uuid, text);

-- ══════════════════════════════════════════════════════════════
-- Security: profile column guards + homework submission RLS
-- ══════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.guard_user_profile_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Signup trigger / service context (no JWT yet)
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  IF private.is_superadmin() THEN
    RETURN NEW;
  END IF;

  IF auth.uid() = NEW.id THEN
    IF private.is_allowlisted_superadmin_email(COALESCE(NEW.email, '')) THEN
      NEW.role := 'superadmin';
    ELSE
      NEW.role := 'student';
    END IF;
    NEW.is_enrolled := false;
    NEW.stage1_score := NULL;
    NEW.stage2_score := NULL;
    NEW.selection_rejected := false;
    NEW.selection_waitlisted := false;
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'profile_insert_forbidden' USING ERRCODE = '42501';
END;
$$;

CREATE OR REPLACE FUNCTION public.guard_user_profile_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- SQL Editor, demo seeds, auth triggers (no JWT)
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  IF private.is_superadmin() THEN
    RETURN NEW;
  END IF;

  IF private.is_staff() AND auth.uid() IS DISTINCT FROM OLD.id THEN
    RETURN NEW;
  END IF;

  IF auth.uid() = OLD.id THEN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'role';
    END IF;
    IF NEW.is_enrolled IS DISTINCT FROM OLD.is_enrolled THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'is_enrolled';
    END IF;
    -- Почту разрешено только подтянуть из Яндекс ID (sync_oauth_user_profile), не подменить
    IF NEW.email IS DISTINCT FROM OLD.email
      AND NEW.email IS DISTINCT FROM (SELECT u.email FROM auth.users u WHERE u.id = OLD.id) THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'email';
    END IF;
    IF NEW.enrolled_course_id IS DISTINCT FROM OLD.enrolled_course_id THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'enrolled_course_id';
    END IF;
    IF NEW.stage1_score IS DISTINCT FROM OLD.stage1_score THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage1_score';
    END IF;
    IF NEW.stage2_score IS DISTINCT FROM OLD.stage2_score THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage2_score';
    END IF;
    IF NEW.selection_rejected IS DISTINCT FROM OLD.selection_rejected THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'selection_rejected';
    END IF;

    IF NEW.stage1_status IS DISTINCT FROM OLD.stage1_status THEN
      IF NEW.stage1_status IN ('passed', 'failed')
        OR NOT (
          (OLD.stage1_status = 'pending' AND NEW.stage1_status = 'submitted')
          OR (OLD.stage1_status = 'submitted' AND NEW.stage1_status = 'pending' AND OLD.stage1_score IS NULL)
        ) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage1_status';
      END IF;
    END IF;

    IF NEW.stage2_status IS DISTINCT FROM OLD.stage2_status THEN
      IF NEW.stage2_status IN ('passed', 'failed')
        OR NOT (
          (OLD.stage2_status = 'pending' AND NEW.stage2_status = 'submitted')
          OR (OLD.stage2_status = 'submitted' AND NEW.stage2_status = 'pending' AND OLD.stage2_score IS NULL)
        ) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage2_status';
      END IF;
    END IF;

    IF OLD.stage1_viewed_at IS NOT NULL
      AND NEW.stage1_viewed_at IS DISTINCT FROM OLD.stage1_viewed_at THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage1_viewed_at';
    END IF;

    IF OLD.stage2_viewed_at IS NOT NULL
      AND NEW.stage2_viewed_at IS DISTINCT FROM OLD.stage2_viewed_at THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage2_viewed_at';
    END IF;

    IF NEW.teacher_application IS DISTINCT FROM OLD.teacher_application THEN
      IF NOT (OLD.teacher_application = false AND NEW.teacher_application = true) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'teacher_application';
      END IF;
    END IF;

    IF NEW.teacher_application_rejected IS DISTINCT FROM OLD.teacher_application_rejected THEN
      IF NOT (OLD.teacher_application_rejected = true AND NEW.teacher_application_rejected = false) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'teacher_application_rejected';
      END IF;
    END IF;

    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501';
END;
$$;

DROP TRIGGER IF EXISTS guard_user_profile_insert ON public.user_profiles;
CREATE TRIGGER guard_user_profile_insert
  BEFORE INSERT ON public.user_profiles
  FOR EACH ROW
  EXECUTE PROCEDURE public.guard_user_profile_insert();

DROP TRIGGER IF EXISTS guard_user_profile_update ON public.user_profiles;
CREATE TRIGGER guard_user_profile_update
  BEFORE UPDATE ON public.user_profiles
  FOR EACH ROW
  EXECUTE PROCEDURE public.guard_user_profile_update();

CREATE OR REPLACE FUNCTION public.sync_group_members_on_enrollment_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF (
    (OLD.is_enrolled = true AND NEW.is_enrolled = false)
    OR (COALESCE(OLD.selection_rejected, false) = false AND NEW.selection_rejected = true)
  ) THEN
    DELETE FROM public.group_members WHERE user_id = NEW.id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS sync_group_members_on_enrollment_change ON public.user_profiles;
CREATE TRIGGER sync_group_members_on_enrollment_change
  AFTER UPDATE ON public.user_profiles
  FOR EACH ROW
  EXECUTE PROCEDURE public.sync_group_members_on_enrollment_change();

REVOKE ALL ON FUNCTION public.guard_user_profile_insert() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_user_profile_update() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sync_group_members_on_enrollment_change() FROM PUBLIC, anon, authenticated;

DROP POLICY IF EXISTS "Students update own draft submissions" ON public.homework_submissions;
CREATE POLICY "Students update own draft submissions" ON public.homework_submissions
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_id AND status IN ('draft', 'submitted'))
  WITH CHECK (
    auth.uid() = user_id
    AND status IN ('draft', 'submitted')
    AND score IS NULL
    AND graded_by IS NULL
    AND graded_at IS NULL
    AND feedback = ''
  );

DROP POLICY IF EXISTS "Students insert own submissions" ON public.homework_submissions;
CREATE POLICY "Students insert own submissions" ON public.homework_submissions
  FOR INSERT TO authenticated
  WITH CHECK (
    auth.uid() = user_id
    AND status IN ('draft', 'submitted')
    AND score IS NULL
    AND graded_by IS NULL
    AND graded_at IS NULL
    AND feedback = ''
  );

DROP POLICY IF EXISTS "Students update own homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Students update own homework page submissions" ON public.homework_page_submissions
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_id AND status IN ('draft', 'submitted'))
  WITH CHECK (
    auth.uid() = user_id
    AND status IN ('draft', 'submitted')
    AND score IS NULL
    AND graded_by IS NULL
    AND graded_at IS NULL
    AND feedback = ''
  );

DROP POLICY IF EXISTS "Students insert own homework page submissions" ON public.homework_page_submissions;
CREATE POLICY "Students insert own homework page submissions" ON public.homework_page_submissions
  FOR INSERT TO authenticated
  WITH CHECK (
    auth.uid() = user_id
    AND status IN ('draft', 'submitted')
    AND score IS NULL
    AND graded_by IS NULL
    AND graded_at IS NULL
    AND feedback = ''
  );

-- ══════════════════════════════════════════════════════════════
-- Security (medium): profile read scope, achievements, auth hardening
-- ══════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "Staff can read all profiles" ON public.user_profiles;
CREATE POLICY "Staff can read all profiles" ON public.user_profiles
  FOR SELECT TO authenticated
  USING (
    private.is_superadmin()
    OR (
      private.is_staff()
      AND (
        role IN ('admin', 'superadmin')
        OR private.staff_can_access_student(id)
        OR (role = 'student' AND is_enrolled = true)
      )
    )
  );

DROP POLICY IF EXISTS "Users can insert own achievements" ON public.achievements;
DROP POLICY IF EXISTS "Staff insert achievements" ON public.achievements;
DROP POLICY IF EXISTS "Users can insert own achievements" ON achievements;
DROP POLICY IF EXISTS "Staff insert achievements" ON achievements;

-- Выдача достижений — в разделе «Достижения» в конце файла.

DROP FUNCTION IF EXISTS public.grant_achievement(uuid, text, text, text);

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS questionnaire_submitted_at timestamptz;

-- Яндекс ID: имя пользователя из профиля Яндекс-почты
CREATE OR REPLACE FUNCTION public.extract_oauth_display_name(p_metadata jsonb)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT COALESCE(
    NULLIF(trim(p_metadata->>'full_name'), ''),
    NULLIF(trim(p_metadata->>'name'), ''),
    NULLIF(trim(p_metadata->>'real_name'), ''),
    NULLIF(trim(p_metadata->>'display_name'), ''),
    NULLIF(trim(
      COALESCE(NULLIF(trim(p_metadata->>'first_name'), ''), '')
      || ' '
      || COALESCE(NULLIF(trim(p_metadata->>'last_name'), ''), '')
    ), ''),
    ''
  );
$$;

REVOKE ALL ON FUNCTION public.extract_oauth_display_name(jsonb) FROM PUBLIC;
DROP FUNCTION IF EXISTS public.extract_oauth_login(jsonb, text);

CREATE OR REPLACE FUNCTION public.sync_oauth_user_profile(
  p_privacy_consent boolean DEFAULT false,
  p_privacy_version text DEFAULT NULL
)
RETURNS public.user_profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public
AS $$
DECLARE
  v_user auth.users%ROWTYPE;
  v_profile public.user_profiles;
  v_display_name text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_user FROM auth.users WHERE id = auth.uid();
  IF NOT FOUND THEN
    RAISE EXCEPTION 'user_not_found';
  END IF;

  v_display_name := public.extract_oauth_display_name(v_user.raw_user_meta_data);

  SELECT * INTO v_profile FROM public.user_profiles WHERE id = auth.uid();
  IF NOT FOUND THEN
    INSERT INTO public.user_profiles (id, display_name, role, email)
    VALUES (
      auth.uid(),
      v_display_name,
      CASE
        WHEN private.is_allowlisted_superadmin_email(COALESCE(v_user.email, '')) THEN 'superadmin'
        ELSE 'student'
      END,
      v_user.email
    )
    RETURNING * INTO v_profile;
  ELSE
    UPDATE public.user_profiles
    SET
      email = COALESCE(v_user.email, v_profile.email),
      display_name = CASE
        WHEN NULLIF(trim(v_profile.display_name), '') IS NOT NULL THEN v_profile.display_name
        ELSE v_display_name
      END,
      privacy_consent_at = CASE
        WHEN p_privacy_consent AND privacy_consent_at IS NULL THEN now()
        ELSE privacy_consent_at
      END,
      privacy_policy_version = CASE
        WHEN p_privacy_consent AND privacy_policy_version IS NULL THEN p_privacy_version
        ELSE privacy_policy_version
      END,
      updated_at = now()
    WHERE id = auth.uid()
    RETURNING * INTO v_profile;
  END IF;

  RETURN v_profile;
END;
$$;

REVOKE ALL ON FUNCTION public.sync_oauth_user_profile(boolean, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sync_oauth_user_profile(boolean, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public
AS $$
DECLARE
  v_role text;
BEGIN
  IF private.is_allowlisted_superadmin_email(COALESCE(new.email, '')) THEN
    v_role := 'superadmin';
  ELSE
    v_role := COALESCE(new.raw_user_meta_data->>'role', 'student');
    IF v_role = 'superadmin' THEN
      v_role := 'student';
    END IF;
  END IF;

  INSERT INTO public.user_profiles (id, display_name, role, email)
  VALUES (
    new.id,
    public.extract_oauth_display_name(new.raw_user_meta_data),
    v_role,
    new.email
  );
  RETURN new;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon, authenticated, public;

CREATE OR REPLACE FUNCTION public.superadmin_delete_user_account(target_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public
AS $$
DECLARE
  v_role text;
  v_enrolled boolean;
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'not_allowed' USING ERRCODE = '42501';
  END IF;

  IF auth.uid() = target_user_id THEN
    RAISE EXCEPTION 'cannot_delete_self';
  END IF;

  SELECT role, is_enrolled
  INTO v_role, v_enrolled
  FROM public.user_profiles
  WHERE id = target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'user_not_found';
  END IF;

  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'cannot_delete_staff';
  END IF;

  IF v_enrolled THEN
    RAISE EXCEPTION 'cannot_delete_enrolled';
  END IF;

  DELETE FROM auth.users WHERE id = target_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_delete_user_account(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.superadmin_delete_user_account(uuid) TO authenticated;

-- ══════════════════════════════════════════════════════════════
-- Способы входа: Яндекс ID и логин с паролем
-- ══════════════════════════════════════════════════════════════

-- Колонку login старой (почтовой) схемы здесь раньше дропали. Теперь она
-- заводится заново — см. секцию «Вход по логину и паролю» в конце файла;
-- дропать её тут нельзя, иначе каждый прогон schema.sql сносил бы логины.

-- ══════════════════════════════════════════════════════════════
-- Security hardening: права на функции (переприменяется при каждом деплое)
-- ══════════════════════════════════════════════════════════════
--
-- Принцип: через PostgREST /rpc доступны только две функции, которые зовёт фронт.
-- Всё остальное — триггеры и RLS-хелперы; anon не должен иметь EXECUTE ни на что.

-- Demo-хелперы не должны торчать в API
DROP FUNCTION IF EXISTS public.seed_demo_student_state(text, text, text, boolean, integer, integer, interval, interval);
DROP FUNCTION IF EXISTS public.profile_has_selection_edits(uuid);

-- Allowlist: явный запрет для клиентов (audit «RLS enabled no policy»)
DROP POLICY IF EXISTS "No client access to superadmin allowlist" ON public.superadmin_allowlist;
CREATE POLICY "No client access to superadmin allowlist" ON public.superadmin_allowlist
  FOR ALL
  USING (false)
  WITH CHECK (false);

REVOKE ALL ON TABLE public.superadmin_allowlist FROM PUBLIC, anon, authenticated;

-- Устаревшие политики (ссылались на public.is_staff() — мешают DROP FUNCTION)
DROP POLICY IF EXISTS "Staff insert achievements" ON public.achievements;
DROP POLICY IF EXISTS "Staff insert achievements" ON achievements;
DROP POLICY IF EXISTS "Users can insert own achievements" ON public.achievements;
DROP POLICY IF EXISTS "Users can insert own achievements" ON achievements;

-- Триггеры auth / user_profiles — не RPC
REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_user_profile_insert() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_user_profile_update() FROM PUBLIC, anon, authenticated;

-- Внутренние SECURITY DEFINER: утечка allowlist / bootstrap
REVOKE ALL ON FUNCTION private.is_allowlisted_superadmin_email(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.needs_setup() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.extract_oauth_display_name(jsonb) FROM PUBLIC, anon, authenticated;

-- Удалить устаревшие public-хелперы (перенесены в private, не exposed через API)
DROP FUNCTION IF EXISTS public.get_my_role();
DROP FUNCTION IF EXISTS public.is_staff();
DROP FUNCTION IF EXISTS public.is_superadmin();
DROP FUNCTION IF EXISTS public.is_group_teacher(uuid);
DROP FUNCTION IF EXISTS public.staff_can_access_student(uuid);
DROP FUNCTION IF EXISTS public.is_allowlisted_superadmin_email(text);

-- private RLS-хелперы: EXECUTE только authenticated (схема private не в Exposed Schemas)
REVOKE ALL ON FUNCTION private.is_staff() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_superadmin() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_group_teacher(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.staff_can_access_student(uuid) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION private.is_staff() TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_superadmin() TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_group_teacher(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.staff_can_access_student(uuid) TO authenticated;

-- Новые public-функции не получают EXECUTE автоматически
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated;

-- Единственный намеренный RPC-surface для authenticated (см. src/lib/*.ts)
REVOKE ALL ON FUNCTION public.sync_oauth_user_profile(boolean, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.superadmin_delete_user_account(uuid) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.sync_oauth_user_profile(boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.superadmin_delete_user_account(uuid) TO authenticated;

-- ══════════════════════════════════════════════════════════════
-- Изображения контента (обложки, блоки ДЗ, карточки на главной)
-- ══════════════════════════════════════════════════════════════

INSERT INTO storage.buckets (id, name, public)
VALUES ('site-images', 'site-images', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Staff upload site images" ON storage.objects;
CREATE POLICY "Staff upload site images" ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'site-images'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "Staff update site images" ON storage.objects;
CREATE POLICY "Staff update site images" ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'site-images'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'site-images'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "Staff delete site images" ON storage.objects;
CREATE POLICY "Staff delete site images" ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'site-images'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  );

-- ══════════════════════════════════════════════════════════════
-- Документы занятий и домашних заданий (PDF, картинки конспектов)
-- ══════════════════════════════════════════════════════════════

INSERT INTO storage.buckets (id, name, public)
VALUES ('lesson-documents', 'lesson-documents', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Staff upload lesson documents" ON storage.objects;
CREATE POLICY "Staff upload lesson documents" ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'lesson-documents'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "Staff update lesson documents" ON storage.objects;
CREATE POLICY "Staff update lesson documents" ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'lesson-documents'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'lesson-documents'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "Staff delete lesson documents" ON storage.objects;
CREATE POLICY "Staff delete lesson documents" ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'lesson-documents'
    AND private.is_staff()
    AND split_part(name, '/', 1) = auth.uid()::text
  );

-- ══════════════════════════════════════════════════════════════
-- Telegram-канал для зачисленных учеников (не публичный)
-- ══════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS public.community_config (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  telegram_invite_url text NOT NULL DEFAULT '',
  telegram_invite_message text NOT NULL DEFAULT 'Присоединяйтесь к Telegram-каналу кружка — там объявления, напоминания и общение с участниками.',
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);

INSERT INTO public.community_config (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.community_config ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Superadmin manage community config" ON public.community_config;
CREATE POLICY "Superadmin manage community config" ON public.community_config
  FOR ALL TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

DROP POLICY IF EXISTS "Enrolled students read community config" ON public.community_config;
CREATE POLICY "Enrolled students read community config" ON public.community_config
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND up.role = 'student'
        AND up.is_enrolled = true
    )
  );

-- Достижения выдаёт только award_achievement (раздел «Достижения»), не клиент
DROP FUNCTION IF EXISTS public.grant_achievement(uuid, text, text, text);

-- ══════════════════════════════════════════════════════════════
-- Вход по логину и паролю (второй способ рядом с Яндекс ID)
-- ══════════════════════════════════════════════════════════════
--
-- Supabase Auth опознаёт пользователя только по email или телефону, поэтому
-- логину сопоставляется технический адрес <login>@id.quantumschool.ru.
-- Пользователь его не видит и не вводит, письма туда не уходят — домен
-- намеренно не почтовый.
--
-- Настоящая почта, если её оставили при регистрации, живёт отдельно в
-- user_profiles.recovery_email и в аутентификации не участвует. Класть
-- непроверенный адрес в auth.users.email нельзя: чужой почтой можно было бы
-- занять аккаунт, к которому её настоящий владелец потом привяжет Яндекс ID.
--
-- Домен обязан совпадать с LOGIN_EMAIL_DOMAIN в src/lib/loginAuthConfig.ts.

CREATE OR REPLACE FUNCTION private.login_email_domain()
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$ SELECT 'id.quantumschool.ru'::text $$;

-- Логин из технического адреса; у аккаунтов Яндекс ID — NULL.
CREATE OR REPLACE FUNCTION private.login_from_email(p_email text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
  SELECT CASE
    WHEN lower(COALESCE(p_email, '')) LIKE ('%@' || private.login_email_domain())
      THEN NULLIF(split_part(lower(p_email), '@', 1), '')
    ELSE NULL
  END;
$$;

REVOKE ALL ON FUNCTION private.login_email_domain() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.login_from_email(text) FROM PUBLIC, anon, authenticated;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS login text,
  ADD COLUMN IF NOT EXISTS recovery_email text;

-- Дубли невозможны и так (auth.users.email уникален), индекс — страховка.
CREATE UNIQUE INDEX IF NOT EXISTS user_profiles_login_key
  ON public.user_profiles (lower(login))
  WHERE login IS NOT NULL;

-- Роль больше не читается из raw_user_meta_data: при регистрации по логину её
-- задаёт клиент, а значит любой мог бы попросить себе 'admin'. Демо-сиды
-- (demo/apply.sql, scripts/seed-test-users.mjs) и так проставляют роль
-- отдельным UPDATE профиля, на триггер они не опираются.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public
AS $$
DECLARE
  v_role text;
  v_login text;
  v_display_name text;
BEGIN
  IF private.is_allowlisted_superadmin_email(COALESCE(new.email, '')) THEN
    v_role := 'superadmin';
  ELSE
    v_role := 'student';
  END IF;

  v_login := private.login_from_email(new.email);
  v_display_name := COALESCE(
    NULLIF(public.extract_oauth_display_name(new.raw_user_meta_data), ''),
    v_login,
    ''
  );

  INSERT INTO public.user_profiles (id, display_name, role, email, login, recovery_email)
  VALUES (
    new.id,
    v_display_name,
    v_role,
    new.email,
    v_login,
    CASE
      WHEN v_login IS NULL THEN NULL
      ELSE lower(NULLIF(trim(new.raw_user_meta_data->>'recovery_email'), ''))
    END
  );
  RETURN new;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon, authenticated, public;

-- Логин привязан к auth.users.email, править его из приложения нельзя никому:
-- разъехавшись с почтой, он оставит человека без входа.
CREATE OR REPLACE FUNCTION public.guard_user_profile_login()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.login IS NOT DISTINCT FROM OLD.login THEN
    RETURN NEW;
  END IF;

  -- SQL Editor, демо-сиды, триггеры auth (без JWT)
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  -- MESSAGE в USING нельзя сочетать с форматной строкой, поэтому поле в тексте.
  RAISE EXCEPTION 'profile_update_forbidden: login' USING ERRCODE = '42501';
END;
$$;

DROP TRIGGER IF EXISTS guard_user_profile_login ON public.user_profiles;
CREATE TRIGGER guard_user_profile_login
  BEFORE UPDATE ON public.user_profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_user_profile_login();

REVOKE ALL ON FUNCTION public.guard_user_profile_login() FROM PUBLIC, anon, authenticated;

-- Восстановление пароля: писем в системе нет, поэтому пароль заново выдаёт
-- суперадмин. recovery_email нужен, чтобы понять, с кем он разговаривает.
CREATE OR REPLACE FUNCTION public.superadmin_set_login_password(
  target_user_id uuid,
  new_password text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public, extensions
AS $$
DECLARE
  v_login text;
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  IF length(COALESCE(new_password, '')) < 8 THEN
    RAISE EXCEPTION 'password_too_short';
  END IF;

  SELECT COALESCE(p.login, private.login_from_email(u.email))
  INTO v_login
  FROM auth.users u
  LEFT JOIN public.user_profiles p ON p.id = u.id
  WHERE u.id = target_user_id;

  IF v_login IS NULL THEN
    RAISE EXCEPTION 'not_a_login_account';
  END IF;

  UPDATE auth.users
  SET
    encrypted_password = extensions.crypt(new_password, extensions.gen_salt('bf')),
    updated_at = now()
  WHERE id = target_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_set_login_password(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.superadmin_set_login_password(uuid, text) TO authenticated;

-- Заполнить login у аккаунтов, заведённых до появления колонки.
UPDATE public.user_profiles p
SET login = private.login_from_email(u.email)
FROM auth.users u
WHERE u.id = p.id
  AND p.login IS NULL
  AND private.login_from_email(u.email) IS NOT NULL;

-- ══════════════════════════════════════════════════════════════
-- Преподаватели ведут отбор наравне с суперадминами
-- ══════════════════════════════════════════════════════════════
--
-- Раньше преподаватель читал только сотрудников, учеников своих групп и уже
-- зачисленных. В группы попадают одни зачисленные, поэтому вкладка
-- «Отборочные этапы» показывала ему кого угодно, кроме собственно участников
-- отбора. Теперь staff видит все профили и оценивает всех участников.
--
-- Побочный эффект осознанный: анкетные поля участников (город, школа, класс,
-- почта) становятся видны каждому преподавателю, а не только суперадминам.

DROP POLICY IF EXISTS "Staff can read all profiles" ON public.user_profiles;
CREATE POLICY "Staff can read all profiles" ON public.user_profiles
  FOR SELECT TO authenticated
  USING (private.is_staff());

-- Охват записи и чтения теперь совпадает — раньше политика записи была шире
-- и держалась только на том, что Postgres при UPDATE ... WHERE применяет ещё
-- и SELECT-политику. Роль по-прежнему не поменять: WITH CHECK оставляет
-- строку ученической, а повышение до преподавателя — отдельная политика
-- «Superadmin update roles».
DROP POLICY IF EXISTS "Staff can update student profiles" ON public.user_profiles;
CREATE POLICY "Staff can update student profiles" ON public.user_profiles
  FOR UPDATE TO authenticated
  USING (private.is_staff() AND role = 'student')
  WITH CHECK (private.is_staff() AND role = 'student');

-- ══════════════════════════════════════════════════════════════
-- Блок «Ключевые даты» на главной
-- ══════════════════════════════════════════════════════════════
--
-- Живёт в landing_config рядом с плашкой hero: та же единственная строка,
-- публичное чтение, правит суперадмин.
--
-- key_dates — jsonb-массив вида
--   [{"date": "до 20 сентября", "label": "Мотивационное письмо и анкета"}]
-- порядок элементов = порядок карточек на странице.
--
-- key_dates_published — рубильник. Пока выключен, блока на сайте нет, сколько
-- бы дат ни лежало в черновике. Сама строка landing_config читается публично
-- (там же текст плашки), так что черновик датами не секрет от того, кто полезет
-- в API напрямую, — рубильник про то, что видят посетители страницы.

ALTER TABLE public.landing_config
  ADD COLUMN IF NOT EXISTS key_dates_published boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS key_dates_title text NOT NULL DEFAULT 'Ключевые даты',
  ADD COLUMN IF NOT EXISTS key_dates_note text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS key_dates jsonb NOT NULL DEFAULT '[]'::jsonb;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.landing_config'::regclass
      AND conname = 'landing_config_key_dates_shape'
  ) THEN
    ALTER TABLE public.landing_config
      ADD CONSTRAINT landing_config_key_dates_shape
      CHECK (
        jsonb_typeof(key_dates) = 'array'
        AND jsonb_array_length(key_dates) <= 12
      );
  END IF;
END $$;

-- Заготовка черновика: заполняем, только пока список пуст, чтобы прогон
-- schema.sql не затирал отредактированные даты. Блок не опубликован.
UPDATE public.landing_config
SET key_dates = jsonb_build_array(
  jsonb_build_object('date', 'до 20 сентября', 'label', 'Мотивационное письмо и анкета'),
  jsonb_build_object('date', '7–20 сентября', 'label', 'Отборочный контест'),
  jsonb_build_object('date', 'начало октября', 'label', 'Старт курса')
)
WHERE id = 1 AND key_dates = '[]'::jsonb;

-- ══════════════════════════════════════════════════════════════
-- Кто стоит за ответом формы: яндекс-логин и почта для связи
-- ══════════════════════════════════════════════════════════════
--
-- Яндекс.Формы не сохраняли, с какого аккаунта их отправили: колонки «Логин»
-- и «Эмейл» в выгрузках пусты — подстановка данных авторизованного
-- пользователя в форме была выключена. Отсюда анкеты без аккаунта, аккаунты
-- без анкеты, и настоящая почта для связи, которая живёт только внутри
-- ответа формы.
--
-- yandex_login — логин Яндекс ID (вида `ivanov.ii`). Приходит при каждом
--   входе как preferred_username (functions/yandex-userinfo), но до сих пор
--   нигде не сохранялся. Этим же логином подписаны участники в мониторе
--   Яндекс.Контеста, так что посылки связываются с аккаунтом точным
--   совпадением, без угадывания. Не путать с user_profiles.login: тот про
--   вход по логину и паролю и выводится из auth.users.email.
--
-- contact_email — почта, которую человек написал внутри анкеты. Отдельно от
--   recovery_email: тот про восстановление доступа и его заполняет сам
--   пользователь, а этот — итог сопоставления, его ставит админ.

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS yandex_login text,
  ADD COLUMN IF NOT EXISTS contact_email text;

-- Уникальным не делаем: у Яндекса бывают алиасы логина, и разъехавшиеся
-- данные не должны ломать вход живому человеку.
CREATE INDEX IF NOT EXISTS user_profiles_yandex_login_idx
  ON public.user_profiles (lower(yandex_login))
  WHERE yandex_login IS NOT NULL;

-- Логин из метаданных входа. `preferred_username` подставляет наш прокси
-- userinfo, `login` — то, что отдал сам Яндекс.
CREATE OR REPLACE FUNCTION public.extract_oauth_login(p_metadata jsonb)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT lower(COALESCE(
    NULLIF(trim(p_metadata->>'preferred_username'), ''),
    NULLIF(trim(p_metadata->>'login'), '')
  ));
$$;

REVOKE ALL ON FUNCTION public.extract_oauth_login(jsonb) FROM PUBLIC, anon, authenticated;

-- Логин Яндекса у пользователя — из его identity, а не из raw_user_meta_data.
--
-- С появлением привязки аккаунтов метаданные перестали быть надёжным
-- источником: у человека, который завёл вход по паролю и потом привязал
-- Яндекс ID, там лежит и наш собственный login. Identity провайдера email
-- в выборку не попадает, поэтому наш login сюда не просочится, а якорь для
-- монитора Контеста находится независимо от того, чем человек вошёл сейчас.
--
-- Один источник на синхронизацию и на защитный триггер: разъедутся — вход
-- у привязанных аккаунтов начнёт падать на проверке.
CREATE OR REPLACE FUNCTION public.user_yandex_login(p_user uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = auth, public
AS $$
  SELECT lower(NULLIF(trim(COALESCE(
           i.identity_data->>'preferred_username',
           i.identity_data->>'login'
         )), ''))
    FROM auth.identities i
   WHERE i.user_id = p_user
     AND i.provider <> 'email'
   ORDER BY i.last_sign_in_at DESC NULLS LAST
   LIMIT 1;
$$;

REVOKE ALL ON FUNCTION public.user_yandex_login(uuid) FROM PUBLIC, anon, authenticated;

-- Первый вход: у аккаунтов Яндекс ID сразу запоминаем логин. У входа по
-- логину и паролю в метаданных лежит свой login, к Яндексу он не относится —
-- поэтому колонку заполняем только когда технического адреса нет.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public
AS $$
DECLARE
  v_role text;
  v_login text;
  v_display_name text;
BEGIN
  IF private.is_allowlisted_superadmin_email(COALESCE(new.email, '')) THEN
    v_role := 'superadmin';
  ELSE
    v_role := 'student';
  END IF;

  v_login := private.login_from_email(new.email);
  v_display_name := COALESCE(
    NULLIF(public.extract_oauth_display_name(new.raw_user_meta_data), ''),
    v_login,
    ''
  );

  INSERT INTO public.user_profiles (
    id, display_name, role, email, login, recovery_email, yandex_login
  )
  VALUES (
    new.id,
    v_display_name,
    v_role,
    new.email,
    v_login,
    CASE
      WHEN v_login IS NULL THEN NULL
      ELSE lower(NULLIF(trim(new.raw_user_meta_data->>'recovery_email'), ''))
    END,
    CASE
      WHEN v_login IS NULL THEN public.extract_oauth_login(new.raw_user_meta_data)
      ELSE NULL
    END
  );
  RETURN new;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon, authenticated, public;

-- Повторный вход: логин Яндекс ID подтягиваем тем, кто зарегистрировался до
-- появления колонки. Сохранённое значение не затираем пустым — метаданные
-- могут прийти без логина, а терять якорь для сопоставления нельзя.
CREATE OR REPLACE FUNCTION public.sync_oauth_user_profile(
  p_privacy_consent boolean DEFAULT false,
  p_privacy_version text DEFAULT NULL
)
RETURNS public.user_profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public
AS $$
DECLARE
  v_user auth.users%ROWTYPE;
  v_profile public.user_profiles;
  v_display_name text;
  v_yandex_login text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_user FROM auth.users WHERE id = auth.uid();
  IF NOT FOUND THEN
    RAISE EXCEPTION 'user_not_found';
  END IF;

  v_display_name := public.extract_oauth_display_name(v_user.raw_user_meta_data);
  -- Логин Яндекса берём из самой identity, а не из метаданных пользователя.
  -- Раньше здесь стояла проверка «нет технического адреса — значит Яндекс»:
  -- она защищала от того, что при входе по паролю в метаданных лежит наш
  -- собственный login. Но с появлением привязки аккаунтов у человека может
  -- быть и технический адрес, и Яндекс ID сразу, и та проверка навсегда
  -- оставляла бы ему yandex_login пустым — а по нему участник связывается
  -- с монитором Контеста. Identity провайдера email в выборку не попадает,
  -- поэтому наш login сюда не просочится.
  v_yandex_login := public.user_yandex_login(auth.uid());

  SELECT * INTO v_profile FROM public.user_profiles WHERE id = auth.uid();
  IF NOT FOUND THEN
    INSERT INTO public.user_profiles (id, display_name, role, email, yandex_login)
    VALUES (
      auth.uid(),
      v_display_name,
      CASE
        WHEN private.is_allowlisted_superadmin_email(COALESCE(v_user.email, '')) THEN 'superadmin'
        ELSE 'student'
      END,
      v_user.email,
      v_yandex_login
    )
    RETURNING * INTO v_profile;
  ELSE
    UPDATE public.user_profiles
    SET
      email = COALESCE(v_user.email, v_profile.email),
      yandex_login = COALESCE(v_yandex_login, v_profile.yandex_login),
      display_name = CASE
        WHEN NULLIF(trim(v_profile.display_name), '') IS NOT NULL THEN v_profile.display_name
        ELSE v_display_name
      END,
      privacy_consent_at = CASE
        WHEN p_privacy_consent AND privacy_consent_at IS NULL THEN now()
        ELSE privacy_consent_at
      END,
      privacy_policy_version = CASE
        WHEN p_privacy_consent AND privacy_policy_version IS NULL THEN p_privacy_version
        ELSE privacy_policy_version
      END,
      updated_at = now()
    WHERE id = auth.uid()
    RETURNING * INTO v_profile;
  END IF;

  RETURN v_profile;
END;
$$;

REVOKE ALL ON FUNCTION public.sync_oauth_user_profile(boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_oauth_user_profile(boolean, text) TO authenticated;

-- Заполнить логин у всех, у кого есть identity Яндекса: и у тех, кто завёлся
-- до появления колонки, и у тех, кто пришёл по паролю и привязал Яндекс ID.
UPDATE public.user_profiles p
SET yandex_login = public.user_yandex_login(p.id)
WHERE p.yandex_login IS NULL
  AND public.user_yandex_login(p.id) IS NOT NULL;

-- Оба новых поля — якоря личности, сам участник их не трогает: yandex_login
-- держит связь с монитором контеста, contact_email решает, куда писать о
-- зачислении. Логин разрешено только подтянуть из метаданных входа — ровно
-- то, что делает sync_oauth_user_profile.
CREATE OR REPLACE FUNCTION public.guard_user_profile_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- SQL Editor, demo seeds, auth triggers (no JWT)
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  IF private.is_superadmin() THEN
    RETURN NEW;
  END IF;

  IF private.is_staff() AND auth.uid() IS DISTINCT FROM OLD.id THEN
    RETURN NEW;
  END IF;

  IF auth.uid() = OLD.id THEN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'role';
    END IF;
    IF NEW.is_enrolled IS DISTINCT FROM OLD.is_enrolled THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'is_enrolled';
    END IF;
    -- Почту разрешено только подтянуть из Яндекс ID (sync_oauth_user_profile), не подменить
    IF NEW.email IS DISTINCT FROM OLD.email
      AND NEW.email IS DISTINCT FROM (SELECT u.email FROM auth.users u WHERE u.id = OLD.id) THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'email';
    END IF;
    IF NEW.yandex_login IS DISTINCT FROM OLD.yandex_login
      AND NEW.yandex_login IS DISTINCT FROM public.user_yandex_login(OLD.id) THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'yandex_login';
    END IF;
    IF NEW.contact_email IS DISTINCT FROM OLD.contact_email THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'contact_email';
    END IF;
    IF NEW.enrolled_course_id IS DISTINCT FROM OLD.enrolled_course_id THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'enrolled_course_id';
    END IF;
    IF NEW.stage1_score IS DISTINCT FROM OLD.stage1_score THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage1_score';
    END IF;
    IF NEW.stage2_score IS DISTINCT FROM OLD.stage2_score THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage2_score';
    END IF;
    IF NEW.selection_rejected IS DISTINCT FROM OLD.selection_rejected THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'selection_rejected';
    END IF;
    IF NEW.selection_waitlisted IS DISTINCT FROM OLD.selection_waitlisted THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'selection_waitlisted';
    END IF;

    IF NEW.stage1_status IS DISTINCT FROM OLD.stage1_status THEN
      IF NEW.stage1_status IN ('passed', 'failed')
        OR NOT (
          (OLD.stage1_status = 'pending' AND NEW.stage1_status = 'submitted')
          OR (OLD.stage1_status = 'submitted' AND NEW.stage1_status = 'pending' AND OLD.stage1_score IS NULL)
        ) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage1_status';
      END IF;
    END IF;

    IF NEW.stage2_status IS DISTINCT FROM OLD.stage2_status THEN
      IF NEW.stage2_status IN ('passed', 'failed')
        OR NOT (
          (OLD.stage2_status = 'pending' AND NEW.stage2_status = 'submitted')
          OR (OLD.stage2_status = 'submitted' AND NEW.stage2_status = 'pending' AND OLD.stage2_score IS NULL)
        ) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage2_status';
      END IF;
    END IF;

    IF OLD.stage1_viewed_at IS NOT NULL
      AND NEW.stage1_viewed_at IS DISTINCT FROM OLD.stage1_viewed_at THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage1_viewed_at';
    END IF;

    IF OLD.stage2_viewed_at IS NOT NULL
      AND NEW.stage2_viewed_at IS DISTINCT FROM OLD.stage2_viewed_at THEN
      RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'stage2_viewed_at';
    END IF;

    IF NEW.teacher_application IS DISTINCT FROM OLD.teacher_application THEN
      IF NOT (OLD.teacher_application = false AND NEW.teacher_application = true) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'teacher_application';
      END IF;
    END IF;

    IF NEW.teacher_application_rejected IS DISTINCT FROM OLD.teacher_application_rejected THEN
      IF NOT (OLD.teacher_application_rejected = true AND NEW.teacher_application_rejected = false) THEN
        RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501', MESSAGE = 'teacher_application_rejected';
      END IF;
    END IF;

    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'profile_update_forbidden' USING ERRCODE = '42501';
END;
$$;

REVOKE ALL ON FUNCTION public.guard_user_profile_update() FROM PUBLIC, anon, authenticated;

-- ══════════════════════════════════════════════════════════════
-- Подтверждённые связи «ответ формы ↔ аккаунт»
-- ══════════════════════════════════════════════════════════════
--
-- Одна строка — один разобранный ответ формы, привязанный к аккаунту.
-- Инструмент сопоставления в админке пишет сюда только то, что человек
-- подтвердил или что сошлось по точному признаку (почта, логин); догадки
-- остаются в интерфейсе и в базу не попадают.
--
-- source_file и source_row нужны, чтобы вернуться к исходной строке выгрузки
-- и перепроверить решение. Сами файлы разбираются в браузере; на сайте
-- хранится только то, что из них прочитано, — см. selection_uploads ниже.
--
-- Таблица под суперадмином целиком: здесь настоящие контактные почты,
-- собранные вне сайта, и ими же подписаны решения о зачислении.

CREATE TABLE IF NOT EXISTS public.selection_form_links (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.user_profiles(id) ON DELETE CASCADE,
  form_kind text NOT NULL CHECK (form_kind IN ('questionnaire', 'essay', 'contest')),
  -- Номер ответа в выгрузке: колонка ID у Форм, ID участника у Контеста.
  -- По нему узнаём тот же ответ при повторной загрузке файла.
  answer_key text,
  -- Итог быстрой проверки честности (для контеста): предположение с доводами.
  review_note text,
  contact_email text,
  form_name text NOT NULL DEFAULT '',
  form_submitted_at timestamptz,
  -- Ссылка на присланную работу. Отметка «я отправил» на сайте показывает
  -- только намерение; сданным этап считается, когда есть эта ссылка.
  work_url text,
  source_file text NOT NULL DEFAULT '',
  source_row integer,
  match_score integer,
  match_signals text[] NOT NULL DEFAULT '{}',
  confirmed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS selection_form_links_kind_idx
  ON public.selection_form_links (form_kind);

-- У человека бывает несколько отправок одной формы: переслал эссе, заполнил
-- анкету дважды. Все они — его, и выбрасывать ни одну нельзя. Поэтому связь
-- хранится на ответ: ответ принадлежит одному человеку, у человека ответов
-- сколько угодно. Раньше было «одна связь на человека и форму» — это
-- ограничение снимаем.
ALTER TABLE public.selection_form_links
  ADD COLUMN IF NOT EXISTS answer_key text;

-- Проверка честности контеста: сайт пишет предположение с доводами при
-- разборе архива посылок, а хранится оно рядом со связью — чтобы было видно в
-- карте участников и после перезагрузки.
ALTER TABLE public.selection_form_links
  ADD COLUMN IF NOT EXISTS review_note text;

ALTER TABLE public.selection_form_links
  DROP CONSTRAINT IF EXISTS selection_form_links_user_id_form_kind_key;

CREATE UNIQUE INDEX IF NOT EXISTS selection_form_links_answer_idx
  ON public.selection_form_links (form_kind, answer_key);

CREATE INDEX IF NOT EXISTS selection_form_links_user_kind_idx
  ON public.selection_form_links (user_id, form_kind);

ALTER TABLE public.selection_form_links ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Superadmin manage form links" ON public.selection_form_links;
CREATE POLICY "Superadmin manage form links" ON public.selection_form_links
  FOR ALL TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

-- Подтверждение разбора: сотня связей приезжает одним вызовом, иначе браузер
-- шлёт сотню запросов и половина может лечь. Заодно почта из анкеты попадает
-- в профиль — у входов по логину она единственный рабочий адрес.
CREATE OR REPLACE FUNCTION public.superadmin_apply_form_links(p_links jsonb)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count integer := 0;
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  IF jsonb_typeof(p_links) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'links_not_an_array';
  END IF;

  -- Ключ ответа: номер отправки из выгрузки (колонка ID у Форм, ID участника
  -- у Контеста). Клиент, собранный до этой правки, ключа не шлёт — тогда
  -- ведём себя по-старому: одна связь на человека и форму.
  DROP TABLE IF EXISTS pg_temp.incoming;
  CREATE TEMP TABLE incoming ON COMMIT DROP AS
  SELECT
    (item->>'user_id')::uuid AS user_id,
    item->>'form_kind' AS form_kind,
    COALESCE(NULLIF(trim(item->>'answer_key'), ''), 'legacy:' || (item->>'user_id')) AS answer_key,
    lower(NULLIF(trim(item->>'contact_email'), '')) AS contact_email,
    COALESCE(NULLIF(trim(item->>'form_name'), ''), '') AS form_name,
    NULLIF(item->>'form_submitted_at', '')::timestamptz AS form_submitted_at,
    NULLIF(trim(item->>'work_url'), '') AS work_url,
    NULLIF(trim(item->>'review_note'), '') AS review_note,
    COALESCE(NULLIF(trim(item->>'source_file'), ''), '') AS source_file,
    NULLIF(item->>'source_row', '')::integer AS source_row,
    NULLIF(item->>'match_score', '')::integer AS match_score,
    COALESCE(
      ARRAY(SELECT jsonb_array_elements_text(item->'match_signals')),
      '{}'::text[]
    ) AS match_signals
  FROM jsonb_array_elements(p_links) AS item;

  -- Один и тот же ответ дважды в пачке — значит, где-то разошлось: ответ
  -- принадлежит одному человеку. А вот у человека ответов может быть много.
  IF EXISTS (
    SELECT 1 FROM incoming GROUP BY form_kind, answer_key HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION 'duplicate_links';
  END IF;

  -- Связи, сохранённые до появления ключей, — по одной на человека и форму.
  -- Как только тот же человек приходит с ответами по ключам, старая
  -- безымянная связь больше не нужна: её заменяют версии.
  DELETE FROM public.selection_form_links l
  USING (SELECT DISTINCT user_id, form_kind FROM incoming WHERE answer_key NOT LIKE 'legacy:%') AS fresh
  WHERE l.user_id = fresh.user_id
    AND l.form_kind = fresh.form_kind
    AND (l.answer_key IS NULL OR l.answer_key LIKE 'legacy:%');

  INSERT INTO public.selection_form_links (
    user_id, form_kind, answer_key, contact_email, form_name, form_submitted_at, work_url,
    review_note, source_file, source_row, match_score, match_signals, confirmed_by, updated_at
  )
  SELECT
    user_id, form_kind, answer_key, contact_email, form_name, form_submitted_at, work_url,
    review_note, source_file, source_row, match_score, match_signals, auth.uid(), now()
  FROM incoming
  ON CONFLICT (form_kind, answer_key) DO UPDATE SET
    -- Ответ передали другому человеку — он переезжает целиком.
    user_id = EXCLUDED.user_id,
    contact_email = EXCLUDED.contact_email,
    form_name = EXCLUDED.form_name,
    form_submitted_at = EXCLUDED.form_submitted_at,
    -- Пустую ссылку не пишем поверх найденной: повторный разбор файла без
    -- колонки с работой не должен стирать уже известную работу.
    work_url = COALESCE(EXCLUDED.work_url, public.selection_form_links.work_url),
    review_note = COALESCE(EXCLUDED.review_note, public.selection_form_links.review_note),
    source_file = EXCLUDED.source_file,
    source_row = EXCLUDED.source_row,
    match_score = EXCLUDED.match_score,
    match_signals = EXCLUDED.match_signals,
    confirmed_by = EXCLUDED.confirmed_by,
    updated_at = now();

  GET DIAGNOSTICS v_count = ROW_COUNT;

  -- Адрес берём из анкеты: в остальных формах поля почты просто нет, а если
  -- когда-нибудь появится — анкета всё равно свежее и полнее.
  WITH touched AS (
    SELECT DISTINCT user_id FROM incoming
  ),
  best AS (
    SELECT DISTINCT ON (l.user_id) l.user_id, l.contact_email
    FROM public.selection_form_links l
    JOIN touched t ON t.user_id = l.user_id
    WHERE l.contact_email IS NOT NULL
    ORDER BY l.user_id, (l.form_kind = 'questionnaire') DESC, l.updated_at DESC
  )
  UPDATE public.user_profiles p
  SET contact_email = best.contact_email, updated_at = now()
  FROM best
  WHERE best.user_id = p.id
    AND p.contact_email IS DISTINCT FROM best.contact_email;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_apply_form_links(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.superadmin_apply_form_links(jsonb) TO authenticated;

-- Снять связь: заодно убираем почту из профиля, иначе в выгрузке останется
-- адрес от разбора, который только что признали ошибочным.
CREATE OR REPLACE FUNCTION public.superadmin_clear_form_link(
  target_user_id uuid,
  target_form_kind text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.selection_form_links
  WHERE user_id = target_user_id AND form_kind = target_form_kind;

  UPDATE public.user_profiles p
  SET
    contact_email = (
      SELECT l.contact_email
      FROM public.selection_form_links l
      WHERE l.user_id = p.id AND l.contact_email IS NOT NULL
      ORDER BY (l.form_kind = 'questionnaire') DESC, l.updated_at DESC
      LIMIT 1
    ),
    updated_at = now()
  WHERE p.id = target_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_clear_form_link(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.superadmin_clear_form_link(uuid, text) TO authenticated;

-- Одна связь из карты участников: ответ привязан не к тому человеку —
-- переносим его к другому, целиком, по id связи. Прежние доводы («логин
-- совпал») к новому человеку отношения не имеют, поэтому стираются: связь
-- теперь ручная. Почта для связи пересчитывается у обоих.
CREATE OR REPLACE FUNCTION public.superadmin_move_form_link(
  p_link_id uuid,
  p_target_user_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_from uuid;
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  SELECT user_id INTO v_from FROM public.selection_form_links WHERE id = p_link_id;
  IF v_from IS NULL THEN
    RAISE EXCEPTION 'link_not_found';
  END IF;

  UPDATE public.selection_form_links
  SET
    user_id = p_target_user_id,
    match_score = NULL,
    match_signals = '{}',
    confirmed_by = auth.uid(),
    updated_at = now()
  WHERE id = p_link_id;

  UPDATE public.user_profiles p
  SET
    contact_email = (
      SELECT l.contact_email
      FROM public.selection_form_links l
      WHERE l.user_id = p.id AND l.contact_email IS NOT NULL
      ORDER BY (l.form_kind = 'questionnaire') DESC, l.updated_at DESC
      LIMIT 1
    ),
    updated_at = now()
  WHERE p.id IN (v_from, p_target_user_id);
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_move_form_link(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.superadmin_move_form_link(uuid, uuid) TO authenticated;

-- Снять одну связь, а не все ответы формы у человека: у него их бывает
-- несколько (второй аккаунт в Контесте, пересланное эссе), и ошибочным
-- может быть только один.
CREATE OR REPLACE FUNCTION public.superadmin_delete_form_link(p_link_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid;
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.selection_form_links
  WHERE id = p_link_id
  RETURNING user_id INTO v_user;

  -- Уже снята — например, из соседней вкладки: делать нечего.
  IF v_user IS NULL THEN
    RETURN;
  END IF;

  UPDATE public.user_profiles p
  SET
    contact_email = (
      SELECT l.contact_email
      FROM public.selection_form_links l
      WHERE l.user_id = p.id AND l.contact_email IS NOT NULL
      ORDER BY (l.form_kind = 'questionnaire') DESC, l.updated_at DESC
      LIMIT 1
    ),
    updated_at = now()
  WHERE p.id = v_user;
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_delete_form_link(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.superadmin_delete_form_link(uuid) TO authenticated;

-- Сбросить сопоставление и начать заново: все связи одной формы или всех
-- сразу. Почта для связи в профилях берётся из связей, поэтому у затронутых
-- людей она пересчитывается — остаётся из уцелевших связей или пропадает.
CREATE OR REPLACE FUNCTION public.superadmin_clear_form_links(target_form_kind text DEFAULT NULL)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count integer := 0;
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  IF target_form_kind IS NOT NULL
    AND target_form_kind NOT IN ('questionnaire', 'essay', 'contest') THEN
    RAISE EXCEPTION 'unknown_form_kind';
  END IF;

  DROP TABLE IF EXISTS pg_temp.cleared_users;
  CREATE TEMP TABLE cleared_users ON COMMIT DROP AS
  SELECT DISTINCT user_id
  FROM public.selection_form_links
  WHERE target_form_kind IS NULL OR form_kind = target_form_kind;

  DELETE FROM public.selection_form_links
  WHERE target_form_kind IS NULL OR form_kind = target_form_kind;

  GET DIAGNOSTICS v_count = ROW_COUNT;

  UPDATE public.user_profiles p
  SET
    contact_email = (
      SELECT l.contact_email
      FROM public.selection_form_links l
      WHERE l.user_id = p.id AND l.contact_email IS NOT NULL
      ORDER BY (l.form_kind = 'questionnaire') DESC, l.updated_at DESC
      LIMIT 1
    ),
    updated_at = now()
  WHERE p.id IN (SELECT user_id FROM cleared_users);

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_clear_form_links(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.superadmin_clear_form_links(text) TO authenticated;

-- ══════════════════════════════════════════════════════════════
-- Загруженные выгрузки разбора
-- ══════════════════════════════════════════════════════════════
--
-- Разбор выгрузок переживает перезагрузку страницы и виден всем
-- суперадминам: здесь лежит то, что браузер прочитал из файлов. Таблица —
-- целиком, чтобы колонки можно было переразметить; рядом разметка, сдвиг
-- часового пояса и ручные решения по строкам («это он», «не сопоставлять»):
-- без них после перезагрузки снятая связь тут же сопоставилась бы заново.
--
-- Сам zip Контеста не храним: из архива берутся только посылки — номера,
-- вердикты, короткие ответы и даты внутри решений, а таблица участников
-- склеивается из них и монитора заново.
--
-- Личные данные тех же людей, что и в selection_form_links, — и доступ тот
-- же: только суперадмин.

CREATE TABLE IF NOT EXISTS public.selection_uploads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  form_kind text NOT NULL CHECK (form_kind IN ('questionnaire', 'essay', 'contest')),
  file_name text NOT NULL DEFAULT '',
  -- Прочитанная таблица: {"headers": [...], "rows": [[...], ...]}. У контеста
  -- пустая — она собирается из архива и монитора.
  table_data jsonb NOT NULL DEFAULT '{"headers": [], "rows": []}'::jsonb,
  -- Разметка колонок; пусто — определить заново по заголовкам.
  mapping jsonb,
  offset_hours real NOT NULL DEFAULT 0,
  -- Контест: участники и посылки архива, монитор, момент сборки архива.
  contest jsonb,
  -- Ручные решения по номеру строки: id аккаунта или null — «не сопоставлять».
  overrides jsonb NOT NULL DEFAULT '{}'::jsonb,
  uploaded_by uuid DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.selection_uploads ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Superadmin manage selection uploads" ON public.selection_uploads;
CREATE POLICY "Superadmin manage selection uploads" ON public.selection_uploads
  FOR ALL TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

-- ══════════════════════════════════════════════════════════════
-- Предзаполнение форм: чтобы археология больше не понадобилась
-- ══════════════════════════════════════════════════════════════
--
-- Яндекс.Формы умеют принимать ответ на вопрос через параметр адреса
-- (`?answer_short_text_123456=<значение>`). Заводим в форме короткий вопрос
-- «код участника», сайт открывает iframe с подставленным id аккаунта — и
-- каждый ответ сразу подписан, сопоставлять руками нечего.
--
-- Имя параметра у каждой формы своё: в него входит id вопроса. Пустая строка
-- значит «не подставлять», это и есть состояние по умолчанию — на текущих
-- формах такого вопроса нет.

ALTER TABLE public.selection_stage_config
  ADD COLUMN IF NOT EXISTS questionnaire_prefill_param text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS essay_prefill_param text NOT NULL DEFAULT '';

-- ══════════════════════════════════════════════════════════════
-- Инструкция к контесту этапа 2
-- ══════════════════════════════════════════════════════════════
--
-- Участники не до конца понимали, как проходит контест: сколько на него
-- времени, куда и в каком виде загружать письменные решения. Текст
-- (Markdown) показывается над кнопкой перехода в контест — вместе со
-- ссылкой, то есть только после публикации. Пустая строка — блока нет.

ALTER TABLE public.selection_stage_config
  ADD COLUMN IF NOT EXISTS contest_instructions text NOT NULL DEFAULT '';

-- Служебные аккаунты Контеста — подписи, под которыми организаторы сами
-- решали соревнование. Проверка честности участников их не учитывает:
-- иначе организатор, проверявший задачи, выглядит вторым аккаунтом
-- участника, за которым «сдавал следом».
ALTER TABLE public.selection_stage_config
  ADD COLUMN IF NOT EXISTS contest_staff text[] NOT NULL DEFAULT '{}';

-- ══════════════════════════════════════════════════════════════
-- Ссылка на присланную работу
-- ══════════════════════════════════════════════════════════════
--
-- Отметка «я отправил» на сайте говорит только о намерении: человек мог
-- нажать кнопку и ничего не прислать. Сданным этап считается тогда, когда в
-- выгрузке формы есть ссылка на работу, поэтому она хранится рядом со связью
-- и видна в карте участников.

ALTER TABLE public.selection_form_links
  ADD COLUMN IF NOT EXISTS work_url text;

-- ══════════════════════════════════════════════════════════════
-- Расписание, лекции и ДЗ — одни события; группы адресатов
-- ══════════════════════════════════════════════════════════════
--
-- Лекция или семинар — это событие расписания (время, длительность, ссылка
-- на трансляцию, группы) и страница с материалами: запись, конспект. Связь
-- держит schedule_events.lesson_page_id. Время, название и группы принадлежат
-- событию; страница получает их копию триггером — так список лекций и права
-- учеников не ходят в расписание. Удалили страницу — уходит и событие
-- (каскад); удалили событие — материалы остаются во вкладке.
--
-- ДЗ событий не создаёт: дедлайн попадает в календарь прямо из
-- homework_pages.due_at.
--
-- group_ids: пустой массив — для всех зачисленных, иначе только участникам
-- перечисленных групп. У события раньше была одна group_id; она остаётся ради
-- вкладок старой версии и переносится в group_ids (см. триггер ниже).

ALTER TABLE public.schedule_events
  ADD COLUMN IF NOT EXISTS group_ids uuid[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS lesson_page_id uuid REFERENCES public.lesson_pages(id) ON DELETE CASCADE;

-- У страницы материалов — не больше одного события.
CREATE UNIQUE INDEX IF NOT EXISTS schedule_events_lesson_page_idx
  ON public.schedule_events (lesson_page_id)
  WHERE lesson_page_id IS NOT NULL;

ALTER TABLE public.lesson_pages
  ADD COLUMN IF NOT EXISTS group_ids uuid[] NOT NULL DEFAULT '{}';

ALTER TABLE public.homework_pages
  ADD COLUMN IF NOT EXISTS group_ids uuid[] NOT NULL DEFAULT '{}';

-- Перенос единственной группы. Новая версия держит group_id равной
-- единственной группе или NULL, так что повторный прогон ничего не вернёт.
UPDATE public.schedule_events
SET group_ids = ARRAY[group_id]
WHERE group_id IS NOT NULL AND group_ids = '{}';

-- Вкладки старой версии пишут только group_id — переносим её в group_ids,
-- иначе событие группы стало бы видно всем зачисленным.
CREATE OR REPLACE FUNCTION public.schedule_event_legacy_group()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.group_ids = '{}' AND NEW.group_id IS NOT NULL THEN
      NEW.group_ids := ARRAY[NEW.group_id];
    END IF;
  ELSIF NEW.group_id IS DISTINCT FROM OLD.group_id
    AND NEW.group_ids IS NOT DISTINCT FROM OLD.group_ids THEN
    NEW.group_ids := CASE WHEN NEW.group_id IS NULL THEN '{}'::uuid[] ELSE ARRAY[NEW.group_id] END;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS schedule_event_legacy_group ON public.schedule_events;
CREATE TRIGGER schedule_event_legacy_group
  BEFORE INSERT OR UPDATE ON public.schedule_events
  FOR EACH ROW EXECUTE FUNCTION public.schedule_event_legacy_group();

-- Название, дата и группы страницы материалов — копия её события. Дата
-- считается по Москве: по ней сортируется список лекций.
CREATE OR REPLACE FUNCTION public.sync_lesson_page_from_event()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.lesson_page_id IS NULL THEN
    RETURN NEW;
  END IF;

  UPDATE public.lesson_pages
  SET
    title = NEW.title,
    lesson_date = (NEW.scheduled_at AT TIME ZONE 'Europe/Moscow')::date,
    group_ids = NEW.group_ids
  WHERE id = NEW.lesson_page_id
    AND (title, lesson_date, group_ids) IS DISTINCT FROM
        (NEW.title, (NEW.scheduled_at AT TIME ZONE 'Europe/Moscow')::date, NEW.group_ids);

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS sync_lesson_page_from_event ON public.schedule_events;
CREATE TRIGGER sync_lesson_page_from_event
  AFTER INSERT OR UPDATE ON public.schedule_events
  FOR EACH ROW EXECUTE FUNCTION public.sync_lesson_page_from_event();

REVOKE ALL ON FUNCTION public.schedule_event_legacy_group() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sync_lesson_page_from_event() FROM PUBLIC, anon, authenticated;

-- Группы текущего пользователя. В политиках зовётся как (SELECT …), чтобы
-- считаться один раз на запрос, а не на каждую строку.
CREATE OR REPLACE FUNCTION private.my_group_ids()
RETURNS uuid[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(array_agg(gm.group_id), '{}'::uuid[])
  FROM public.group_members gm
  WHERE gm.user_id = auth.uid();
$$;

REVOKE ALL ON FUNCTION private.my_group_ids() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.my_group_ids() TO authenticated;

DROP POLICY IF EXISTS "Enrolled students read schedule events" ON public.schedule_events;
CREATE POLICY "Enrolled students read schedule events" ON public.schedule_events
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles
      WHERE id = auth.uid() AND is_enrolled = true
    )
    AND (group_ids = '{}' OR group_ids && (SELECT private.my_group_ids()))
  );

DROP POLICY IF EXISTS "Enrolled read published lesson pages" ON public.lesson_pages;
CREATE POLICY "Enrolled read published lesson pages" ON public.lesson_pages
  FOR SELECT TO authenticated
  USING (
    is_published
    AND EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_enrolled = true
    )
    AND (group_ids = '{}' OR group_ids && (SELECT private.my_group_ids()))
  );

DROP POLICY IF EXISTS "Enrolled read published lesson blocks" ON public.lesson_page_blocks;
CREATE POLICY "Enrolled read published lesson blocks" ON public.lesson_page_blocks
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.lesson_pages lp
      JOIN public.user_profiles up ON up.id = auth.uid()
      WHERE lp.id = lesson_page_blocks.page_id
        AND lp.is_published
        AND up.is_enrolled = true
        AND (lp.group_ids = '{}' OR lp.group_ids && (SELECT private.my_group_ids()))
    )
  );

DROP POLICY IF EXISTS "Enrolled read published homework pages" ON public.homework_pages;
CREATE POLICY "Enrolled read published homework pages" ON public.homework_pages
  FOR SELECT TO authenticated
  USING (
    is_published
    AND EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_enrolled = true
    )
    AND (group_ids = '{}' OR group_ids && (SELECT private.my_group_ids()))
  );

DROP POLICY IF EXISTS "Enrolled read published homework page blocks" ON public.homework_page_blocks;
CREATE POLICY "Enrolled read published homework page blocks" ON public.homework_page_blocks
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.homework_pages hp
      JOIN public.user_profiles up ON up.id = auth.uid()
      WHERE hp.id = homework_page_blocks.page_id
        AND hp.is_published
        AND up.is_enrolled = true
        AND (hp.group_ids = '{}' OR hp.group_ids && (SELECT private.my_group_ids()))
    )
  );

-- ══════════════════════════════════════════════════════════════
-- Последний визит на сайт
-- ══════════════════════════════════════════════════════════════
--
-- Вход (auth.users.last_sign_in_at) тут не годится: сессия живёт неделями,
-- и человек, заходящий каждый день, выглядел бы пропавшим. Сайт сам отмечает
-- визит, пока вкладка открыта; чаще раза в пять минут запись не меняется.

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS last_seen_at timestamptz;

-- Кому визит ещё не отмечен, ставим время последнего входа: визит был не
-- раньше него. Первое же посещение сайта запишет точное время.
UPDATE public.user_profiles p
SET last_seen_at = u.last_sign_in_at
FROM auth.users u
WHERE p.id = u.id
  AND p.last_seen_at IS NULL
  AND u.last_sign_in_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.touch_last_seen()
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.user_profiles
  SET last_seen_at = now()
  WHERE id = auth.uid()
    AND (last_seen_at IS NULL OR last_seen_at < now() - interval '5 minutes');
$$;

REVOKE ALL ON FUNCTION public.touch_last_seen() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.touch_last_seen() TO authenticated;

-- ══════════════════════════════════════════════════════════════
-- Занятие видно ученикам вместе со своей страницей
-- ══════════════════════════════════════════════════════════════
--
-- Лекция или семинар со страницей — одно занятие: карточка в расписании
-- показывает то, что на странице (обложку, время, ссылку), и ведёт на неё.
-- Пока страница черновик, ученики не видят ни её, ни карточку — так
-- «Черновик — ученики не видят» в редакторе правда и для расписания.
-- События без страницы (вебинар, экзамен, консультация, старые занятия)
-- видны, как раньше.

DROP POLICY IF EXISTS "Enrolled students read schedule events" ON public.schedule_events;
CREATE POLICY "Enrolled students read schedule events" ON public.schedule_events
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles
      WHERE id = auth.uid() AND is_enrolled = true
    )
    AND (group_ids = '{}' OR group_ids && (SELECT private.my_group_ids()))
    AND (
      lesson_page_id IS NULL
      OR EXISTS (
        SELECT 1 FROM public.lesson_pages lp
        WHERE lp.id = schedule_events.lesson_page_id AND lp.is_published
      )
    )
  );

-- ══════════════════════════════════════════════════════════════
-- Достижения
-- ══════════════════════════════════════════════════════════════
--
-- Каталог achievement_definitions хранит название, описание и картинку.
-- Суперадмин создаёт награды в кабинете, загружает картинку в site-images
-- и выдаёт награду ученикам, админам и суперадминам. Ручные определения
-- сохраняются при повторном запуске схемы.
--
-- Системная награда quantum_leap выдаётся за зачисление, no_tails — за все
-- ДЗ после срока, связанного с финальным семинаром. Старые три награды за ДЗ
-- сняты. Адрес картинки хранится в определении,
-- пустая строка означает фирменную заглушку.
--
-- seen_at — пользователь закрыл окно «Вы получили новое достижение!». Пока
-- поле пустое, кабинет покажет окно: сразу, если человек на сайте, иначе при
-- следующем заходе.

CREATE TABLE IF NOT EXISTS public.achievement_definitions (
  code text PRIMARY KEY CHECK (code <> '' AND code !~ '[^a-z0-9_]'),
  title text NOT NULL,
  description text NOT NULL DEFAULT '',
  hint text NOT NULL DEFAULT '',
  image_url text NOT NULL DEFAULT '',
  sort_order integer NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  -- Строки из catalog() в schema.sql; ручные — false и не сбрасываются синком.
  is_system boolean NOT NULL DEFAULT false,
  -- Можно ли выдавать админам (личные награды). Ученикам — всегда.
  staff_ok boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.achievement_definitions ADD COLUMN IF NOT EXISTS is_system boolean NOT NULL DEFAULT false;
ALTER TABLE public.achievement_definitions ADD COLUMN IF NOT EXISTS staff_ok boolean NOT NULL DEFAULT false;

UPDATE public.achievement_definitions SET is_system = true WHERE is_system IS NOT DISTINCT FROM false AND code IN (
  'homework_first_submit', 'homework_first_graded', 'homework_excellent'
);

ALTER TABLE public.achievement_definitions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authenticated read achievement definitions" ON public.achievement_definitions;
CREATE POLICY "Authenticated read achievement definitions" ON public.achievement_definitions
  FOR SELECT TO authenticated
  USING (true);

DROP POLICY IF EXISTS "Superadmin insert achievement definitions" ON public.achievement_definitions;
CREATE POLICY "Superadmin insert achievement definitions" ON public.achievement_definitions
  FOR INSERT TO authenticated
  WITH CHECK (private.is_superadmin());

DROP POLICY IF EXISTS "Superadmin update achievement definitions" ON public.achievement_definitions;
CREATE POLICY "Superadmin update achievement definitions" ON public.achievement_definitions
  FOR UPDATE TO authenticated
  USING (private.is_superadmin())
  WITH CHECK (private.is_superadmin());

-- Системный каталог; ручные награды суперадмина синхронизация не меняет.
-- Старые три ДЗ-бейджа остаются отключёнными.
WITH catalog (code, title, description, hint, image_url, sort_order) AS (
  VALUES (
    'quantum_leap',
    'Квантовый скачок',
    'Вы прошли отбор и оказались по эту сторону портала. Добро пожаловать в Квантовый кружок! Этот кот предупреждал, что будет интересно. Про домашки он почему-то промолчал',
    'Пройдите отбор и дождитесь зачисления в Квантовый кружок.',
    '/achievements/quantum-leap.png',
    10
  ), (
    'no_tails',
    'Без хвостов',
    'Все домашние задания сданы на хорошо и отлично!',
    'Получите за все доступные вам опубликованные домашние задания оценки не ниже 5 из 10. Награда выдаётся автоматически через 14 дней после даты финального семинара курса.',
    '/achievements/no-tails.png',
    20
  )
),
synced AS (
  INSERT INTO public.achievement_definitions AS d
    (code, title, description, hint, image_url, sort_order, is_active, is_system, staff_ok, updated_at)
  SELECT code, title, description, hint, image_url, sort_order, true, true, false, now()
  FROM catalog
  ON CONFLICT (code) DO UPDATE SET
    title = EXCLUDED.title,
    description = EXCLUDED.description,
    hint = EXCLUDED.hint,
    image_url = EXCLUDED.image_url,
    sort_order = EXCLUDED.sort_order,
    is_active = true,
    is_system = true,
    staff_ok = EXCLUDED.staff_ok,
    updated_at = now()
  RETURNING d.code
)
UPDATE public.achievement_definitions
SET is_active = false, updated_at = now()
WHERE is_active AND is_system AND code NOT IN (SELECT code FROM synced);

-- Старые три ДЗ-достижения убрать с сайта: не показывать в каталоге.
UPDATE public.achievement_definitions
SET is_active = false, updated_at = now()
WHERE code IN ('homework_first_submit', 'homework_first_graded', 'homework_excellent');

ALTER TABLE public.achievements ADD COLUMN IF NOT EXISTS code text;
ALTER TABLE public.achievements ADD COLUMN IF NOT EXISTS seen_at timestamptz;

-- Выданные до каталога достижения знали только по названию. Ученик их уже
-- видел в «Прогрессе» — окно «новое достижение» по ним не показываем.
UPDATE public.achievements a
SET code = legacy.code,
    seen_at = COALESCE(a.seen_at, a.earned_at, now())
FROM (VALUES
  ('Первое ДЗ', 'homework_first_submit'),
  ('ДЗ проверено', 'homework_first_graded'),
  ('Отличная работа', 'homework_excellent')
) AS legacy (title, code)
WHERE a.code IS NULL AND a.title = legacy.title;

-- Убрать с сайта старые три ДЗ-достижения (после присвоения code по title).
DELETE FROM public.achievements
WHERE code IN ('homework_first_submit', 'homework_first_graded', 'homework_excellent')
  OR title IN ('Первое ДЗ', 'ДЗ проверено', 'Отличная работа');

DELETE FROM public.achievements a
USING public.achievements b
WHERE a.code IS NOT NULL
  AND a.user_id = b.user_id
  AND a.code = b.code
  AND (COALESCE(a.earned_at, '-infinity'), a.id) > (COALESCE(b.earned_at, '-infinity'), b.id);

CREATE UNIQUE INDEX IF NOT EXISTS achievements_user_code_key
  ON public.achievements (user_id, code);

CREATE INDEX IF NOT EXISTS achievements_unseen_idx
  ON public.achievements (user_id)
  WHERE seen_at IS NULL;

-- Миниатюры наград рядом с аватаром: видны только для уже доступных профилей.
-- Вложенный SELECT сохраняет RLS user_profiles (свой профиль, наставники, staff).
DROP POLICY IF EXISTS "Read achievements of visible profiles" ON public.achievements;
CREATE POLICY "Read achievements of visible profiles" ON public.achievements
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles p
      WHERE p.id = achievements.user_id
    )
  );

CREATE INDEX IF NOT EXISTS achievements_user_recent_idx
  ON public.achievements (user_id, earned_at DESC, id DESC);

CREATE OR REPLACE FUNCTION public.award_achievement(p_user_id uuid, p_code text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_title text;
  v_description text;
  v_id uuid;
  v_role text;
  v_staff_ok boolean;
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.achievements
    WHERE user_id = p_user_id AND code = p_code
  ) THEN
    RETURN false;
  END IF;

  SELECT d.title, d.description, d.staff_ok
  INTO v_title, v_description, v_staff_ok
  FROM public.achievement_definitions d
  WHERE d.code = p_code AND d.is_active;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  SELECT role INTO v_role FROM public.user_profiles WHERE id = p_user_id;
  IF v_role IS NULL THEN
    RETURN false;
  END IF;

  IF v_role = 'student' THEN
    NULL;
  ELSIF v_role IN ('admin', 'superadmin') THEN
    IF NOT COALESCE(v_staff_ok, false) THEN
      RETURN false;
    END IF;
  ELSE
    RETURN false;
  END IF;

  INSERT INTO public.achievements (user_id, code, title, description, icon)
  VALUES (p_user_id, p_code, v_title, v_description, p_code)
  ON CONFLICT (user_id, code) DO NOTHING
  RETURNING id INTO v_id;

  RETURN v_id IS NOT NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.award_achievement(uuid, text) FROM PUBLIC, anon, authenticated;

/** Суперадмин: создать определение (не системное) и выдать выбранным ученикам и сотрудникам с staff_ok. */
CREATE OR REPLACE FUNCTION public.superadmin_grant_personal_achievement(
  p_code text,
  p_title text,
  p_description text,
  p_hint text,
  p_image_url text,
  p_sort_order integer,
  p_staff_ok boolean,
  p_recipient_ids uuid[]
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid;
  v_count int := 0;
  v_trim_code text;
  v_is_system boolean;
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden';
  END IF;

  v_trim_code := lower(trim(COALESCE(p_code, '')));
  IF v_trim_code = '' OR v_trim_code ~ '[^a-z0-9_]' THEN
    RAISE EXCEPTION 'invalid code';
  END IF;

  IF NULLIF(trim(p_title), '') IS NULL THEN
    RAISE EXCEPTION 'title required';
  END IF;

  SELECT is_system INTO v_is_system
  FROM public.achievement_definitions
  WHERE code = v_trim_code;

  IF FOUND AND v_is_system THEN
    RETURN jsonb_build_object('ok', false, 'error', 'code_is_system');
  END IF;

  IF FOUND AND NOT v_is_system THEN
    UPDATE public.achievement_definitions
    SET
      title = trim(p_title),
      description = COALESCE(trim(p_description), ''),
      hint = COALESCE(trim(p_hint), ''),
      image_url = COALESCE(trim(p_image_url), ''),
      sort_order = COALESCE(p_sort_order, 100),
      is_active = true,
      staff_ok = COALESCE(p_staff_ok, false),
      updated_at = now()
    WHERE code = v_trim_code;
  ELSE
    INSERT INTO public.achievement_definitions
      (code, title, description, hint, image_url, sort_order, is_active, is_system, staff_ok, updated_at)
    VALUES (
      v_trim_code,
      trim(p_title),
      COALESCE(trim(p_description), ''),
      COALESCE(trim(p_hint), ''),
      COALESCE(trim(p_image_url), ''),
      COALESCE(p_sort_order, 100),
      true,
      false,
      COALESCE(p_staff_ok, false),
      now()
    );
  END IF;

  -- Пустой список сохраняет новую награду; людей можно выбрать позднее.
  FOREACH v_uid IN ARRAY COALESCE(p_recipient_ids, ARRAY[]::uuid[])
  LOOP
    IF public.award_achievement(v_uid, v_trim_code) THEN
      v_count := v_count + 1;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', true, 'code', v_trim_code, 'awarded', v_count);
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_grant_personal_achievement(text, text, text, text, text, integer, boolean, uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.superadmin_grant_personal_achievement(text, text, text, text, text, integer, boolean, uuid[]) TO authenticated;

CREATE OR REPLACE FUNCTION public.evaluate_achievements(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  -- Условие проверяем в базе; вход ученика на сайт для выдачи не нужен.
  -- Сотрудникам награда не выдаётся только за преподавание или роль.
  IF EXISTS (
    SELECT 1 FROM public.user_profiles p
    WHERE p.id = p_user_id AND p.role = 'student' AND p.is_enrolled = true
  ) THEN
    PERFORM public.award_achievement(p_user_id, 'quantum_leap');
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.evaluate_achievements(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.trg_user_profile_enrollment_achievement()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM public.evaluate_achievements(NEW.id);
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.trg_user_profile_enrollment_achievement() FROM PUBLIC, anon, authenticated;

-- AFTER видит итоговые role/is_enrolled после BEFORE-проверок профиля.
-- Повторное зачисление и перевод в student безопасны: award_achievement
-- не создаёт вторую выдачу (уникальная пара user_id/code).
DROP TRIGGER IF EXISTS user_profile_enrollment_achievement ON public.user_profiles;
CREATE TRIGGER user_profile_enrollment_achievement
  AFTER INSERT OR UPDATE OF is_enrolled, role ON public.user_profiles
  FOR EACH ROW
  WHEN (NEW.role = 'student' AND NEW.is_enrolled = true)
  EXECUTE FUNCTION public.trg_user_profile_enrollment_achievement();

CREATE OR REPLACE FUNCTION public.trg_homework_page_submission_achievements()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM public.evaluate_achievements(NEW.user_id);
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.trg_homework_page_submission_achievements() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS homework_page_submission_achievements ON public.homework_page_submissions;
CREATE TRIGGER homework_page_submission_achievements
  AFTER INSERT OR UPDATE OF status, score, submitted_at ON public.homework_page_submissions
  FOR EACH ROW
  EXECUTE PROCEDURE public.trg_homework_page_submission_achievements();

DROP FUNCTION IF EXISTS public.award_achievement_if_new(uuid, text, text, text);

-- repeatable-achievements:start
ALTER TABLE public.achievement_definitions ADD COLUMN IF NOT EXISTS repeatable boolean NOT NULL DEFAULT false;
ALTER TABLE public.achievement_definitions ADD COLUMN IF NOT EXISTS levels jsonb NOT NULL DEFAULT '[]';
ALTER TABLE public.achievements ADD COLUMN IF NOT EXISTS copies integer NOT NULL DEFAULT 1 CHECK (copies > 0);

-- Independent notices survive later grants and acknowledgement on another device.
CREATE TABLE IF NOT EXISTS public.achievement_level_notices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.user_profiles(id) ON DELETE CASCADE,
  code text NOT NULL REFERENCES public.achievement_definitions(code),
  serial_no bigint GENERATED ALWAYS AS IDENTITY,
  payload jsonb NOT NULL,
  earned_at timestamptz NOT NULL DEFAULT now(),
  seen_at timestamptz
);
CREATE INDEX IF NOT EXISTS achievement_level_notices_pending
  ON public.achievement_level_notices(user_id, serial_no) WHERE seen_at IS NULL;
ALTER TABLE public.achievement_level_notices ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.achievement_level_notices FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.achievement_level_notices TO authenticated;
DROP POLICY IF EXISTS "Read own level notices" ON public.achievement_level_notices;
CREATE POLICY "Read own level notices" ON public.achievement_level_notices
  FOR SELECT TO authenticated USING (user_id = auth.uid());

CREATE TABLE IF NOT EXISTS private.repeat_award_requests (
  actor uuid NOT NULL, request_id uuid NOT NULL, result jsonb NOT NULL,
  PRIMARY KEY (actor, request_id)
);
ALTER TABLE private.repeat_award_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.repeat_award_requests FROM PUBLIC, anon, authenticated;

-- Compare cumulative stock at each tier under the old and new rules.
CREATE OR REPLACE FUNCTION private.record_award_merges(
  p_person uuid, p_def public.achievement_definitions, p_before integer,
  p_after integer, p_previous_levels jsonb
)
RETURNS boolean LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  tier jsonb;
  step integer := 1;
  threshold integer;
  old_threshold integer;
  rules_changed boolean := false;
  created integer;
  previous_image text := p_def.image_url;
  merged boolean := false;
BEGIN
  FOR tier IN SELECT value FROM jsonb_array_elements(p_def.levels) LOOP
    threshold := (tier->>'threshold')::integer;
    old_threshold := (p_previous_levels->(step - 1)->>'threshold')::integer;
    rules_changed := rules_changed OR (old_threshold IS DISTINCT FROM threshold);
    p_before := coalesce(p_before / old_threshold, 0);
    p_after := p_after / threshold;
    EXIT WHEN p_after = 0 AND p_before = 0 AND NOT rules_changed;

    IF rules_changed AND old_threshold IS NOT NULL THEN
      -- Keep valid pending celebrations, trimming or retiring those above the new balance.
      WITH pending AS (
        SELECT id, coalesce((payload->>'tier_end')::integer, p_before) AS tier_end,
          (payload->>'quantity')::integer AS quantity
        FROM public.achievement_level_notices
        WHERE user_id = p_person AND code = p_def.code AND seen_at IS NULL
          AND (payload->>'level')::integer = step + 1
      )
      UPDATE public.achievement_level_notices n
        SET seen_at = CASE WHEN p_after <= pending.tier_end - pending.quantity THEN now() END,
            payload = n.payload || jsonb_build_object(
              'tier_end', least(pending.tier_end, p_after), 'threshold', threshold,
              'quantity', greatest(0, pending.quantity - greatest(0, pending.tier_end - p_after)),
              'source_image', previous_image, 'title', tier->>'title', 'image_url', tier->>'image_url')
        FROM pending WHERE pending.id = n.id AND n.seen_at IS NULL;
    END IF;
    created := p_after - p_before;
    IF created > 0 THEN
      INSERT INTO public.achievement_level_notices (user_id, code, payload)
      VALUES (p_person, p_def.code, jsonb_build_object(
        'title', tier->>'title', 'image_url', tier->>'image_url', 'level', step + 1,
        'source_image', previous_image, 'threshold', threshold, 'quantity', created, 'tier_end', p_after));
      merged := true;
    END IF;
    previous_image := tier->>'image_url';
    step := step + 1;
  END LOOP;
  RETURN merged;
END;
$$;
REVOKE ALL ON FUNCTION private.record_award_merges(uuid, public.achievement_definitions, integer, integer, jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.add_achievement_copies(
  person uuid, definition public.achievement_definitions, quantity integer
)
RETURNS integer LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  total integer;
BEGIN
  INSERT INTO public.achievements (user_id, code, title, description, icon, copies, seen_at)
    VALUES (person, definition.code, definition.title, definition.description, definition.code, quantity, now())
  ON CONFLICT (user_id, code) DO UPDATE
    SET copies = achievements.copies + excluded.copies, earned_at = now()
  RETURNING copies INTO total;
  IF NOT private.record_award_merges(person, definition, total - quantity, total, definition.levels) THEN
    INSERT INTO public.achievement_level_notices(user_id, code, payload)
    VALUES (person, definition.code, jsonb_build_object('title', definition.title, 'image_url', definition.image_url,
      'level', 1, 'quantity', quantity, 'tier_end', total));
  END IF;
  RETURN total;
END;
$$;
REVOKE ALL ON FUNCTION private.add_achievement_copies(uuid, public.achievement_definitions, integer) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.grant_repeatable_achievement(
  p_code text, p_title text, p_description text, p_hint text, p_image_url text,
  p_levels jsonb, p_recipient_ids uuid[], p_quantity integer, p_request_id uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  previous public.achievement_definitions;
  definition public.achievement_definitions;
  tier jsonb;
  idx integer := 0;
  person uuid;
  held record;
  awards integer := 0;
  result jsonb;
BEGIN
  IF NOT private.is_staff() THEN RAISE EXCEPTION 'forbidden'; END IF;
  IF p_request_id IS NULL OR p_code IS NULL OR (p_code = '' OR p_code ~ '[^a-z0-9_]')
    OR nullif(trim(p_title), '') IS NULL OR p_quantity IS NULL OR p_quantity NOT BETWEEN 1 AND 1000
    OR jsonb_typeof(p_levels) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Некорректные параметры награды'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(auth.uid()::text || p_request_id::text, 0));
  SELECT r.result INTO result FROM private.repeat_award_requests r
    WHERE actor = auth.uid() AND request_id = p_request_id;
  IF FOUND THEN RETURN result; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_code, 1));
  SELECT * INTO previous FROM public.achievement_definitions WHERE code = p_code FOR UPDATE;
  IF FOUND AND (previous.is_system OR p_code = 'no_tails' OR
      (NOT previous.repeatable AND NOT private.is_superadmin())) THEN RAISE EXCEPTION 'forbidden'; END IF;
  FOR tier IN SELECT value FROM jsonb_array_elements(p_levels) LOOP
    IF jsonb_typeof(tier->'threshold') IS DISTINCT FROM 'number'
      OR jsonb_typeof(tier->'title') IS DISTINCT FROM 'string'
      OR jsonb_typeof(tier->'image_url') IS DISTINCT FROM 'string'
      OR (length(coalesce(tier->>'threshold','')) NOT BETWEEN 1 AND 6 OR tier->>'threshold' ~ '[^0-9]') OR nullif(trim(tier->>'title'),'') IS NULL
      OR nullif(trim(tier->>'image_url'),'') IS NULL THEN RAISE EXCEPTION 'Заполните порог, название и картинку уровня'; END IF;
    IF (tier->>'threshold')::integer < 2 THEN RAISE EXCEPTION 'Для объединения нужны хотя бы две копии'; END IF;
    idx := idx + 1;
  END LOOP;
  IF idx < coalesce(jsonb_array_length(previous.levels), 0)
     AND EXISTS (SELECT 1 FROM public.achievements WHERE code = p_code) THEN
    RAISE EXCEPTION 'У уже выданной награды нельзя удалять уровни';
  END IF;

  INSERT INTO public.achievement_definitions
    (code, title, description, hint, image_url, levels, repeatable, staff_ok, sort_order)
  VALUES (p_code, trim(p_title), coalesce(p_description,''), coalesce(p_hint,''), coalesce(p_image_url,''),
    p_levels, true, true, 100)
  ON CONFLICT (code) DO UPDATE SET title = excluded.title, description = excluded.description,
    hint = excluded.hint, image_url = excluded.image_url, levels = excluded.levels,
    repeatable = true, staff_ok = true, updated_at = now()
  WHERE NOT achievement_definitions.is_system AND achievement_definitions.is_active
    AND (achievement_definitions.repeatable OR private.is_superadmin())
  RETURNING * INTO definition;
  IF NOT FOUND THEN RAISE EXCEPTION 'Шаблон недоступен'; END IF;
  IF jsonb_path_query_array(p_levels, '$[*].threshold') IS DISTINCT FROM
     jsonb_path_query_array(coalesce(previous.levels, '[]'::jsonb), '$[*].threshold') THEN
    FOR held IN SELECT user_id, copies FROM public.achievements WHERE code = p_code LOOP
      PERFORM private.record_award_merges(held.user_id, definition, held.copies, held.copies, previous.levels);
    END LOOP;
  END IF;
  FOR person IN SELECT id FROM public.user_profiles WHERE id = ANY(p_recipient_ids)
    AND role IN ('student','admin','superadmin') ORDER BY id LOOP
    PERFORM private.add_achievement_copies(person, definition, p_quantity);
    awards := awards + 1;
  END LOOP;
  result := jsonb_build_object('ok', true, 'awarded', awards);
  INSERT INTO private.repeat_award_requests VALUES (auth.uid(), p_request_id, result);
  RETURN result;
END;
$$;
REVOKE ALL ON FUNCTION public.grant_repeatable_achievement(text,text,text,text,text,jsonb,uuid[],integer,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.grant_repeatable_achievement(text,text,text,text,text,jsonb,uuid[],integer,uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.mark_achievements_seen(p_ids uuid[])
RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$
  UPDATE public.achievements SET seen_at = now()
    WHERE user_id = auth.uid() AND id = ANY(p_ids) AND seen_at IS NULL;
  UPDATE public.achievement_level_notices SET seen_at = now()
    WHERE user_id = auth.uid() AND id = ANY(p_ids) AND seen_at IS NULL;
$$;
REVOKE ALL ON FUNCTION public.mark_achievements_seen(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_achievements_seen(uuid[]) TO authenticated;
-- Quick grant from a recipient row. Read the current template under the same
-- lock as grant/revoke so a click cannot overwrite another admin's edits.
CREATE OR REPLACE FUNCTION public.grant_one_achievement_copy(
  p_code text, p_award_id uuid, p_request_id uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  definition public.achievement_definitions;
  person uuid;
  total integer;
  result jsonb;
BEGIN
  IF NOT private.is_staff() THEN RAISE EXCEPTION 'forbidden'; END IF;
  IF p_code IS NULL OR p_award_id IS NULL OR p_request_id IS NULL THEN
    RAISE EXCEPTION 'Укажите награду и получателя';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(auth.uid()::text || p_request_id::text, 0));
  SELECT r.result INTO result FROM private.repeat_award_requests r
    WHERE actor = auth.uid() AND request_id = p_request_id;
  IF FOUND THEN
    IF result->>'added_to' IS DISTINCT FROM p_award_id::text THEN
      RAISE EXCEPTION 'Этот запрос уже выполнен с другими параметрами';
    END IF;
    RETURN result;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_code, 1));
  SELECT * INTO definition FROM public.achievement_definitions
    WHERE code = p_code AND is_active AND repeatable AND NOT is_system AND code <> 'no_tails' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Шаблон недоступен'; END IF;
  SELECT a.user_id INTO person FROM public.achievements a JOIN public.user_profiles p ON p.id = a.user_id
    WHERE a.id = p_award_id AND a.code = p_code AND p.role IN ('student','admin','superadmin') FOR UPDATE OF a;
  IF NOT FOUND THEN RAISE EXCEPTION 'Получатель изменился. Обновите список'; END IF;
  total := private.add_achievement_copies(person, definition, 1);
  result := jsonb_build_object('ok', true, 'added_to', p_award_id, 'remaining', total, 'earned_at', now());
  INSERT INTO private.repeat_award_requests VALUES (auth.uid(), p_request_id, result);
  RETURN result;
END;
$$;
REVOKE ALL ON FUNCTION public.grant_one_achievement_copy(text,uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.grant_one_achievement_copy(text,uuid,uuid) TO authenticated;

-- Reduce a recipient's balance in original copies. The row id and the displayed
-- balance protect the preview from concurrent grants or another correction.
CREATE OR REPLACE FUNCTION public.revoke_repeatable_copies(
  p_code text, p_award_id uuid, p_expected integer, p_quantity integer, p_request_id uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  held public.achievements;
  definition public.achievement_definitions;
  remaining integer;
  tier_stock integer;
  tier_number integer := 1;
  tier jsonb;
  result jsonb;
BEGIN
  IF NOT private.is_staff() THEN RAISE EXCEPTION 'forbidden'; END IF;
  IF p_request_id IS NULL OR p_code IS NULL OR p_award_id IS NULL OR p_quantity IS NULL
    OR p_expected IS NULL OR p_quantity NOT BETWEEN 1 AND p_expected THEN
    RAISE EXCEPTION 'Проверьте количество копий';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(auth.uid()::text || p_request_id::text, 0));
  SELECT r.result INTO result FROM private.repeat_award_requests r
    WHERE actor = auth.uid() AND request_id = p_request_id;
  IF FOUND THEN
    IF result->>'award_id' IS DISTINCT FROM p_award_id::text OR
       (result->>'removed')::integer IS DISTINCT FROM p_quantity THEN
      RAISE EXCEPTION 'Этот запрос уже выполнен с другими параметрами';
    END IF;
    RETURN result;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_code, 1));
  SELECT * INTO definition FROM public.achievement_definitions WHERE code = p_code FOR UPDATE;
  IF NOT FOUND OR NOT definition.repeatable OR definition.is_system OR p_code = 'no_tails' THEN
    RAISE EXCEPTION 'Отозвать копии можно только у повторяемой ручной награды';
  END IF;
  SELECT * INTO held FROM public.achievements WHERE id = p_award_id AND code = p_code FOR UPDATE;
  IF NOT FOUND OR held.copies <> p_expected THEN RAISE EXCEPTION 'Количество копий изменилось. Обновите список получателей'; END IF;
  remaining := held.copies - p_quantity;
  IF remaining = 0 THEN
    DELETE FROM public.achievements WHERE id = held.id;
  ELSE
    UPDATE public.achievements SET copies = remaining WHERE id = held.id;
  END IF;

  -- Each new notice records the cumulative number earned at its own tier.
  -- Older notices lack this boundary. Retire pending legacy celebrations
  -- for this recipient and template when their balance is corrected.
  UPDATE public.achievement_level_notices SET seen_at = now()
    WHERE user_id = held.user_id AND code = p_code AND seen_at IS NULL AND NOT (payload ? 'tier_end');
  tier_stock := remaining;
  LOOP
    UPDATE public.achievement_level_notices
      SET seen_at = CASE WHEN tier_stock <= (payload->>'tier_end')::integer - (payload->>'quantity')::integer THEN now() END,
          payload = CASE WHEN tier_stock > (payload->>'tier_end')::integer - (payload->>'quantity')::integer
            THEN payload || jsonb_build_object('tier_end', tier_stock, 'quantity',
              (payload->>'quantity')::integer - ((payload->>'tier_end')::integer - tier_stock))
            ELSE payload END
      WHERE user_id = held.user_id AND code = p_code AND seen_at IS NULL
        AND (payload->>'level')::integer = tier_number AND (payload->>'tier_end')::integer > tier_stock;
    tier := definition.levels->(tier_number - 1);
    EXIT WHEN tier IS NULL;
    tier_stock := tier_stock / (tier->>'threshold')::integer;
    tier_number := tier_number + 1;
  END LOOP;
  result := jsonb_build_object('ok', true, 'award_id', held.id, 'removed', p_quantity, 'remaining', remaining);
  INSERT INTO private.repeat_award_requests VALUES (auth.uid(), p_request_id, result);
  RETURN result;
END;
$$;
REVOKE ALL ON FUNCTION public.revoke_repeatable_copies(text,uuid,integer,integer,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.revoke_repeatable_copies(text,uuid,integer,integer,uuid) TO authenticated;

DROP FUNCTION IF EXISTS private.record_award_merges(uuid, public.achievement_definitions, integer, integer, integer);
-- repeatable-achievements:end

-- Уже зачисленные ученики получают награду сразу при прогоне схемы.
-- Выданное не отзываем при последующем отчислении или смене роли.
DO $$
BEGIN
  PERFORM public.evaluate_achievements(p.id)
  FROM public.user_profiles p
  WHERE p.role = 'student' AND p.is_enrolled = true;
END;
$$;

-- no_tails-automation:start
-- Изолированная автоматизация: не меняет evaluate_achievements и quantum_leap.
-- Ни создание настройки, ни установка схемы не выбирают семинар за суперадмина.
CREATE TABLE IF NOT EXISTS public.no_tails_achievement_settings (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  final_seminar_id uuid REFERENCES public.lesson_pages(id) ON DELETE SET NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE SET NULL
);

ALTER TABLE public.no_tails_achievement_settings ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.no_tails_achievement_settings FROM PUBLIC, anon, authenticated;

INSERT INTO public.no_tails_achievement_settings (singleton)
VALUES (true)
ON CONFLICT (singleton) DO NOTHING;

-- Служебное состояние для RPC и проверки из SQL Editor; клиентам вызов закрыт.
CREATE OR REPLACE FUNCTION public.no_tails_automation_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_final_seminar_id uuid;
  v_award_starts_at timestamptz;
  v_is_published boolean;
  v_updated_at timestamptz;
  v_scheduler_ready boolean := false;
BEGIN
  SELECT
    settings.final_seminar_id,
    COALESCE(event.scheduled_at, seminar.lesson_date::timestamp AT TIME ZONE 'Europe/Moscow') + interval '336 hours',
    seminar.is_published,
    settings.updated_at
  INTO v_final_seminar_id, v_award_starts_at, v_is_published, v_updated_at
  FROM public.no_tails_achievement_settings settings
  LEFT JOIN public.lesson_pages seminar
    ON seminar.id = settings.final_seminar_id AND seminar.lesson_type = 'seminar'
  LEFT JOIN public.schedule_events event ON event.lesson_page_id = seminar.id
  WHERE settings.singleton = true;

  -- Не ссылаемся на cron.job статически: API работает и до установки pg_cron.
  IF pg_catalog.to_regclass('cron.job') IS NOT NULL THEN
    BEGIN
      EXECUTE 'SELECT EXISTS (
        SELECT 1 FROM cron.job
        WHERE jobname = ''award-no-tails'' AND active AND schedule = ''*/5 * * * *''
          AND database = pg_catalog.current_database()
          AND command = ''SELECT public.award_due_no_tails();''
      )' INTO v_scheduler_ready;
    EXCEPTION WHEN undefined_table OR invalid_schema_name OR insufficient_privilege THEN
      v_scheduler_ready := false;
    END;
  END IF;

  RETURN jsonb_build_object(
    'final_seminar_id', v_final_seminar_id,
    'award_starts_at', v_award_starts_at,
    'is_published', COALESCE(v_is_published, false),
    'scheduler_ready', v_scheduler_ready,
    'updated_at', v_updated_at
  );
END;
$$;

REVOKE ALL ON FUNCTION public.no_tails_automation_status() FROM PUBLIC, anon, authenticated;

-- Планировщик проверяет единый согласованный снимок данных. Правки оценок,
-- публикации и групп учитываются следующим запуском; уже выданное не отзываем.
CREATE OR REPLACE FUNCTION public.award_due_no_tails()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_awarded integer;
BEGIN
  WITH due AS (
    SELECT 1
    FROM public.no_tails_achievement_settings settings
    JOIN public.lesson_pages seminar
      ON seminar.id = settings.final_seminar_id
        AND seminar.lesson_type = 'seminar' AND seminar.is_published = true
    LEFT JOIN public.schedule_events event ON event.lesson_page_id = seminar.id
    WHERE settings.singleton = true
      AND now() >= COALESCE(event.scheduled_at, seminar.lesson_date::timestamp AT TIME ZONE 'Europe/Moscow') + interval '336 hours'
  )
  INSERT INTO public.achievements (user_id, code, title, description, icon)
  SELECT p.id, definition.code, definition.title, definition.description, definition.code
  FROM public.user_profiles p
  JOIN public.achievement_definitions definition
    ON definition.code = 'no_tails' AND definition.is_active = true
  WHERE p.role = 'student' AND p.is_enrolled = true
    AND EXISTS (SELECT 1 FROM due)
    AND NOT EXISTS (
      SELECT 1 FROM public.achievements earned
      WHERE earned.user_id = p.id AND earned.code = 'no_tails'
    )
    -- Пустой набор ДЗ не считается выполненным курсом.
    AND EXISTS (
      SELECT 1 FROM public.homework_pages homework
      WHERE homework.is_published = true
        AND (
          homework.group_ids = '{}'
          OR EXISTS (
            SELECT 1 FROM public.group_members member
            WHERE member.user_id = p.id AND member.group_id = ANY (homework.group_ids)
          )
        )
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.homework_pages homework
      WHERE homework.is_published = true
        AND (
          homework.group_ids = '{}'
          OR EXISTS (
            SELECT 1 FROM public.group_members member
            WHERE member.user_id = p.id AND member.group_id = ANY (homework.group_ids)
          )
        )
        AND NOT EXISTS (
          SELECT 1 FROM public.homework_page_submissions submission
          WHERE submission.page_id = homework.id AND submission.user_id = p.id
            AND submission.status = 'graded' AND submission.score IS NOT NULL
            AND homework.max_score > 0
            AND submission.score >= 0 AND submission.score <= homework.max_score
            -- Нормализация к шкале 0–10 без округления: минимум 5 из 10.
            AND submission.score * 2 >= homework.max_score
        )
    )
  ON CONFLICT (user_id, code) DO NOTHING;

  GET DIAGNOSTICS v_awarded = ROW_COUNT;
  RETURN v_awarded;
END;
$$;

REVOKE ALL ON FUNCTION public.award_due_no_tails() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.superadmin_get_no_tails_automation()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  RETURN public.no_tails_automation_status();
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_get_no_tails_automation() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.superadmin_get_no_tails_automation() TO authenticated;

CREATE OR REPLACE FUNCTION public.superadmin_set_no_tails_final_seminar(p_seminar_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_superadmin() THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF p_seminar_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.lesson_pages seminar
    WHERE seminar.id = p_seminar_id AND seminar.lesson_type = 'seminar'
  ) THEN
    RAISE EXCEPTION 'invalid_final_seminar' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.no_tails_achievement_settings (singleton, final_seminar_id, updated_at, updated_by)
  VALUES (true, p_seminar_id, now(), auth.uid())
  ON CONFLICT (singleton) DO UPDATE SET
    final_seminar_id = EXCLUDED.final_seminar_id,
    updated_at = EXCLUDED.updated_at,
    updated_by = EXCLUDED.updated_by;

  -- Уже прошедший срок проверяем сразу, без ожидания следующего тика cron.
  PERFORM public.award_due_no_tails();
  RETURN public.no_tails_automation_status();
END;
$$;

REVOKE ALL ON FUNCTION public.superadmin_set_no_tails_final_seminar(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.superadmin_set_no_tails_final_seminar(uuid) TO authenticated;
-- no_tails-automation:end

-- no_tails-scheduler:start
-- Полная схема работает и без доступного pg_cron, но явно сообщает об этом.
-- Готовность автоматической выдачи видна в RPC superadmin_get_no_tails_automation.
DO $no_tails_scheduler$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_available_extensions WHERE name = 'pg_cron') THEN
      BEGIN
        EXECUTE 'CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog';
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'no_tails: pg_cron could not be installed: %. Run supabase/award-no-tails.sql after enabling pg_cron.', SQLERRM;
      END;
    ELSE
      RAISE NOTICE 'no_tails: pg_cron is unavailable. Automatic timed issuance is not configured; enable pg_cron and run supabase/award-no-tails.sql.';
    END IF;
  END IF;

  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    BEGIN
      EXECUTE 'SELECT cron.schedule(''award-no-tails'', ''*/5 * * * *'', ''SELECT public.award_due_no_tails();'')';
      IF NOT (public.no_tails_automation_status()->>'scheduler_ready')::boolean THEN
        RAISE NOTICE 'no_tails: award-no-tails is not active in this database. Check pg_cron and run supabase/award-no-tails.sql.';
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'no_tails: the award-no-tails job could not be scheduled: %. Run supabase/award-no-tails.sql after fixing pg_cron.', SQLERRM;
    END;
  END IF;
END;
$no_tails_scheduler$;
-- no_tails-scheduler:end

-- cohort-gradebook:start
-- Журнал потока для кабинета преподавателя.
CREATE OR REPLACE FUNCTION public.cohort_gradebook_groups()
RETURNS TABLE (id uuid, name text, group_type text, is_mine boolean)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_staff() THEN
    RAISE EXCEPTION 'staff_only' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT g.id, g.name, g.group_type, private.is_group_teacher(g.id)
  FROM public.groups AS g
  ORDER BY g.name, g.id;
END;
$$;

CREATE OR REPLACE FUNCTION public.cohort_gradebook_students(p_after uuid DEFAULT NULL)
RETURNS TABLE (
  id uuid, display_name text, grade text, email text,
  stage1_score smallint, stage2_score smallint, last_seen_at timestamptz,
  group_id uuid, homework jsonb, awards jsonb
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_staff() THEN
    RAISE EXCEPTION 'staff_only' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH roster AS (
    SELECT p.id, p.display_name, p.grade, p.email, p.stage1_score, p.stage2_score, p.last_seen_at
    FROM public.user_profiles AS p
    WHERE p.role = 'student' AND p.is_enrolled AND (p_after IS NULL OR p.id > p_after)
    ORDER BY p.id
    LIMIT 250
  )
  SELECT r.id, r.display_name, r.grade, r.email, r.stage1_score, r.stage2_score, r.last_seen_at,
         m.group_id,
         COALESCE((
           SELECT jsonb_agg(jsonb_build_object(
             'page_id', s.page_id, 'status', s.status,
             'score', CASE WHEN s.status = 'graded' THEN s.score END,
             'submitted_at', s.submitted_at, 'graded_at', s.graded_at
           ) ORDER BY s.page_id)
           FROM public.homework_page_submissions AS s
           JOIN public.homework_pages AS h ON h.id = s.page_id
           WHERE s.user_id = r.id AND h.is_published
             AND (h.group_ids = '{}' OR m.group_id = ANY (h.group_ids))
         ), '[]'::jsonb),
         COALESCE((
           SELECT jsonb_agg(jsonb_build_object('code', a.code, 'title', a.title, 'copies', a.copies) ORDER BY a.id)
           FROM public.achievements AS a WHERE a.user_id = r.id
         ), '[]'::jsonb)
  FROM roster AS r
  LEFT JOIN public.group_members AS m ON m.user_id = r.id
  ORDER BY r.id;
END;
$$;

REVOKE ALL ON FUNCTION public.cohort_gradebook_groups() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.cohort_gradebook_students(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cohort_gradebook_groups() TO authenticated;
GRANT EXECUTE ON FUNCTION public.cohort_gradebook_students(uuid) TO authenticated;
NOTIFY pgrst, 'reload schema';
-- cohort-gradebook:end
