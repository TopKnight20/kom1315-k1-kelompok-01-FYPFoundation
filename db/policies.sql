-- ============================================================================
-- FYP Foundation — Database Row Level Security (RLS) Policies
-- ============================================================================
-- File      : db/policies.sql
-- Deskripsi : Semua policy keamanan per tabel untuk role anon, authenticated, dan admin
-- Urutan    : Jalankan SETELAH schema.sql dan functions.sql
-- ============================================================================

-- ===================
-- 1. PROFILES
-- ===================
DROP POLICY IF EXISTS "Admins can manage profiles" ON public.profiles;
CREATE POLICY "Admins can manage profiles" ON public.profiles
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Allow authenticated users to read profiles" ON public.profiles;
CREATE POLICY "Allow authenticated users to read profiles" ON public.profiles
  FOR SELECT TO authenticated
  USING (true);

DROP POLICY IF EXISTS "Allow users to update their own profile" ON public.profiles;
CREATE POLICY "Allow users to update their own profile" ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

-- ===================
-- 2. ADMIN PROFILES
-- ===================
DROP POLICY IF EXISTS "Admins can manage own subtype profile" ON public.admin_profiles;
CREATE POLICY "Admins can manage own subtype profile" ON public.admin_profiles
  FOR ALL TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

DROP POLICY IF EXISTS "Admins can manage admin profiles" ON public.admin_profiles;
CREATE POLICY "Admins can manage admin profiles" ON public.admin_profiles
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin()); 

-- ===================
-- 3. STUDENT PROFILES
-- ===================
DROP POLICY IF EXISTS "Students can manage their own subtype profile" ON public.student_profiles;
CREATE POLICY "Students can manage their own subtype profile" ON public.student_profiles
  FOR ALL TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

DROP POLICY IF EXISTS "Admins can manage student profiles" ON public.student_profiles;
CREATE POLICY "Admins can manage student profiles" ON public.student_profiles
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 4. SUBJECTS
-- ===================
DROP POLICY IF EXISTS "Subjects are public readable" ON public.subjects;
CREATE POLICY "Subjects are public readable" ON public.subjects
  FOR SELECT TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS "Admins can manage subjects" ON public.subjects;
CREATE POLICY "Admins can manage subjects" ON public.subjects
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 5. TUTOR PROFILES
-- ===================
DROP POLICY IF EXISTS "Approved tutors are public readable" ON public.tutor_profiles;
CREATE POLICY "Approved tutors are public readable" ON public.tutor_profiles
  FOR SELECT TO anon, authenticated
  USING (status = 'approved');

DROP POLICY IF EXISTS "Allow authenticated users to read tutor profiles" ON public.tutor_profiles;
CREATE POLICY "Allow authenticated users to read tutor profiles" ON public.tutor_profiles
  FOR SELECT TO authenticated
  USING (true);

DROP POLICY IF EXISTS "Tutors can update own profile" ON public.tutor_profiles;
CREATE POLICY "Tutors can update own profile" ON public.tutor_profiles
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "Tutors can insert own profile" ON public.tutor_profiles;
CREATE POLICY "Tutors can insert own profile" ON public.tutor_profiles
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "Admins can manage tutor profiles" ON public.tutor_profiles;
CREATE POLICY "Admins can manage tutor profiles" ON public.tutor_profiles
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 6. TUTOR AVAILABILITY SLOTS
-- ===================
DROP POLICY IF EXISTS "Users can read their own availability slots" ON public.tutor_availability_slots;
CREATE POLICY "Users can read their own availability slots" ON public.tutor_availability_slots
  FOR SELECT TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS "Admins can manage availability" ON public.tutor_availability_slots;
CREATE POLICY "Admins can manage availability" ON public.tutor_availability_slots
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 7. MATCHMAKING LOBBIES
-- ===================
DROP POLICY IF EXISTS "Public lobbies are readable" ON public.matchmaking_lobbies;
CREATE POLICY "Public lobbies are readable" ON public.matchmaking_lobbies
  FOR SELECT TO anon, authenticated
  USING (visibility = 'public');

DROP POLICY IF EXISTS "Allow authenticated users to view public lobbies or lobbies they belong to" ON public.matchmaking_lobbies;
CREATE POLICY "Allow authenticated users to view public lobbies or lobbies they belong to" ON public.matchmaking_lobbies
  FOR SELECT TO authenticated
  USING (
    visibility = 'public' 
    OR creator_id = auth.uid() 
    OR EXISTS (
      SELECT 1 FROM public.matchmaking_lobby_members m 
      WHERE m.lobby_id = matchmaking_lobbies.id AND m.student_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "Allow authenticated users to create lobbies" ON public.matchmaking_lobbies;
CREATE POLICY "Allow authenticated users to create lobbies" ON public.matchmaking_lobbies
  FOR INSERT TO authenticated
  WITH CHECK (creator_id = auth.uid());

DROP POLICY IF EXISTS "Allow creators to update their own lobbies" ON public.matchmaking_lobbies;
CREATE POLICY "Allow creators to update their own lobbies" ON public.matchmaking_lobbies
  FOR UPDATE TO authenticated
  USING (creator_id = auth.uid());

DROP POLICY IF EXISTS "Allow active members to update lobby" ON public.matchmaking_lobbies;
CREATE POLICY "Allow active members to update lobby" ON public.matchmaking_lobbies
  FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.matchmaking_lobby_members m 
      WHERE m.lobby_id = matchmaking_lobbies.id AND m.student_id = auth.uid() AND m.status = 'active'
    )
  );

DROP POLICY IF EXISTS "Allow creators to delete their own lobbies" ON public.matchmaking_lobbies;
CREATE POLICY "Allow creators to delete their own lobbies" ON public.matchmaking_lobbies
  FOR DELETE TO authenticated
  USING (creator_id = auth.uid());

DROP POLICY IF EXISTS "Admins can manage lobbies" ON public.matchmaking_lobbies;
CREATE POLICY "Admins can manage lobbies" ON public.matchmaking_lobbies
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 8. MATCHMAKING LOBBY MEMBERS
-- ===================
DROP POLICY IF EXISTS "Allow authenticated users to view active lobby memberships" ON public.matchmaking_lobby_members;
CREATE POLICY "Allow authenticated users to view active lobby memberships" ON public.matchmaking_lobby_members
  FOR SELECT TO authenticated
  USING (true);

DROP POLICY IF EXISTS "Allow students to join lobbies" ON public.matchmaking_lobby_members;
CREATE POLICY "Allow students to join lobbies" ON public.matchmaking_lobby_members
  FOR INSERT TO authenticated
  WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "Allow students to update their own membership" ON public.matchmaking_lobby_members;
CREATE POLICY "Allow students to update their own membership" ON public.matchmaking_lobby_members
  FOR UPDATE TO authenticated
  USING (student_id = auth.uid());

DROP POLICY IF EXISTS "Allow students to leave lobbies" ON public.matchmaking_lobby_members;
CREATE POLICY "Allow students to leave lobbies" ON public.matchmaking_lobby_members
  FOR DELETE TO authenticated
  USING (student_id = auth.uid());

DROP POLICY IF EXISTS "Admins can manage lobby members" ON public.matchmaking_lobby_members;
CREATE POLICY "Admins can manage lobby members" ON public.matchmaking_lobby_members
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 9. MATCHMAKING LOBBY PAYMENTS
-- ===================
DROP POLICY IF EXISTS "Allow students to view payments for their lobbies" ON public.matchmaking_lobby_payments;
CREATE POLICY "Allow students to view payments for their lobbies" ON public.matchmaking_lobby_payments
  FOR SELECT TO authenticated
  USING (
    student_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.matchmaking_lobby_members m
      WHERE m.lobby_id = matchmaking_lobby_payments.lobby_id AND m.student_id = auth.uid() AND m.status = 'active'
    )
    OR EXISTS (
      SELECT 1 FROM public.tutor_profiles tp
      JOIN public.matchmaking_lobbies l ON tp.id = l.tutor_profile_id
      WHERE l.id = matchmaking_lobby_payments.lobby_id AND tp.user_id = auth.uid()
    )
    OR public.is_admin()
  );

DROP POLICY IF EXISTS "Allow students to insert their own payments" ON public.matchmaking_lobby_payments;
CREATE POLICY "Allow students to insert their own payments" ON public.matchmaking_lobby_payments
  FOR INSERT TO authenticated
  WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "Allow students to update their own payments" ON public.matchmaking_lobby_payments;
CREATE POLICY "Allow students to update their own payments" ON public.matchmaking_lobby_payments
  FOR UPDATE TO authenticated
  USING (student_id = auth.uid())
  WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "Admins can manage payments" ON public.matchmaking_lobby_payments;
CREATE POLICY "Admins can manage payments" ON public.matchmaking_lobby_payments
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 10. REPORTS
-- ===================
DROP POLICY IF EXISTS "Allow admins to manage reports" ON public.reports;
CREATE POLICY "Allow admins to manage reports" ON public.reports
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ===================
-- 11. STUDY MATERIALS
-- ===================
DROP POLICY IF EXISTS "Allow authenticated users to read study materials" ON public.study_materials;
CREATE POLICY "Allow authenticated users to read study materials" ON public.study_materials
  FOR SELECT TO authenticated
  USING (true);

-- ===================
-- 12. STORAGE OBJECTS (Bucket: avatars)
-- ===================
DROP POLICY IF EXISTS "Public Access for avatars" ON storage.objects;
CREATE POLICY "Public Access for avatars" ON storage.objects
  FOR SELECT TO public
  USING (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Auth Insert for avatars" ON storage.objects;
CREATE POLICY "Auth Insert for avatars" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Auth Update for avatars" ON storage.objects;
CREATE POLICY "Auth Update for avatars" ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Auth Delete for avatars" ON storage.objects;
CREATE POLICY "Auth Delete for avatars" ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'avatars');

-- ===================
-- 13. VIEW: tutor_profiles_with_profiles
-- ===================
-- View harus mengikuti RLS tabel asal (security invoker), bukan hak pemilik view
-- yang melewati RLS (security definer).
ALTER VIEW public.tutor_profiles_with_profiles SET (security_invoker = true);