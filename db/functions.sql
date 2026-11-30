-- ============================================================================
-- FYP Foundation — Database Functions (Stored Procedures / RPC)
-- ============================================================================
-- Platform  : Supabase (PostgreSQL 15+)
-- File      : db/functions.sql
-- Deskripsi : Semua stored procedure yang dipanggil via supabase.rpc()
-- Urutan    : Jalankan SETELAH schema.sql
-- ============================================================================

-- ===================
-- HELPER FUNCTIONS
-- ===================

-- Cek apakah user saat ini adalah admin
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'admin'
  );
$$;

-- Auto-set updated_at pada UPDATE
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- Auto-set full_name dari email jika kosong
CREATE OR REPLACE FUNCTION public.set_profiles_full_name_from_email()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.full_name IS NULL OR trim(NEW.full_name) = '' THEN
    IF NEW.email IS NOT NULL AND trim(NEW.email) <> '' THEN
      NEW.full_name := NEW.email;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

-- ===================
-- AUTH SYNC FUNCTIONS
-- ===================

-- Trigger: sinkronisasi auth.users → profiles (INSERT/UPDATE)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  requested_role public.user_role;
BEGIN
  requested_role := coalesce((NEW.raw_user_meta_data ->> 'role')::public.user_role, 'student');
  IF requested_role = 'admin' THEN
    requested_role := 'student';
  END IF;

  INSERT INTO public.profiles (id, email, full_name, role)
  VALUES (
    NEW.id,
    NEW.email,
    coalesce(NEW.raw_user_meta_data ->> 'full_name', NEW.raw_user_meta_data ->> 'name'),
    requested_role
  )
  ON CONFLICT (id) DO UPDATE
    SET email = EXCLUDED.email,
        full_name = coalesce(public.profiles.full_name, EXCLUDED.full_name),
        role = EXCLUDED.role;

  RETURN NEW;
END;
$$;

-- Sync profile data termasuk avatar dari auth metadata
CREATE OR REPLACE FUNCTION public.sync_profile_from_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
  UPDATE public.profiles
  SET email = nullif(btrim(coalesce(email, NEW.email)), ''),
      full_name = coalesce(
        nullif(btrim(full_name), ''),
        nullif(btrim(coalesce(email, NEW.email)), ''),
        'Unknown'
      ),
      image_url = coalesce(
        nullif(btrim(NEW.raw_user_meta_data ->> 'custom_avatar_url'), ''),
        nullif(btrim(NEW.raw_user_meta_data ->> 'avatar_url'), ''),
        nullif(btrim(NEW.raw_user_meta_data ->> 'picture'), ''),
        nullif(btrim(image_url), '')
      )
  WHERE id = NEW.id;

  IF NOT FOUND THEN
    INSERT INTO public.profiles (id, email, full_name, image_url, role)
    VALUES (
      NEW.id, NEW.email,
      coalesce(
        nullif(btrim(NEW.raw_user_meta_data ->> 'full_name'), ''),
        nullif(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
        nullif(btrim(NEW.email), ''), 'Unknown'
      ),
      coalesce(
        nullif(btrim(NEW.raw_user_meta_data ->> 'custom_avatar_url'), ''),
        nullif(btrim(NEW.raw_user_meta_data ->> 'avatar_url'), ''),
        nullif(btrim(NEW.raw_user_meta_data ->> 'picture'), '')
      ),
      coalesce((NEW.raw_user_meta_data ->> 'role')::user_role, 'student'::user_role)
    );
  END IF;

  RETURN NEW;
END;
$$;

-- Auto-create sub-profile (student_profiles / admin_profiles / tutor_profiles) berdasarkan role
CREATE OR REPLACE FUNCTION public.sync_profile_role_children()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
  IF NEW.role = 'student' THEN
    INSERT INTO public.student_profiles (id, full_name)
    VALUES (NEW.id, NEW.full_name)
    ON CONFLICT (id) DO UPDATE SET full_name = EXCLUDED.full_name, updated_at = now();
    DELETE FROM public.admin_profiles WHERE id = NEW.id;

  ELSIF NEW.role = 'tutor' THEN
    INSERT INTO public.tutor_profiles (id, user_id, full_name, hourly_rate, rating, reviews_count, status)
    VALUES (NEW.id, NEW.id, coalesce(NEW.full_name, NEW.email, 'Tutor'), 0, 0, 0, 'approved')
    ON CONFLICT (id) DO UPDATE
      SET user_id = EXCLUDED.user_id, full_name = EXCLUDED.full_name,
          status = 'approved', updated_at = now();
    DELETE FROM public.admin_profiles WHERE id = NEW.id;

  ELSIF NEW.role = 'admin' THEN
    INSERT INTO public.admin_profiles (id, full_name)
    VALUES (NEW.id, NEW.full_name)
    ON CONFLICT (id) DO UPDATE SET full_name = EXCLUDED.full_name, updated_at = now();
  END IF;

  RETURN NEW;
END;
$$;

-- Propagate nama profil ke tutor_profiles
CREATE OR REPLACE FUNCTION public.propagate_profile_name_to_tutor_profile()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
  UPDATE public.tutor_profiles
  SET full_name = coalesce(NEW.full_name, public.tutor_profiles.full_name)
  WHERE user_id = NEW.id;
  RETURN NEW;
END;
$$;

-- ===================
-- TUTOR FUNCTIONS
-- ===================

-- Daftar/update profil tutor sendiri
CREATE OR REPLACE FUNCTION public.upsert_my_tutor_profile(
  p_full_name text, p_subject_id uuid, p_hourly_rate integer, p_bio text, p_image_url text
)
RETURNS tutor_profiles
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE v_profile public.tutor_profiles;
BEGIN
  INSERT INTO public.tutor_profiles (user_id, full_name, subject_id, hourly_rate, bio, image_url, status, updated_at)
  VALUES (auth.uid(), p_full_name, p_subject_id, p_hourly_rate, p_bio, p_image_url, 'pending', now())
  ON CONFLICT (user_id) DO UPDATE SET
    full_name = EXCLUDED.full_name, subject_id = EXCLUDED.subject_id,
    hourly_rate = EXCLUDED.hourly_rate, bio = EXCLUDED.bio,
    image_url = EXCLUDED.image_url, updated_at = now()
  RETURNING * INTO v_profile;
  RETURN v_profile;
END;
$$;

-- Buat slot ketersediaan tutor
CREATE OR REPLACE FUNCTION public.create_tutor_availability(
  p_subject_id uuid, p_starts_at timestamptz, p_ends_at timestamptz,
  p_price_total integer, p_max_participants integer,
  p_location text DEFAULT 'Online', p_meeting_url text DEFAULT NULL,
  p_notes text DEFAULT NULL, p_recurrence_group_id uuid DEFAULT NULL,
  p_recurrence_pattern text DEFAULT 'none', p_recurrence_index integer DEFAULT 0
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE v_tutor_profile_id uuid;
BEGIN
  SELECT id INTO v_tutor_profile_id FROM public.tutor_profiles WHERE user_id = auth.uid();
  IF v_tutor_profile_id IS NULL THEN RAISE EXCEPTION 'User is not registered as a tutor'; END IF;
  INSERT INTO public.tutor_availability_slots (
    tutor_profile_id, subject_id, starts_at, ends_at, price_total, max_participants,
    location, meeting_url, notes, recurrence_group_id, recurrence_pattern, recurrence_index, status
  ) VALUES (
    v_tutor_profile_id, p_subject_id, p_starts_at, p_ends_at, p_price_total, p_max_participants,
    coalesce(p_location, 'Online'), p_meeting_url, p_notes, p_recurrence_group_id,
    coalesce(p_recurrence_pattern, 'none'), coalesce(p_recurrence_index, 0), 'available'
  );
END;
$$;

-- Batalkan slot ketersediaan tutor
CREATE OR REPLACE FUNCTION public.cancel_tutor_availability(target_slot_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_tutor_profile_id uuid;
  v_slot_status public.tutor_availability_status;
BEGIN
  SELECT id INTO v_tutor_profile_id FROM public.tutor_profiles WHERE user_id = auth.uid();
  SELECT status INTO v_slot_status FROM public.tutor_availability_slots
    WHERE id = target_slot_id AND tutor_profile_id = v_tutor_profile_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Slot not found or does not belong to you'; END IF;
  IF v_slot_status = 'booked' THEN RAISE EXCEPTION 'Cannot cancel a slot that is already booked'; END IF;
  UPDATE public.tutor_availability_slots SET status = 'cancelled', updated_at = now() WHERE id = target_slot_id;
END;
$$;

-- ===================
-- LOBBY FUNCTIONS
-- ===================

-- Buat lobby matchmaking baru
CREATE OR REPLACE FUNCTION public.create_matchmaking_lobby(
  p_availability_slot_id uuid, p_title text, p_description text,
  p_visibility text, p_min_participants integer, p_max_participants integer,
  p_expires_at timestamptz
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_slot_status public.tutor_availability_status;
  v_tutor_profile_id uuid; v_subject_id uuid; v_price_total integer;
  v_lobby_id uuid; v_lobby_code text;
BEGIN
  SELECT status, tutor_profile_id, subject_id, price_total
    INTO v_slot_status, v_tutor_profile_id, v_subject_id, v_price_total
    FROM public.tutor_availability_slots WHERE id = p_availability_slot_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Slot availability not found'; END IF;
  IF v_slot_status <> 'available' THEN RAISE EXCEPTION 'Slot is not available'; END IF;

  LOOP
    v_lobby_code := 'LOB-' || upper(substring(replace(gen_random_uuid()::text, '-', '') FROM 1 FOR 6));
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.matchmaking_lobbies WHERE code = v_lobby_code);
  END LOOP;

  UPDATE public.tutor_availability_slots SET status = 'held', updated_at = now() WHERE id = p_availability_slot_id;

  INSERT INTO public.matchmaking_lobbies (
    code, creator_id, subject_id, tutor_profile_id, availability_slot_id,
    title, description, visibility, status, min_participants, max_participants, price_total, expires_at
  ) VALUES (
    v_lobby_code, auth.uid(), v_subject_id, v_tutor_profile_id, p_availability_slot_id,
    p_title, p_description, p_visibility::public.matchmaking_lobby_visibility,
    'open', p_min_participants, p_max_participants, v_price_total, p_expires_at
  ) RETURNING id INTO v_lobby_id;

  INSERT INTO public.matchmaking_lobby_members (lobby_id, student_id, status) VALUES (v_lobby_id, auth.uid(), 'active');
END;
$$;

-- Bergabung ke lobby via kode
CREATE OR REPLACE FUNCTION public.join_matchmaking_lobby(p_lobby_code text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_lobby_id uuid; v_lobby_status public.matchmaking_lobby_status;
  v_starts_at timestamptz; v_price_total integer;
  v_max_participants integer; v_current_members integer; v_amount_per_member integer;
BEGIN
  SELECT l.id, l.status, s.starts_at, l.price_total, l.max_participants
    INTO v_lobby_id, v_lobby_status, v_starts_at, v_price_total, v_max_participants
    FROM public.matchmaking_lobbies l
    JOIN public.tutor_availability_slots s ON l.availability_slot_id = s.id
    WHERE l.code = upper(trim(p_lobby_code));

  IF v_lobby_id IS NULL THEN RAISE EXCEPTION 'Lobby not found'; END IF;
  IF v_lobby_status IN ('expired', 'cancelled', 'completed') THEN RAISE EXCEPTION 'Lobby is no longer active'; END IF;
  IF v_starts_at <= now() + interval '1 day' THEN RAISE EXCEPTION 'Lobby is locked. Joining is closed 24 hours before tutoring starts.'; END IF;

  SELECT count(*) INTO v_current_members FROM public.matchmaking_lobby_members WHERE lobby_id = v_lobby_id AND status = 'active';
  IF v_current_members >= v_max_participants THEN RAISE EXCEPTION 'Lobby is full'; END IF;
  IF EXISTS (SELECT 1 FROM public.matchmaking_lobby_members WHERE lobby_id = v_lobby_id AND student_id = auth.uid() AND status = 'active') THEN
    RAISE EXCEPTION 'You are already a member of this lobby';
  END IF;

  INSERT INTO public.matchmaking_lobby_members (lobby_id, student_id, status, joined_at, updated_at)
  VALUES (v_lobby_id, auth.uid(), 'active', now(), now())
  ON CONFLICT (lobby_id, student_id) DO UPDATE SET status = 'active', joined_at = now(), left_at = NULL, updated_at = now();

  v_amount_per_member := ceil(v_price_total::numeric / v_max_participants::numeric);
  INSERT INTO public.matchmaking_lobby_payments (lobby_id, student_id, amount, status, updated_at)
  VALUES (v_lobby_id, auth.uid(), v_amount_per_member, 'pending', now())
  ON CONFLICT (lobby_id, student_id) DO UPDATE SET
    status = CASE WHEN matchmaking_lobby_payments.status = 'paid' THEN 'paid' ELSE 'pending' END,
    amount = v_amount_per_member, updated_at = now();
END;
$$;

-- Batalkan lobby
CREATE OR REPLACE FUNCTION public.cancel_matchmaking_lobby(target_lobby_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE v_creator_id uuid; v_slot_id uuid;
BEGIN
  SELECT creator_id, availability_slot_id INTO v_creator_id, v_slot_id FROM public.matchmaking_lobbies WHERE id = target_lobby_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Lobby not found'; END IF;
  IF v_creator_id <> auth.uid() THEN
    IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
      RAISE EXCEPTION 'Only the creator or an admin can cancel the lobby';
    END IF;
  END IF;
  UPDATE public.tutor_availability_slots SET status = 'available', updated_at = now() WHERE id = v_slot_id;
  UPDATE public.matchmaking_lobbies SET status = 'cancelled', updated_at = now() WHERE id = target_lobby_id;
  UPDATE public.matchmaking_lobby_members SET status = 'left', left_at = now(), updated_at = now() WHERE lobby_id = target_lobby_id AND status = 'active';
  UPDATE public.matchmaking_lobby_payments SET status = 'refunded', updated_at = now() WHERE lobby_id = target_lobby_id AND status = 'paid';
END;
$$;

-- Kick anggota dari lobby
CREATE OR REPLACE FUNCTION public.kick_matchmaking_lobby_member(p_lobby_id uuid, p_student_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE v_creator_id uuid;
BEGIN
  SELECT creator_id INTO v_creator_id FROM public.matchmaking_lobbies WHERE id = p_lobby_id;
  IF v_creator_id <> auth.uid() THEN RAISE EXCEPTION 'Only the lobby creator can kick members'; END IF;
  IF p_student_id = v_creator_id THEN RAISE EXCEPTION 'Creator cannot kick themselves'; END IF;
  UPDATE public.matchmaking_lobby_members SET status = 'left', left_at = now(), updated_at = now() WHERE lobby_id = p_lobby_id AND student_id = p_student_id AND status = 'active';
  UPDATE public.matchmaking_lobby_payments SET status = 'refunded', updated_at = now() WHERE lobby_id = p_lobby_id AND student_id = p_student_id AND status = 'paid';
END;
$$;

-- ===================
-- PAYMENT FUNCTIONS
-- ===================

-- Bayar bagian lobby (atomic)
CREATE OR REPLACE FUNCTION public.pay_lobby_share_fixed(p_lobby_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_lobby_status public.matchmaking_lobby_status;
  v_max_participants integer; v_price_total integer; v_slot_id uuid;
  v_active_members integer; v_paid_members integer;
BEGIN
  SELECT status, max_participants, price_total, availability_slot_id
    INTO v_lobby_status, v_max_participants, v_price_total, v_slot_id
    FROM public.matchmaking_lobbies WHERE id = p_lobby_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Lobby not found'; END IF;
  IF v_lobby_status NOT IN ('pending_payment', 'open') THEN
    RAISE EXCEPTION 'Payment cannot be processed for lobby status: %', v_lobby_status;
  END IF;

  INSERT INTO public.matchmaking_lobby_payments (lobby_id, student_id, amount, status, paid_at, updated_at)
  VALUES (p_lobby_id, auth.uid(), coalesce(v_price_total, 0), 'paid', now(), now())
  ON CONFLICT (lobby_id, student_id) DO UPDATE SET status = 'paid', paid_at = now(), updated_at = now();

  SELECT count(*) INTO v_active_members FROM public.matchmaking_lobby_members WHERE lobby_id = p_lobby_id AND status = 'active';
  SELECT count(*) INTO v_paid_members FROM public.matchmaking_lobby_members m
    JOIN public.matchmaking_lobby_payments p ON m.lobby_id = p.lobby_id AND m.student_id = p.student_id
    WHERE m.lobby_id = p_lobby_id AND m.status = 'active' AND p.status = 'paid';

  IF v_active_members = v_paid_members AND v_active_members > 0 THEN
    IF v_active_members >= v_max_participants THEN
      UPDATE public.matchmaking_lobbies SET status = 'paid', updated_at = now() WHERE id = p_lobby_id;
      IF v_slot_id IS NOT NULL THEN
        UPDATE public.tutor_availability_slots SET status = 'booked', updated_at = now() WHERE id = v_slot_id;
      END IF;
    ELSE
      UPDATE public.matchmaking_lobbies SET status = 'open', updated_at = now() WHERE id = p_lobby_id;
    END IF;
  END IF;
END;
$$;

-- Force lobby ke pending_payment (dengan upsert payment)
CREATE OR REPLACE FUNCTION public.force_lobby_to_pending_payment(p_lobby_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_creator_id uuid; v_price_total integer; v_max_participants integer;
  v_amount_per_member integer; v_active_members integer; v_paid_members integer;
BEGIN
  SELECT creator_id, price_total, max_participants INTO v_creator_id, v_price_total, v_max_participants
    FROM public.matchmaking_lobbies WHERE id = p_lobby_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Lobby not found'; END IF;

  v_amount_per_member := ceil(v_price_total::numeric / v_max_participants::numeric);

  INSERT INTO public.matchmaking_lobby_payments (lobby_id, student_id, amount, status, updated_at)
  VALUES (p_lobby_id, auth.uid(), v_amount_per_member, 'pending', now())
  ON CONFLICT (lobby_id, student_id) DO UPDATE SET
    status = CASE WHEN matchmaking_lobby_payments.status = 'paid' THEN 'paid' ELSE 'pending' END,
    amount = v_amount_per_member, updated_at = now();

  SELECT count(*) INTO v_active_members FROM public.matchmaking_lobby_members WHERE lobby_id = p_lobby_id AND status = 'active';
  SELECT count(*) INTO v_paid_members FROM public.matchmaking_lobby_members m
    JOIN public.matchmaking_lobby_payments p ON m.lobby_id = p.lobby_id AND m.student_id = p.student_id
    WHERE m.lobby_id = p_lobby_id AND m.status = 'active' AND p.status = 'paid';

  IF v_active_members = v_paid_members AND v_active_members > 0 THEN
    IF v_active_members >= v_max_participants THEN
      UPDATE public.matchmaking_lobbies SET status = 'paid', updated_at = now() WHERE id = p_lobby_id;
    ELSE
      UPDATE public.matchmaking_lobbies SET status = 'open', updated_at = now() WHERE id = p_lobby_id;
    END IF;
  ELSE
    UPDATE public.matchmaking_lobbies SET status = 'pending_payment', expires_at = now() + interval '1 hour', updated_at = now() WHERE id = p_lobby_id;
  END IF;
END;
$$;

-- ===================
-- ADMIN FUNCTIONS
-- ===================

-- Hapus akun pengguna secara atomik (admin only)
CREATE OR REPLACE FUNCTION public.admin_delete_user(target_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
  v_is_adm boolean;
  v_tutor_profile_ids uuid[];
  v_slot_ids uuid[];
  v_lobby_ids uuid[];
BEGIN
  SELECT EXISTS (SELECT 1 FROM public.profiles WHERE id = v_admin_id AND role = 'admin') INTO v_is_adm;
  IF NOT v_is_adm THEN RAISE EXCEPTION 'Akses ditolak: Hanya admin yang dapat menghapus akun.'; END IF;
  IF target_user_id = v_admin_id THEN RAISE EXCEPTION 'Tidak dapat menghapus akun admin Anda sendiri.'; END IF;

  SELECT array_agg(id) INTO v_tutor_profile_ids FROM public.tutor_profiles WHERE user_id = target_user_id;
  IF v_tutor_profile_ids IS NOT NULL THEN
    SELECT array_agg(id) INTO v_slot_ids FROM public.tutor_availability_slots WHERE tutor_profile_id = ANY(v_tutor_profile_ids);
  END IF;

  SELECT array_agg(DISTINCT id) INTO v_lobby_ids FROM public.matchmaking_lobbies
  WHERE creator_id = target_user_id
     OR (v_tutor_profile_ids IS NOT NULL AND tutor_profile_id = ANY(v_tutor_profile_ids))
     OR (v_slot_ids IS NOT NULL AND availability_slot_id = ANY(v_slot_ids));

  IF v_lobby_ids IS NOT NULL THEN
    DELETE FROM public.matchmaking_lobby_payments WHERE lobby_id = ANY(v_lobby_ids);
    DELETE FROM public.matchmaking_lobby_members WHERE lobby_id = ANY(v_lobby_ids);
    DELETE FROM public.matchmaking_lobbies WHERE id = ANY(v_lobby_ids);
  END IF;

  DELETE FROM public.matchmaking_lobby_payments WHERE student_id = target_user_id;
  DELETE FROM public.matchmaking_lobby_members WHERE student_id = target_user_id;
  DELETE FROM public.reports WHERE admin_id = target_user_id;
  DELETE FROM public.study_materials WHERE uploaded_by = target_user_id;

  IF v_slot_ids IS NOT NULL THEN DELETE FROM public.tutor_availability_slots WHERE id = ANY(v_slot_ids); END IF;
  IF v_tutor_profile_ids IS NOT NULL THEN DELETE FROM public.tutor_profiles WHERE id = ANY(v_tutor_profile_ids); END IF;

  DELETE FROM public.student_profiles WHERE id = target_user_id;
  DELETE FROM public.admin_profiles WHERE id = target_user_id;
  DELETE FROM public.profiles WHERE id = target_user_id;
  DELETE FROM auth.users WHERE id = target_user_id;
END;
$$;

-- ===================
-- CLEANUP FUNCTIONS
-- ===================

-- Cleanup lobby & slot yang expired
CREATE OR REPLACE FUNCTION public.cleanup_expired_lobbies_and_slots()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE v_lobby RECORD; v_payment RECORD;
BEGIN
  FOR v_lobby IN SELECT l.id, l.availability_slot_id FROM public.matchmaking_lobbies l
    WHERE l.status = 'pending_payment' AND l.expires_at < now()
  LOOP
    IF NOT EXISTS (
      SELECT 1 FROM public.matchmaking_lobby_payments
      WHERE lobby_id = v_lobby.id
        AND student_id = (SELECT creator_id FROM public.matchmaking_lobbies WHERE id = v_lobby.id)
        AND status = 'paid'
    ) THEN
      UPDATE public.matchmaking_lobbies SET status = 'expired', updated_at = now() WHERE id = v_lobby.id;
      UPDATE public.tutor_availability_slots SET status = 'available', updated_at = now() WHERE id = v_lobby.availability_slot_id;
      UPDATE public.matchmaking_lobby_payments SET status = 'refunded', updated_at = now() WHERE lobby_id = v_lobby.id AND status = 'paid';
      UPDATE public.matchmaking_lobby_members SET status = 'left', left_at = now(), updated_at = now() WHERE lobby_id = v_lobby.id AND status = 'active';
    END IF;
  END LOOP;

  -- Auto-complete lobbies yang kelasnya sudah selesai
  UPDATE public.matchmaking_lobbies l SET status = 'completed', updated_at = now()
  FROM public.tutor_availability_slots s
  WHERE l.availability_slot_id = s.id AND l.status IN ('open', 'paid') AND s.ends_at < now();

  -- Perbaiki slot held yang harusnya booked
  UPDATE public.tutor_availability_slots s SET status = 'booked', updated_at = now()
  FROM public.matchmaking_lobbies l
  WHERE l.availability_slot_id = s.id AND l.status IN ('paid', 'completed') AND s.status = 'held';
END;
$$;

-- Laporan pembayaran
CREATE OR REPLACE FUNCTION public.get_payment_report()
RETURNS TABLE(
  payment_id uuid, lobby_id uuid, lobby_title text, tutor_name text,
  tutor_user_id uuid, student_id uuid, amount integer, status text,
  paid_at timestamptz, created_at timestamptz
)
LANGUAGE plpgsql STABLE
AS $$
BEGIN
  RETURN QUERY
  SELECT p.id, p.lobby_id, l.title, coalesce(tp.full_name, 'Unknown'),
    tp.user_id, p.student_id, p.amount, p.status, p.paid_at, p.created_at
  FROM public.matchmaking_lobby_payments p
  JOIN public.matchmaking_lobbies l ON l.id = p.lobby_id
  LEFT JOIN public.tutor_profiles tp ON tp.id = l.tutor_profile_id
  WHERE p.status IN ('paid', 'refunded')
  ORDER BY p.paid_at DESC NULLS LAST;
END;
$$;

-- Hitung net income tutor
CREATE OR REPLACE FUNCTION public.calculate_tutor_net_income(p_tutor_user_id uuid)
RETURNS TABLE(total_gross numeric, platform_fee numeric, net_income numeric, total_students bigint)
LANGUAGE plpgsql STABLE
AS $$
BEGIN
  RETURN QUERY
  SELECT
    coalesce(SUM(p.amount), 0),
    round(coalesce(SUM(p.amount), 0) * 0.2),
    round(coalesce(SUM(p.amount), 0) * 0.8),
    COUNT(DISTINCT p.student_id)
  FROM public.matchmaking_lobby_payments p
  JOIN public.matchmaking_lobbies l ON l.id = p.lobby_id
  JOIN public.tutor_profiles tp ON tp.id = l.tutor_profile_id
  WHERE tp.user_id = p_tutor_user_id AND p.status = 'paid';
END;
$$;
