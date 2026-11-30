# PROJECT CONTEXT & KNOWLEDGE BASE
## FYP Foundation — Peer Tutoring Matchmaking Platform
**Mata Kuliah:** KOM1315 – Keamanan Informasi (Semester Genap 2026/2027)  
**Dosen Pengampu:** Dr. Shelvie Nidya Neyman, S.Kom, M.Si  
**Institution:** IPB University — Sekolah Sains Data, Matematika dan Informatika  
**Repository:** `https://github.com/TopKnight20/FYP-Security-Module` (Tag rilis: `v1.0-final`)  
**Workspace Directory:** `c:\Users\USER\OneDrive\Documents\Keamanan Informasi\FYP-Security-Module`

---

## 1. Ringkasan Eksekutif Projek
FYP Foundation adalah platform web peer-to-peer matchmaking tutoring yang mempertemukan mahasiswa sebagai siswa dengan tutor sebaya yang terverifikasi. Sistem ini mengadopsi mekanisme *matchmaking lobby* di mana beberapa siswa dapat bergabung dalam satu sesi belajar dan membagi biaya bimbingan secara rata (*split-bill*).

Fokus utama proyek ini dalam konteks **Keamanan Informasi** adalah penerapan prinsip **AAA (Authentication, Authorization, Accounting)** secara ketat, pertahanan berlapis pada tingkat basis data relasional (*database-level security*), serta modul kriptografi data sensitif.

---

## 2. Tech Stack & Environment
- **Frontend:** React 18, TypeScript, Tailwind CSS 4, Vite 6, Lucide Icons, Chart.js / Plotly.js
- **Backend as a Service (BaaS):** Supabase (PostgreSQL 15+, Supabase Auth, Storage Engine, Edge Functions)
- **Kriptografi & Security:** Web Cryptography API / Deno SubtleCrypto (AES-256-GCM), Bcrypt password hashing + salt, HTTPS / TLS 1.3
- **Testing:** TypeScript test runner (`tsx`), skrip audit keamanan dan benchmark performa
- **Deployment:** Vercel (SPA routing rewrite ke `index.html`)

### Konfigurasi Supabase Project
- **Project ID:** `wxorkretpywsnoqgrlri`
- **Project URL:** `https://wxorkretpywsnoqgrlri.supabase.co`
- **Publishable Key (Anon):** `sb_publishable_H6DrmY2jQLsUdlZmgdszHA_IxoQpX45` (disimpan pada `.env.local`, dikecualikan dari Git via `.gitignore`)
- **Template Env:** `.env.example`

---

## 3. Implementasi Keamanan Informasi (AAA Model)

### A. Authentication (Autentikasi)
- **Google OAuth 2.0 / OpenID Connect (OIDC):** Login SSO aman via Supabase Auth tanpa menyimpan kredensial mentah di database lokal.
- **Email & Password:** Password tersimpan dalam bentuk cryptographic hash (Bcrypt dengan salt otomatis) pada tabel internal `auth.users`.
- **JWT (JSON Web Token):** Sesi pengguna menggunakan Bearer Token terenkripsi kriptografis (HMAC-SHA256 / RS256) dengan rotasi sesi via refresh token.
- **Auto-Sync Profile:** Trigger database `sync_profile_from_auth_user()` memetakan akun dari `auth.users` ke tabel publik `public.profiles` secara otomatis saat signup/login.

### B. Authorization (Otorisasi & RBAC)
- **3 Peran Pengguna (Role-Based Access Control):** `student` (siswa), `tutor` (pengajar), dan `admin` (administrator).
- **PostgreSQL Row-Level Security (RLS) di 11 Tabel:**
  - `profiles`: Siswa/tutor hanya bisa UPDATE datanya sendiri (`id = auth.uid()`). Admin memiliki hak akses penuh (`public.is_admin()`).
  - `matchmaking_lobbies`: Lobby publik dapat dibaca semua orang, lobby privat hanya dapat diakses creator dan member aktif.
  - `matchmaking_lobby_payments`: Siswa hanya dapat melihat pembayaran miliknya atau pembayaran dalam lobby aktifnya. Dilarang melihat riwayat siswa lain.
  - `storage.objects` (Bucket `avatars`): Hanya pengguna terotentikasi (`authenticated`) yang memiliki hak INSERT, UPDATE, dan DELETE berkas foto profil.
- **Stored Procedures Berhak Akses Khusus (`SECURITY DEFINER`):**
  - `create_matchmaking_lobby`: Memvalidasi ketersediaan slot sebelum mengubah status menjadi `held`.
  - `join_matchmaking_lobby`: Memvalidasi batas kapasitas peserta, status lobby, dan batas waktu 24 jam sebelum kelas dimulai.
  - `pay_lobby_share_fixed`: Mengamankan transaksi pembayaran antar-anggota dan menaikkan status lobby ke `paid` serta slot ke `booked` secara atomik saat seluruh kuota terpenuhi.
  - `admin_delete_user`: Memverifikasi peran admin (`is_admin()`), mencegah admin menghapus dirinya sendiri, dan secara atomik membersihkan seluruh relasi tabel anak (`payments`, `members`, `lobbies`, `slots`, `profiles`, hingga `auth.users`).

### C. Accounting (Akuntansi & Audit Trail)
- **Timestamps Otomatis:** Seluruh tabel inti mencatat `created_at` dan `updated_at` melalui trigger otomatis `set_updated_at()`.
- **Riwayat Partisipasi:** Tabel `matchmaking_lobby_members` mencatat kapan siswa bergabung (`joined_at`) dan keluar (`left_at`).
- **Ledger Transaksi:** Tabel `matchmaking_lobby_payments` mencatat siklus pembayaran (`pending`, `paid`, `refunded`, `failed`) lengkap dengan `invoice_code` dan `paid_at`.
- **Audit Finansial:** Fungsi `get_payment_report()` dan `calculate_tutor_net_income()` menghitung pembagian pendapatan: biaya platform 20% dan pendapatan bersih tutor 80%.

### D. Kriptografi Data at Rest & in Transit
- **In Transit:** HTTPS / TLS 1.3 enkripsi end-to-end.
- **At Rest:** Enkripsi storage disk Supabase (AES-256) serta modul Edge Function `supabase/functions/crypto-data/index.ts` yang mengimplementasikan **AES-256-GCM** (IV acak 96-bit + Auth Tag 128-bit) dengan kunci disimpan di server secret environment (`CRYPTO_KEY`).

---

## 4. Struktur Folder & File Utama
```text
FYP-Security-Module/
├── src/                          # Sumber kode aplikasi frontend (React + TypeScript)
│   ├── app/
│   │   ├── App.tsx               # Root component dan alur routing utama
│   │   ├── components/           # Komponen UI utama (Admin, Student, Tutor Dashboard, Lobby)
│   │   └── context/AuthContext.tsx # Context autentikasi global Supabase
│   ├── lib/
│   │   ├── supabase.ts           # Inisialisasi Supabase client (Publishable Key)
│   │   ├── dashboardData.ts      # CRUD profil pengguna, role, dan pemanggilan admin_delete_user
│   │   ├── matchmakingData.ts    # Transaksi lobby, jadwal slot, dan pay_lobby_share_fixed
│   │   ├── paymentsReports.ts    # Layanan pelaporan finansial dan akuntansi
│   │   └── storage.ts            # Unggah avatar ke bucket storage Supabase
│   └── main.tsx
├── db/                           # Skema basis data formal (PostgreSQL DDL & Policies)
│   ├── schema.sql                # DDL tabel, tipe enum, foreign key, index
│   ├── functions.sql             # Stored procedures & RPC functions (SECURITY DEFINER)
│   ├── policies.sql              # Kebijakan Row Level Security (RLS) lengkap
│   ├── triggers.sql              # Database triggers otomasi
│   └── seed.sql                  # Data awal master mata kuliah
├── tests/                        # Skrip dan dokumentasi pengujian
│   ├── security-audit.ts         # Skrip otomatis uji fungsional, RLS, dan RPC
│   ├── performance-benchmark.ts  # Skrip benchmark latensi kueri baseline vs RLS vs AES-GCM
│   └── README.md                 # Matriks pengujian fungsional dan keamanan
├── docs/                         # Dokumen resmi projek
│   ├── ANALISIS_KINERJA_DAN_PENGUJIAN.md # Laporan pengujian dan analisis performa (Bab 5 & Lampiran B)
│   ├── 2026 - Ketentuan Presentasi Akhir PBL.pdf # Panduan resmi dosen pengampu
│   └── README.md
├── supabase/                     # Konfigurasi Supabase lokal dan Edge Functions
│   ├── functions/crypto-data/    # Modul enkripsi simetris AES-256-GCM
│   └── migrations/
├── .env.example                  # Template env aman (tanpa rahasia)
├── .gitignore                    # Pengecualian .env*, node_modules, dist, IDE
├── package.json
└── README.md                     # Dokumentasi formal repositori
```

---

## 5. Akun Demo untuk Testing & Presentasi
| Role | Email | Password / Login | Hak Akses Utama |
|---|---|---|---|
| **Admin** | `admin1@gmail.com` | Google OAuth / Email | Akses Admin Dashboard, approval tutor, hapus akun atomik, audit laporan finansial |
| **Tutor 1** | `tutor1@gmail.com` | Google OAuth / Email | Mata kuliah: Pemrograman (Approved), buat slot jadwal, dashboard bagi hasil |
| **Tutor 2** | `tutor2@gmail.com` | Google OAuth / Email | Mata kuliah: Biologi Umum (Approved) |
| **Tutor 3** | `tutor3@gmail.com` | Google OAuth / Email | Mata kuliah: Fisika Dasar (Approved) |
| **Siswa 1** | `siswa1@gmail.com` | Google OAuth / Email | Akses katalog matkul, inisiasi lobby baru, join lobby, bayar bimbingan |
| **Siswa 2** | `siswa2@gmail.com` | Google OAuth / Email | Akses katalog matkul, join lobby, simulasi split-bill |
| **Siswa 3** | `siswa3@gmail.com` | Google OAuth / Email | Akses katalog matkul, join lobby, simulasi split-bill |

---

## 6. Perintah Operasional Utama (CLI Commands)

```bash
# Instalasi dependensi
npm install

# Menjalankan server pengembangan (default: http://localhost:5173/)
npm run dev

# Kompilasi build produksi (dist/)
npm run build

# Menjalankan pengujian keamanan otomatis (RLS, fungsi RPC, katalog publik)
npm test
# atau
npx tsx tests/security-audit.ts

# Menjalankan benchmark analisis performa & latensi keamanan
npm run benchmark
# atau
npx tsx tests/performance-benchmark.ts
```

---

## 7. Anggota Kelompok & Pembagian Tanggung Jawab
1. **Aaliyah Nofarizki (M0403241011):** Implementasi Accounting dan Auditability (Pelacakan riwayat partisipasi lobby, siklus pembayaran, dan pelaporan keuangan).
2. **Raihan Fikri Ramadhan (M0403241036):** Pengujian Sistem, Analisis Kinerja Sebelum/Sesudah Keamanan, dan Manajemen Repositori GitHub (`README.md`, `.gitignore`, `.env.example`, rilis tag `v1.0-final`).
3. **Melandri Rasya Arindhi (M0403241084):** Modul Kriptografi dan Key Management (Edge Function AES-256-GCM, environment secrets isolation, cipher suite TLS 1.3).
4. **Muhammad Irfan Daniswara (M0403241091):** Implementasi Authentication (Google OAuth 2.0 / OIDC, JWT Bearer Token, Bcrypt password hashing).
5. **Nailah Adianti Hermawan (M0403241164):** Implementasi Authorization & Kontrol Akses (Penegakan Row Level Security / RLS di 11 tabel PostgreSQL, stored procedure `SECURITY DEFINER`).

---

## 8. Catatan Penting untuk AI Coding Assistant / Platform Lain
- **Prinsip Zero Leaks:** Jangan pernah meng-hardcode private keys, service role keys, password, atau credential asli ke dalam kode repositori. Gunakan environment variables dari `.env.local` (didukung oleh `.env.example`).
- **PostgREST Silent Delete Pattern:** Kueri `.delete()` yang melanggar atau tidak memiliki policy RLS yang sesuai akan mengembalikan `error: null` dengan 0 baris terhapus. Gunakan fungsi `SECURITY DEFINER` (seperti `admin_delete_user`) untuk operasi data multi-tabel sensitif.
- **Storage Bucket RLS:** Bucket Supabase Storage (`avatars`) membutuhkan policy eksplisit pada tabel internal `storage.objects` untuk hak `INSERT`, `UPDATE`, dan `DELETE` bagi role `authenticated`.
- **Integritas Skema:** Seluruh foreign key tabel turunan ke `public.profiles(id)` menggunakan referensial `RESTRICT`. Pastikan data turunan (`student_profiles`, `admin_profiles`, `tutor_profiles`, `payments`, `members`) dibersihkan terlebih dahulu sebelum menghapus entitas induk.
