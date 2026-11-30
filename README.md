# 🎓 FYP Foundation — Platform Tutoring Peer-to-Peer

> Aplikasi web platform tutoring peer-to-peer untuk mahasiswa, dibangun dengan React + Vite + Supabase.

<!-- TODO: Ganti dengan nama mata kuliah dan semester yang benar -->
**Mata Kuliah:** _[Nama Mata Kuliah]_ — Semester _[Ganjil/Genap 2026/2027]_

---

## 📋 Daftar Isi

- [Deskripsi Projek](#-deskripsi-projek)
- [Fitur Utama](#-fitur-utama)
- [Tech Stack](#-tech-stack)
- [Struktur Folder](#-struktur-folder)
- [Prasyarat](#-prasyarat)
- [Instalasi & Menjalankan](#-instalasi--menjalankan)
- [Konfigurasi Environment](#-konfigurasi-environment)
- [Akun Demo](#-akun-demo)
- [Database](#-database)
- [Deployment](#-deployment)
- [Anggota Kelompok](#-anggota-kelompok)
- [Lisensi](#-lisensi)

---

## 📖 Deskripsi Projek

**FYP Foundation** adalah platform tutoring berbasis web yang menghubungkan tutor dan siswa melalui sistem matchmaking lobby. Siswa dapat mencari jadwal tutor yang tersedia, membuat atau bergabung ke lobby kelas, dan melakukan pembayaran secara bagi rata. Admin dapat mengelola seluruh pengguna, mata kuliah, slot jadwal, dan laporan keuangan.

Aplikasi ini mengimplementasikan **keamanan berlapis** melalui:
- Autentikasi OAuth 2.0 (Google Sign-In) via Supabase Auth
- Row Level Security (RLS) pada seluruh tabel database
- SECURITY DEFINER functions untuk operasi sensitif
- Role-based access control (Student, Tutor, Admin)

---

## ✨ Fitur Utama

| Role | Fitur |
|------|-------|
| **Siswa** | Melihat katalog mata kuliah, jadwal tutor, membuat/bergabung lobby, pembayaran bagi rata, riwayat booking |
| **Tutor** | Mendaftar sebagai tutor, membuat jadwal ketersediaan (recurring), melihat anggota lobby, dashboard pendapatan |
| **Admin** | Manajemen pengguna (CRUD + hapus akun), kelola mata kuliah, approve tutor, laporan keuangan & grafik, monitor lobby |

### Alur Utama

1. **Login** → Google OAuth melalui Supabase Auth
2. **Tutor membuat jadwal** → Slot ketersediaan (waktu, lokasi, harga)
3. **Siswa membuat lobby** → Memilih slot, membuat lobby dengan kode unik
4. **Siswa lain bergabung** → Memasukkan kode lobby
5. **Pembayaran** → Semua anggota membayar bagiannya (harga / max peserta)
6. **Kelas aktif** → Status lobby berubah menjadi `paid` ketika semua lunas

---

## 🛠 Tech Stack

| Layer | Teknologi |
|-------|-----------|
| **Frontend** | React 18, TypeScript, Vite 6 |
| **Styling** | Tailwind CSS 4, Lucide Icons |
| **Backend (BaaS)** | Supabase (PostgreSQL, Auth, Storage, Realtime) |
| **Charts** | Chart.js, Plotly.js |
| **Auth Provider** | Google OAuth 2.0 via Supabase Auth |
| **Deployment** | Vercel |

---

## 📁 Struktur Folder

```
FYP-Security-Module/
├── src/                        # Source code aplikasi
│   ├── app/
│   │   ├── App.tsx             # Root component & routing
│   │   ├── components/         # Komponen UI utama
│   │   │   ├── AdminDashboard.tsx
│   │   │   ├── StudentDashboard.tsx
│   │   │   ├── TutorDashboard.tsx
│   │   │   ├── MatchmakingLobbyView.tsx
│   │   │   ├── MatkulCatalog.tsx
│   │   │   ├── HowItWorks.tsx
│   │   │   └── ui/             # Sub-komponen reusable
│   │   └── context/
│   │       └── AuthContext.tsx  # Context autentikasi global
│   ├── lib/                    # Business logic & data layer
│   │   ├── supabase.ts         # Supabase client init
│   │   ├── dashboardData.ts    # CRUD profil, user, subject
│   │   ├── matchmakingData.ts  # Lobby, slot, pembayaran
│   │   ├── paymentsReports.ts  # Laporan keuangan
│   │   ├── storage.ts          # Upload avatar ke Supabase Storage
│   │   ├── useLobbyRealtime.ts # Realtime subscription lobby
│   │   ├── browserState.ts     # Persistent state di localStorage
│   │   └── dateUtils.ts        # Utility format tanggal
│   ├── img/                    # Asset gambar statis
│   ├── styles/                 # CSS & Tailwind config
│   └── main.tsx                # Entry point
│
├── db/                         # Database schema & dokumentasi
│   ├── schema.sql              # DDL lengkap (tabel, enum, constraint)
│   ├── functions.sql           # Stored procedures & RPC functions
│   ├── policies.sql            # Row Level Security policies
│   ├── triggers.sql            # Database triggers
│   └── seed.sql                # Data awal (subjects)
│
├── tests/                      # Pengujian
│   └── README.md               # Panduan testing
│
├── docs/                       # Dokumentasi projek
│   └── README.md               # Daftar dokumen (taruh PDF laporan di sini)
│
├── supabase/                   # Supabase migrations (historis)
│   ├── current-database.sql
│   └── migrations/
│
├── .env.example                # Template environment variables
├── .gitignore
├── index.html                  # HTML entry
├── package.json
├── tsconfig.json
├── vite.config.ts
├── vercel.json                 # Konfigurasi deploy Vercel
└── README.md                   # ← File ini
```

---

## 📦 Prasyarat

Pastikan sudah terinstal di komputer Anda:

- **Node.js** ≥ 18.x — [Download](https://nodejs.org/)
- **npm** ≥ 9.x (otomatis terinstal bersama Node.js)
- **Git** — [Download](https://git-scm.com/)
- Akun **Supabase** (gratis) — [supabase.com](https://supabase.com/)
- Akun **Google Cloud Console** (untuk OAuth) — [console.cloud.google.com](https://console.cloud.google.com/)

---

## 🚀 Instalasi & Menjalankan

### 1. Clone Repository

```bash
git clone https://github.com/TopKnight20/FYP-Security-Module.git
cd FYP-Security-Module
```

### 2. Install Dependencies

```bash
npm install
```

### 3. Konfigurasi Environment

Salin file template dan isi dengan kredensial Supabase Anda:

```bash
cp .env.example .env.local
```

Edit `.env.local`:

```env
VITE_SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY_HERE
```

> **Catatan:** Nilai `VITE_SUPABASE_PUBLISHABLE_KEY` adalah _publishable key_ (aman untuk frontend). Jangan pernah menyimpan _service role key_ di repository.

### 4. Jalankan Development Server

```bash
npm run dev
```

Buka browser di **http://localhost:5173/**

### 5. Build untuk Production

```bash
npm run build
npm run preview    # Preview hasil build
```

---

## 🔐 Konfigurasi Environment

| Variable | Deskripsi | Contoh |
|----------|-----------|--------|
| `VITE_SUPABASE_URL` | URL project Supabase | `https://abcdefgh.supabase.co` |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Publishable/anon key Supabase | `sb_publishable_...` |

File `.env.local` sudah ditambahkan ke `.gitignore` sehingga **tidak akan ter-commit** ke repository.

---

## 👤 Akun Demo

Untuk mencoba aplikasi, gunakan akun-akun berikut yang sudah terdaftar di database:

### Admin
| Email | Login via |
|-------|-----------|
| `admin1@gmail.com` | Google OAuth / Email |

### Tutor
| Email | Mata Kuliah | Status |
|-------|-------------|--------|
| `tutor1@gmail.com` | Pemrograman Web | Approved |
| `tutor2@gmail.com` | Struktur Data & Algoritma | Approved |
| `tutor3@gmail.com` | Basis Data | Approved |

### Siswa
| Email |
|-------|
| `topknight20@gmail.com` |
| `kjuliuscalvin@gmail.com` |
| `raihan20fikri@apps.ipb.ac.id` |
| `deswita.dndr@gmail.com` |

> **Catatan:** Login menggunakan **Google OAuth**. Pastikan email di atas sudah ditambahkan sebagai Test User di Google Cloud Console OAuth consent screen, atau ubah status OAuth ke Production.

---

## 🗄 Database

### Arsitektur

Database menggunakan **PostgreSQL** (Supabase) dengan skema berikut:

```
profiles ──────┬──→ admin_profiles
               ├──→ student_profiles
               ├──→ tutor_profiles ──→ tutor_availability_slots
               ├──→ matchmaking_lobbies ──→ matchmaking_lobby_members
               │                        └─→ matchmaking_lobby_payments
               ├──→ reports
               └──→ study_materials
subjects ──────┬──→ tutor_profiles
               ├──→ tutor_availability_slots
               └──→ matchmaking_lobbies
```

### File Database

Semua file SQL ada di folder `db/`:

| File | Deskripsi |
|------|-----------|
| `schema.sql` | DDL: tabel, enum types, constraints, indexes |
| `functions.sql` | 32 stored procedures (SECURITY DEFINER) |
| `policies.sql` | Row Level Security policies per tabel |
| `triggers.sql` | Database triggers (auto-sync, updated_at) |
| `seed.sql` | Data awal mata kuliah |

### Setup Database Baru

Jika ingin membuat instance Supabase baru:

1. Buat project di [supabase.com](https://supabase.com/)
2. Buka **SQL Editor**
3. Jalankan file SQL sesuai urutan:
   ```
   db/schema.sql → db/functions.sql → db/triggers.sql → db/policies.sql → db/seed.sql
   ```
4. Aktifkan **Google OAuth** di Authentication → Providers
5. Buat bucket `avatars` di Storage (set sebagai public)

---

## 🌐 Deployment

Aplikasi di-deploy menggunakan **Vercel**:

```bash
npm run build
# Output di folder dist/
```

Konfigurasi Vercel sudah tersedia di `vercel.json` (SPA rewrite ke `index.html`).

---

## 👥 Anggota Kelompok

<!-- TODO: Lengkapi dengan data anggota kelompok -->

| No | Nama | NIM | Role / Kontribusi |
|----|------|-----|-------------------|
| 1 | _[Nama Lengkap]_ | _[NIM]_ | _[Kontribusi]_ |
| 2 | _[Nama Lengkap]_ | _[NIM]_ | _[Kontribusi]_ |
| 3 | _[Nama Lengkap]_ | _[NIM]_ | _[Kontribusi]_ |
| 4 | _[Nama Lengkap]_ | _[NIM]_ | _[Kontribusi]_ |
| 5 | _[Nama Lengkap]_ | _[NIM]_ | _[Kontribusi]_ |

---

## 📄 Lisensi

Projek ini dibuat untuk keperluan akademik.

---

<p align="center">
  <b>FYP Foundation</b> — Belajar Bersama, Raih Prestasi 🚀
</p>
