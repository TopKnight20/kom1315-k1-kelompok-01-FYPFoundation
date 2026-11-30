-- ============================================================================
-- FYP Foundation — Database Triggers
-- ============================================================================
-- File      : db/triggers.sql
-- Deskripsi : Semua trigger yang auto-fire pada INSERT/UPDATE/DELETE
-- Urutan    : Jalankan SETELAH functions.sql
-- ============================================================================

-- ===================
-- AUTH TRIGGERS (schema: auth)
-- ===================

-- Sinkronisasi auth.users → profiles saat user baru sign up / login
CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_profile_from_auth_user();

CREATE OR REPLACE TRIGGER on_auth_user_updated
  AFTER UPDATE ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_profile_from_auth_user();

-- ===================
-- PROFILE TRIGGERS
-- ===================

-- Auto-set full_name dari email jika kosong
CREATE OR REPLACE TRIGGER trg_set_profiles_full_name_from_email
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.set_profiles_full_name_from_email();

-- Auto-set updated_at
CREATE OR REPLACE TRIGGER set_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- Auto-create sub-profile berdasarkan role
CREATE OR REPLACE TRIGGER trg_sync_profile_role_children
  AFTER INSERT OR UPDATE OF role ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_profile_role_children();

-- Propagate nama profil ke tutor_profiles
CREATE OR REPLACE TRIGGER trg_propagate_profile_name_to_tutor
  AFTER UPDATE OF full_name ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.propagate_profile_name_to_tutor_profile();

-- ===================
-- TUTOR TRIGGERS
-- ===================

-- Auto-set updated_at
CREATE OR REPLACE TRIGGER set_tutor_profiles_updated_at
  BEFORE UPDATE ON public.tutor_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- Sync nama tutor dari profiles saat INSERT
CREATE OR REPLACE TRIGGER trg_sync_tutor_profile_name
  BEFORE INSERT ON public.tutor_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_tutor_profile_name_from_profile();

-- Auto-set updated_at pada slots
CREATE OR REPLACE TRIGGER set_tutor_availability_slots_updated_at
  BEFORE UPDATE ON public.tutor_availability_slots
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- ===================
-- LOBBY TRIGGERS
-- ===================

-- Auto-set updated_at
CREATE OR REPLACE TRIGGER set_matchmaking_lobbies_updated_at
  BEFORE UPDATE ON public.matchmaking_lobbies
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- Auto-set updated_at pada members
CREATE OR REPLACE TRIGGER set_matchmaking_lobby_members_updated_at
  BEFORE UPDATE ON public.matchmaking_lobby_members
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- Auto-handle member leave (transfer creator, cancel lobby jika kosong)
CREATE OR REPLACE TRIGGER trg_matchmaking_lobby_member_leave
  AFTER UPDATE ON public.matchmaking_lobby_members
  FOR EACH ROW
  WHEN (NEW.status = 'left' AND OLD.status = 'active')
  EXECUTE FUNCTION public.on_matchmaking_lobby_member_leave();

-- ===================
-- SUB-PROFILE TRIGGERS
-- ===================

CREATE OR REPLACE TRIGGER set_student_profiles_updated_at
  BEFORE UPDATE ON public.student_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE OR REPLACE TRIGGER set_admin_profiles_updated_at
  BEFORE UPDATE ON public.admin_profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();
