-- ACCOUNTING: ACTIVITY LOG / AUDIT LOG
-- Mencatat aktivitas INSERT, UPDATE, dan DELETE


-- Membuat tabel activity_logs
CREATE TABLE IF NOT EXISTS public.activity_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id UUID,
    action TEXT NOT NULL
        CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
    table_name TEXT NOT NULL,
    record_id TEXT,
    changed_fields TEXT[] NOT NULL DEFAULT '{}',
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Membuat index untuk pencarian log
CREATE INDEX IF NOT EXISTS idx_activity_logs_actor
ON public.activity_logs (actor_id);

CREATE INDEX IF NOT EXISTS idx_activity_logs_occurred_at
ON public.activity_logs (occurred_at DESC);

-- 3. Mengaktifkan Row Level Security
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;

-- Mengatur akses activity logs untuk admin
DROP POLICY IF EXISTS "Admins can read activity logs"
ON public.activity_logs;

CREATE POLICY "Admins can read activity logs"
ON public.activity_logs
FOR SELECT
TO authenticated
USING (public.is_admin());

REVOKE ALL ON public.activity_logs
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON public.activity_logs
TO authenticated;


-- FUNCTION UNTUK MENCATAT AKTIVITAS


CREATE OR REPLACE FUNCTION public.log_activity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    old_data JSONB;
    new_data JSONB;
    changed TEXT[];
    target_id TEXT;
BEGIN
    IF TG_OP = 'INSERT' THEN
        new_data := to_jsonb(NEW);

        SELECT COALESCE(array_agg(key ORDER BY key), '{}')
        INTO changed
        FROM jsonb_object_keys(new_data) AS key;

        target_id := new_data ->> 'id';

    ELSIF TG_OP = 'UPDATE' THEN
        old_data := to_jsonb(OLD);
        new_data := to_jsonb(NEW);

        SELECT COALESCE(array_agg(new_key ORDER BY new_key), '{}')
        INTO changed
        FROM jsonb_object_keys(new_data) AS new_key
        WHERE old_data -> new_key IS DISTINCT FROM new_data -> new_key;

        target_id := COALESCE(
            new_data ->> 'id',
            new_data ->> 'user_id'
        );

        IF cardinality(changed) = 0 THEN
            RETURN NEW;
        END IF;

    ELSIF TG_OP = 'DELETE' THEN
        old_data := to_jsonb(OLD);

        SELECT COALESCE(array_agg(key ORDER BY key), '{}')
        INTO changed
        FROM jsonb_object_keys(old_data) AS key;

        target_id := COALESCE(
            old_data ->> 'id',
            old_data ->> 'user_id'
        );
    END IF;

    INSERT INTO public.activity_logs (
        actor_id,
        action,
        table_name,
        record_id,
        changed_fields
    )
    VALUES (
        auth.uid(),
        TG_OP,
        TG_TABLE_NAME,
        target_id,
        changed
    );

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;


-- MEMASANG TRIGGER PADA TABEL UTAMA

CREATE OR REPLACE TRIGGER audit_profiles
AFTER INSERT OR UPDATE OR DELETE
ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_student_profiles
AFTER INSERT OR UPDATE OR DELETE
ON public.student_profiles
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_admin_profiles
AFTER INSERT OR UPDATE OR DELETE
ON public.admin_profiles
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_tutor_profiles
AFTER INSERT OR UPDATE OR DELETE
ON public.tutor_profiles
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_availability_slots
AFTER INSERT OR UPDATE OR DELETE
ON public.tutor_availability_slots
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_matchmaking_lobbies
AFTER INSERT OR UPDATE OR DELETE
ON public.matchmaking_lobbies
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_lobby_members
AFTER INSERT OR UPDATE OR DELETE
ON public.matchmaking_lobby_members
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_lobby_payments
AFTER INSERT OR UPDATE OR DELETE
ON public.matchmaking_lobby_payments
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_reports
AFTER INSERT OR UPDATE OR DELETE
ON public.reports
FOR EACH ROW EXECUTE FUNCTION public.log_activity();

CREATE OR REPLACE TRIGGER audit_study_materials
AFTER INSERT OR UPDATE OR DELETE
ON public.study_materials
FOR EACH ROW EXECUTE FUNCTION public.log_activity();
