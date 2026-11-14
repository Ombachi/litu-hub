ALTER TABLE public.institutions ADD COLUMN grading_system text NOT NULL DEFAULT 'university' CHECK (grading_system IN ('cbc','university'));
ALTER TABLE public.courses ADD COLUMN credits numeric NOT NULL DEFAULT 3.0 CHECK (credits > 0);
CREATE TABLE public.cohorts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), institution_id uuid NOT NULL REFERENCES public.institutions(id) ON DELETE CASCADE,
 academic_year text NOT NULL, grade_level text NOT NULL, stream_name text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(institution_id,academic_year,stream_name)
);
GRANT SELECT,INSERT,UPDATE,DELETE ON public.cohorts TO authenticated;
GRANT ALL ON public.cohorts TO service_role;
ALTER TABLE public.cohorts ENABLE ROW LEVEL SECURITY;
CREATE TABLE public.cohort_members (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), cohort_id uuid NOT NULL REFERENCES public.cohorts(id) ON DELETE CASCADE,
 student_id uuid NOT NULL, admission_number text, parent_phone text, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(cohort_id,student_id)
);
GRANT SELECT,INSERT,UPDATE,DELETE ON public.cohort_members TO authenticated;
GRANT ALL ON public.cohort_members TO service_role;
ALTER TABLE public.cohort_members ENABLE ROW LEVEL SECURITY;
CREATE TABLE public.cohort_courses (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), cohort_id uuid NOT NULL REFERENCES public.cohorts(id) ON DELETE CASCADE,
 course_id uuid NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(cohort_id,course_id)
);
GRANT SELECT,INSERT,UPDATE,DELETE ON public.cohort_courses TO authenticated;
GRANT ALL ON public.cohort_courses TO service_role;
ALTER TABLE public.cohort_courses ENABLE ROW LEVEL SECURITY;
CREATE INDEX ON public.cohorts(institution_id);
CREATE INDEX ON public.cohort_members(student_id,cohort_id);
CREATE INDEX ON public.cohort_courses(course_id,cohort_id);
CREATE FUNCTION public.can_review_cohort(_cohort_id uuid,_user_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT EXISTS(SELECT 1 FROM public.cohorts c WHERE c.id=_cohort_id AND (public.is_admin(_user_id) OR public.is_school_admin_of(c.institution_id,_user_id) OR (EXISTS(SELECT 1 FROM public.user_institutions ui WHERE ui.user_id=_user_id AND ui.institution_id=c.institution_id) AND EXISTS(SELECT 1 FROM public.cohort_courses cc WHERE cc.cohort_id=c.id AND public.is_tutor_or_ta(cc.course_id,_user_id)))))
$$;
CREATE FUNCTION public.can_read_cohort(_cohort_id uuid,_user_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT public.can_review_cohort(_cohort_id,_user_id) OR EXISTS(SELECT 1 FROM public.cohort_members cm JOIN public.cohorts c ON c.id=cm.cohort_id JOIN public.user_institutions ui ON ui.institution_id=c.institution_id AND ui.user_id=_user_id WHERE cm.cohort_id=_cohort_id AND cm.student_id=_user_id)
$$;
CREATE POLICY cohort_read ON public.cohorts FOR SELECT TO authenticated USING(public.can_read_cohort(id,auth.uid()));
CREATE POLICY cohort_manage ON public.cohorts FOR ALL TO authenticated USING(public.is_school_admin_of(institution_id,auth.uid())) WITH CHECK(public.is_school_admin_of(institution_id,auth.uid()));
CREATE POLICY member_read ON public.cohort_members FOR SELECT TO authenticated USING(public.can_review_cohort(cohort_id,auth.uid()) OR (student_id=auth.uid() AND public.can_read_cohort(cohort_id,auth.uid())));
CREATE POLICY member_manage ON public.cohort_members FOR ALL TO authenticated USING(EXISTS(SELECT 1 FROM public.cohorts c WHERE c.id=cohort_id AND public.is_school_admin_of(c.institution_id,auth.uid()))) WITH CHECK(EXISTS(SELECT 1 FROM public.cohorts c WHERE c.id=cohort_id AND public.is_school_admin_of(c.institution_id,auth.uid())));
CREATE POLICY cohort_course_read ON public.cohort_courses FOR SELECT TO authenticated USING(public.can_read_cohort(cohort_id,auth.uid()));
CREATE POLICY cohort_course_manage ON public.cohort_courses FOR ALL TO authenticated USING(EXISTS(SELECT 1 FROM public.cohorts c WHERE c.id=cohort_id AND public.is_school_admin_of(c.institution_id,auth.uid()))) WITH CHECK(EXISTS(SELECT 1 FROM public.cohorts c WHERE c.id=cohort_id AND public.is_school_admin_of(c.institution_id,auth.uid())));
CREATE FUNCTION public.guard_cohort_links() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE inst uuid;
BEGIN
 SELECT institution_id INTO inst FROM public.cohorts WHERE id=NEW.cohort_id;
 IF TG_TABLE_NAME='cohort_courses' THEN
  IF NOT EXISTS(SELECT 1 FROM public.courses WHERE id=NEW.course_id AND institution_id=inst) THEN RAISE EXCEPTION 'Course must belong to the stream institution'; END IF;
 ELSE
  IF NOT public.has_role(NEW.student_id,'student') OR NOT EXISTS(SELECT 1 FROM public.user_institutions WHERE user_id=NEW.student_id AND institution_id=inst) THEN RAISE EXCEPTION 'Student must belong to the stream institution'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_cohort_course BEFORE INSERT OR UPDATE ON public.cohort_courses FOR EACH ROW EXECUTE FUNCTION public.guard_cohort_links();
CREATE TRIGGER guard_cohort_member BEFORE INSERT OR UPDATE ON public.cohort_members FOR EACH ROW EXECUTE FUNCTION public.guard_cohort_links();
CREATE FUNCTION public.enroll_cohort_students(_institution_id uuid,_rows jsonb) RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE r record; enrolled integer;
BEGIN
 IF auth.role()<>'service_role' AND NOT public.is_school_admin_of(_institution_id,auth.uid()) THEN RAISE EXCEPTION 'School administrator required'; END IF;
 IF jsonb_typeof(_rows)<>'array' OR jsonb_array_length(_rows) NOT BETWEEN 1 AND 500 THEN RAISE EXCEPTION 'Provide 1 to 500 students'; END IF;
 FOR r IN SELECT * FROM jsonb_to_recordset(_rows) AS x(student_id uuid,cohort_id uuid,admission_number text,parent_phone text) LOOP
  IF r.student_id IS NULL OR NOT EXISTS(SELECT 1 FROM public.profiles WHERE user_id=r.student_id) THEN RAISE EXCEPTION 'Student profile required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.cohorts WHERE id=r.cohort_id AND institution_id=_institution_id) THEN RAISE EXCEPTION 'Stream must belong to this school'; END IF;
  IF EXISTS(SELECT 1 FROM public.user_institutions WHERE user_id=r.student_id AND institution_id<>_institution_id) THEN RAISE EXCEPTION 'Student belongs to another school'; END IF;
  IF EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=r.student_id AND role<>'student') THEN RAISE EXCEPTION 'Only student accounts can be enrolled'; END IF;
  IF EXISTS(SELECT 1 FROM public.cohort_courses cc JOIN public.courses c ON c.id=cc.course_id WHERE cc.cohort_id=r.cohort_id AND c.institution_id IS DISTINCT FROM _institution_id) THEN RAISE EXCEPTION 'Cross-school course assignment'; END IF;
 END LOOP;
 INSERT INTO public.user_roles(user_id,role) SELECT DISTINCT student_id,'student'::public.app_role FROM jsonb_to_recordset(_rows) AS x(student_id uuid) ON CONFLICT(user_id,role) DO NOTHING;
 INSERT INTO public.user_institutions(user_id,institution_id) SELECT DISTINCT student_id,_institution_id FROM jsonb_to_recordset(_rows) AS x(student_id uuid) ON CONFLICT(user_id,institution_id) DO NOTHING;
 INSERT INTO public.cohort_members(cohort_id,student_id,admission_number,parent_phone) SELECT cohort_id,student_id,admission_number,parent_phone FROM jsonb_to_recordset(_rows) AS x(student_id uuid,cohort_id uuid,admission_number text,parent_phone text) ON CONFLICT(cohort_id,student_id) DO NOTHING;
 INSERT INTO public.enrollments(course_id,student_id) SELECT DISTINCT cc.course_id,x.student_id FROM jsonb_to_recordset(_rows) AS x(student_id uuid,cohort_id uuid) JOIN public.cohort_courses cc ON cc.cohort_id=x.cohort_id ON CONFLICT(course_id,student_id) DO NOTHING;
 GET DIAGNOSTICS enrolled=ROW_COUNT;
 RETURN enrolled;
END $$;
REVOKE ALL ON FUNCTION public.enroll_cohort_students(uuid,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.enroll_cohort_students(uuid,jsonb) TO authenticated,service_role;
CREATE FUNCTION public.bulk_enroll_cohort_students(_institution_id uuid,_rows jsonb) RETURNS integer LANGUAGE sql SECURITY DEFINER SET search_path=public AS $$ SELECT public.enroll_cohort_students(_institution_id,_rows) $$;
REVOKE ALL ON FUNCTION public.bulk_enroll_cohort_students(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.bulk_enroll_cohort_students(uuid,jsonb) TO service_role;