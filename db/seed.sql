-- ============================================================================
-- FYP Foundation — Initial Seed Data
-- ============================================================================
-- File      : db/seed.sql
-- Deskripsi : Data master awal untuk mata kuliah (subjects)
-- Urutan    : Jalankan TERAKHIR setelah schema, functions, triggers, policies
-- ============================================================================

INSERT INTO public.subjects (id, name, code, description) VALUES
  ('6c2306fb-1815-4fa2-b2d9-17865c1a7cbb', 'Struktur Data dan Algoritma', 'KOM202', 'Mata kuliah dasar ilmu komputer yang mempelajari struktur data linear dan non-linear serta algoritma efisien.'),
  ('0e4eafe7-088a-40a2-9bc5-c64a383db3d5', 'Pemrograman Berorientasi Objek', 'KOM204', 'Konsep OOP menggunakan Java/C++, inheritance, polymorphism, abstraction, dan design patterns.'),
  ('b7ef5d81-c30f-4318-ae9f-0740a3dd2561', 'Basis Data', 'KOM206', 'Perancangan basis data relasional, normalisasi, SQL lanjutan, transaksi, dan indexing.'),
  ('b5d2780e-3140-42f8-958b-e85df64985ce', 'Jaringan Komputer', 'KOM208', 'Model OSI, TCP/IP, routing, switching, protokol jaringan, dan keamanan dasar jaringan.'),
  ('f7c32bf2-2f3a-4467-b50a-f0bbf38d8d7b', 'Kecerdasan Buatan', 'KOM302', 'Konsep dasar AI, search algorithms, machine learning, neural networks, dan natural language processing.'),
  ('f7363673-8ef4-4861-b4f6-efb5f7e34ef3', 'Sistem Operasi', 'KOM205', 'Manajemen memori, proses, threads, concurrency, file systems, dan virtualisasi.')
ON CONFLICT (name) DO UPDATE SET
  code = EXCLUDED.code,
  description = EXCLUDED.description;
