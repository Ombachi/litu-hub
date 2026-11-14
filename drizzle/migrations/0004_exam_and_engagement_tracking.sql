CREATE TABLE public.proctoring_incidents (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), attempt_id uuid NOT NULL REFERENCES public.quiz_attempts(id) ON DELETE CASCADE,
 quiz_id uuid NOT NULL REFERENCES public.quizzes(id) ON DELETE CASCADE, student_id uuid NOT NULL DEFAULT auth.uid(),
 type text NOT NULL CHECK(type IN ('tab_blur','fullscreen_exit','copy','paste','right_click','webcam_lost','multiple_faces','session_start','session_end')),
 at timestamptz NOT NULL DEFAULT now(), detail text CHECK(length(detail)<=2000)
);
GRANT SELECT,INSERT ON public.proctoring_incidents TO authenticated;
GRANT ALL ON public.proctoring_incidents TO service_role;
ALTER TABLE public.proctoring_incidents ENABLE ROW LEVEL SECURITY;
CREATE TABLE public.engagement_events (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL DEFAULT auth.uid(), course_id uuid NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE,
 resource_type text NOT NULL CHECK(resource_type IN ('lesson','assignment','quiz','discussion','course')), resource_id uuid NOT NULL,
 duration_seconds integer NOT NULL DEFAULT 0 CHECK(duration_seconds>=0), interactions integer NOT NULL DEFAULT 0 CHECK(interactions>=0),
 recorded_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT,INSERT ON public.engagement_events TO authenticated;
GRANT ALL ON public.engagement_events TO service_role;
ALTER TABLE public.engagement_events ENABLE ROW LEVEL SECURITY;
CREATE INDEX ON public.proctoring_incidents(quiz_id,at DESC);
CREATE INDEX ON public.proctoring_incidents(attempt_id,at DESC);
CREATE INDEX ON public.engagement_events(course_id,recorded_at DESC);
CREATE INDEX ON public.engagement_events(user_id,course_id);
CREATE FUNCTION public.can_review_course_activity(_course_id uuid,_user_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT EXISTS(SELECT 1 FROM public.courses c WHERE c.id=_course_id AND (public.is_admin(_user_id) OR public.is_school_admin_of(c.institution_id,_user_id) OR (public.is_tutor_or_ta(c.id,_user_id) AND EXISTS(SELECT 1 FROM public.user_institutions ui WHERE ui.institution_id=c.institution_id AND ui.user_id=_user_id))))
$$;
CREATE FUNCTION public.valid_student_course_activity(_course_id uuid,_user_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT public.has_role(_user_id,'student') AND public.is_enrolled(_course_id,_user_id) AND EXISTS(SELECT 1 FROM public.courses c JOIN public.user_institutions ui ON ui.institution_id=c.institution_id WHERE c.id=_course_id AND ui.user_id=_user_id)
$$;
CREATE FUNCTION public.valid_proctor_incident(_attempt_id uuid,_quiz_id uuid,_student_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT EXISTS(SELECT 1 FROM public.quiz_attempts a JOIN public.quizzes q ON q.id=a.quiz_id WHERE a.id=_attempt_id AND a.quiz_id=_quiz_id AND a.student_id=_student_id AND public.valid_student_course_activity(q.course_id,_student_id))
$$;
CREATE FUNCTION public.valid_engagement_resource(_course_id uuid,_resource_type text,_resource_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT CASE _resource_type
 WHEN 'course' THEN _resource_id=_course_id
 WHEN 'lesson' THEN EXISTS(SELECT 1 FROM public.lessons l JOIN public.modules m ON m.id=l.module_id WHERE l.id=_resource_id AND m.course_id=_course_id)
 WHEN 'assignment' THEN EXISTS(SELECT 1 FROM public.assignments WHERE id=_resource_id AND course_id=_course_id)
 WHEN 'quiz' THEN EXISTS(SELECT 1 FROM public.quizzes WHERE id=_resource_id AND course_id=_course_id)
 WHEN 'discussion' THEN EXISTS(SELECT 1 FROM public.discussions WHERE id=_resource_id AND course_id=_course_id)
 ELSE false END
$$;
CREATE POLICY student_insert_incident ON public.proctoring_incidents FOR INSERT TO authenticated WITH CHECK(student_id=auth.uid() AND public.valid_proctor_incident(attempt_id,quiz_id,auth.uid()));
CREATE POLICY staff_read_incident ON public.proctoring_incidents FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.quizzes q WHERE q.id=quiz_id AND public.can_review_course_activity(q.course_id,auth.uid())));
CREATE POLICY student_insert_engagement ON public.engagement_events FOR INSERT TO authenticated WITH CHECK(user_id=auth.uid() AND public.valid_student_course_activity(course_id,auth.uid()) AND public.valid_engagement_resource(course_id,resource_type,resource_id));
CREATE POLICY staff_read_engagement ON public.engagement_events FOR SELECT TO authenticated USING(public.can_review_course_activity(course_id,auth.uid()));
REVOKE ALL ON FUNCTION public.can_review_course_activity(uuid,uuid),public.valid_student_course_activity(uuid,uuid),public.valid_proctor_incident(uuid,uuid,uuid),public.valid_engagement_resource(uuid,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.can_review_course_activity(uuid,uuid),public.valid_student_course_activity(uuid,uuid),public.valid_proctor_incident(uuid,uuid,uuid),public.valid_engagement_resource(uuid,text,uuid) TO authenticated,service_role;