-- ============================================================================
-- FYP Foundation — Database Schema (DDL)
-- ============================================================================
-- Platform  : Supabase (PostgreSQL 15+)
-- File      : db/schema.sql
-- Deskripsi : Definisi tabel, enum types, constraints, dan indexes
-- Urutan    : Jalankan file ini PERTAMA sebelum functions, triggers, policies
-- ============================================================================

-- ===================
-- 1. ENUM TYPES
-- ===================

CREATE TYPE public.user_role AS ENUM ('student', 'tutor', 'admin');
CREATE TYPE public.tutor_status AS ENUM ('pending', 'approved', 'rejected');
CREATE TYPE public.tutor_availability_status AS ENUM ('available', 'held', 'booked', 'cancelled');
CREATE TYPE public.matchmaking_lobby_visibility AS ENUM ('public', 'private');
CREATE TYPE public.matchmaking_lobby_status AS ENUM ('open', 'pending_payment', 'paid', 'expired', 'cancelled', 'completed');
CREATE TYPE public.matchmaking_lobby_member_status AS ENUM ('active', 'left', 'kicked');

-- ===================
-- 2. TABEL UTAMA
-- ===================

-- Profil pengguna (1:1 dengan auth.users)
CREATE TABLE public.profiles (
  id          uuid NOT NULL,
  email       text,
  role        public.user_role NOT NULL DEFAULT 'student',
  full_name   text,
  image_url   text,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT profiles_pkey    PRIMARY KEY (id),
  CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id)
);

-- Sub-profil admin
CREATE TABLE public.admin_profiles (
  id          uuid NOT NULL,
  full_name   text,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT admin_profiles_pkey    PRIMARY KEY (id),
  CONSTRAINT admin_profiles_id_fkey FOREIGN KEY (id) REFERENCES public.profiles(id)
);

-- Sub-profil siswa
CREATE TABLE public.student_profiles (
  id          uuid NOT NULL,
  full_name   text,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT student_profiles_pkey    PRIMARY KEY (id),
  CONSTRAINT student_profiles_id_fkey FOREIGN KEY (id) REFERENCES public.profiles(id)
);

-- Mata kuliah
CREATE TABLE public.subjects (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  name        text NOT NULL,
  code        text,
  description text,
  created_at  timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT subjects_pkey     PRIMARY KEY (id),
  CONSTRAINT subjects_name_key UNIQUE (name),
  CONSTRAINT subjects_code_key UNIQUE (code)
);

-- Profil tutor
CREATE TABLE public.tutor_profiles (
  id            uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id       uuid,
  subject_id    uuid,
  full_name     text,
  bio           text,
  hourly_rate   integer NOT NULL CHECK (hourly_rate >= 0),
  rating        numeric NOT NULL DEFAULT 0 CHECK (rating >= 0 AND rating <= 5),
  reviews_count integer NOT NULL DEFAULT 0 CHECK (reviews_count >= 0),
  image_url     text,
  status        public.tutor_status NOT NULL DEFAULT 'pending',
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT tutor_profiles_pkey           PRIMARY KEY (id),
  CONSTRAINT tutor_profiles_user_id_key    UNIQUE (user_id),
  CONSTRAINT tutor_profiles_user_id_fkey   FOREIGN KEY (user_id) REFERENCES public.profiles(id),
  CONSTRAINT tutor_profiles_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.subjects(id)
);

-- Slot ketersediaan tutor
CREATE TABLE public.tutor_availability_slots (
  id                   uuid NOT NULL DEFAULT gen_random_uuid(),
  tutor_profile_id     uuid NOT NULL,
  subject_id           uuid NOT NULL,
  starts_at            timestamptz NOT NULL,
  ends_at              timestamptz NOT NULL,
  location             text NOT NULL DEFAULT 'Online',
  meeting_url          text,
  price_total          integer NOT NULL CHECK (price_total >= 0),
  max_participants     integer NOT NULL DEFAULT 4 CHECK (max_participants > 0),
  status               public.tutor_availability_status NOT NULL DEFAULT 'available',
  notes                text,
  recurrence_group_id  uuid,
  recurrence_pattern   text NOT NULL DEFAULT 'none' CHECK (recurrence_pattern IN ('none', 'weekly')),
  recurrence_index     integer NOT NULL DEFAULT 0 CHECK (recurrence_index >= 0),
  created_at           timestamptz NOT NULL DEFAULT now(),
  updated_at           timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT tutor_availability_slots_pkey                PRIMARY KEY (id),
  CONSTRAINT tutor_availability_slots_tutor_profile_id_fkey FOREIGN KEY (tutor_profile_id) REFERENCES public.tutor_profiles(id),
  CONSTRAINT tutor_availability_slots_subject_id_fkey     FOREIGN KEY (subject_id) REFERENCES public.subjects(id)
);

-- Lobby matchmaking
CREATE TABLE public.matchmaking_lobbies (
  id                   uuid NOT NULL DEFAULT gen_random_uuid(),
  code                 text NOT NULL,
  creator_id           uuid NOT NULL,
  subject_id           uuid NOT NULL,
  tutor_profile_id     uuid NOT NULL,
  availability_slot_id uuid NOT NULL,
  course_session_id    uuid,
  title                text NOT NULL,
  description          text,
  visibility           public.matchmaking_lobby_visibility NOT NULL DEFAULT 'public',
  status               public.matchmaking_lobby_status NOT NULL DEFAULT 'open',
  min_participants     integer NOT NULL DEFAULT 2 CHECK (min_participants > 0),
  max_participants     integer NOT NULL DEFAULT 4 CHECK (max_participants > 0),
  price_total          integer NOT NULL CHECK (price_total >= 0),
  net_income           integer DEFAULT 0 CHECK (net_income >= 0),
  expires_at           timestamptz NOT NULL,
  created_at           timestamptz NOT NULL DEFAULT now(),
  updated_at           timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT matchmaking_lobbies_pkey                       PRIMARY KEY (id),
  CONSTRAINT matchmaking_lobbies_code_key                   UNIQUE (code),
  CONSTRAINT matchmaking_lobbies_creator_id_fkey            FOREIGN KEY (creator_id) REFERENCES public.profiles(id),
  CONSTRAINT matchmaking_lobbies_subject_id_fkey            FOREIGN KEY (subject_id) REFERENCES public.subjects(id),
  CONSTRAINT matchmaking_lobbies_tutor_profile_id_fkey      FOREIGN KEY (tutor_profile_id) REFERENCES public.tutor_profiles(id),
  CONSTRAINT matchmaking_lobbies_availability_slot_id_fkey  FOREIGN KEY (availability_slot_id) REFERENCES public.tutor_availability_slots(id)
);

-- Anggota lobby
CREATE TABLE public.matchmaking_lobby_members (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  lobby_id    uuid NOT NULL,
  student_id  uuid NOT NULL,
  status      public.matchmaking_lobby_member_status NOT NULL DEFAULT 'active',
  joined_at   timestamptz NOT NULL DEFAULT now(),
  left_at     timestamptz,
  updated_at  timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT matchmaking_lobby_members_pkey                    PRIMARY KEY (id),
  CONSTRAINT matchmaking_lobby_members_lobby_id_student_id_key UNIQUE (lobby_id, student_id),
  CONSTRAINT matchmaking_lobby_members_lobby_id_fkey           FOREIGN KEY (lobby_id) REFERENCES public.matchmaking_lobbies(id),
  CONSTRAINT matchmaking_lobby_members_student_id_fkey         FOREIGN KEY (student_id) REFERENCES public.profiles(id)
);

-- Pembayaran lobby
CREATE TABLE public.matchmaking_lobby_payments (
  id              uuid NOT NULL DEFAULT gen_random_uuid(),
  lobby_id        uuid NOT NULL,
  student_id      uuid NOT NULL,
  amount          integer NOT NULL CHECK (amount >= 0),
  status          text NOT NULL DEFAULT 'paid' CHECK (status IN ('pending', 'paid', 'failed', 'refund_pending', 'refunded')),
  payment_method  text,
  invoice_code    text,
  paid_at         timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT matchmaking_lobby_payments_pkey                    PRIMARY KEY (id),
  CONSTRAINT matchmaking_lobby_payments_lobby_id_student_id_key UNIQUE (lobby_id, student_id),
  CONSTRAINT matchmaking_lobby_payments_lobby_id_fkey           FOREIGN KEY (lobby_id) REFERENCES public.matchmaking_lobbies(id),
  CONSTRAINT matchmaking_lobby_payments_student_id_fkey         FOREIGN KEY (student_id) REFERENCES public.profiles(id)
);

-- Laporan admin
CREATE TABLE public.reports (
  id           uuid NOT NULL DEFAULT gen_random_uuid(),
  admin_id     uuid NOT NULL,
  report_type  text NOT NULL,
  period_start date NOT NULL,
  period_end   date NOT NULL,
  data         jsonb,
  created_at   timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT reports_pkey          PRIMARY KEY (id),
  CONSTRAINT reports_admin_id_fkey FOREIGN KEY (admin_id) REFERENCES public.profiles(id)
);

-- Materi belajar
CREATE TABLE public.study_materials (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  title       text NOT NULL,
  description text,
  file_url    text NOT NULL,
  uploaded_by uuid NOT NULL,
  subject_id  uuid NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT study_materials_pkey              PRIMARY KEY (id),
  CONSTRAINT study_materials_uploaded_by_fkey  FOREIGN KEY (uploaded_by) REFERENCES public.profiles(id),
  CONSTRAINT study_materials_subject_id_fkey   FOREIGN KEY (subject_id) REFERENCES public.subjects(id)
);

-- ===================
-- 3. ENABLE RLS
-- ===================

ALTER TABLE public.profiles                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_profiles             ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_profiles           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subjects                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tutor_profiles             ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tutor_availability_slots   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.matchmaking_lobbies        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.matchmaking_lobby_members  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.matchmaking_lobby_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports                    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_materials            ENABLE ROW LEVEL SECURITY;
