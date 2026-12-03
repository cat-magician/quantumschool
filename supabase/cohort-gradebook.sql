BEGIN;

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

COMMIT;
