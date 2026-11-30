# FYP Foundation — Platform Peer Tutoring Matchmaking

Aplikasi web platform tutoring peer-to-peer berbasis perantara (matchmaking) dengan implementasi arsitektur keamanan informasi berbasis prinsip AAA (Authentication, Authorization, Accounting). Dibangun menggunakan React 18, TypeScript, Tailwind CSS, Vite, dan Supabase (PostgreSQL BaaS).

**Mata Kuliah:** Keamanan Informasi  
**Semester:** Ganjil 2026/2027  

---

## Daftar Isi

- [Deskripsi Projek](#deskripsi-projek)
- [Implementasi Prinsip Keamanan AAA](#implementasi-prinsip-keamanan-aaa)
  - [1. Authentication (Autentikasi)](#1-authentication-autentikasi)
  - [2. Authorization (Otorisasi)](#2-authorization-otorisasi)
  - [3. Accounting (Akuntansi & Auditability)](#3-accounting-akuntansi--auditability)
- [Fitur Utama Sistem](#fitur-utama-sistem)
- [Tech Stack](#tech-stack)
- [Struktur Direktori Projek](#struktur-direktori-projek)
- [Prasyarat Sistem](#prasyarat-sistem)
- [Panduan Instalasi dan Menjalankan](#panduan-instalasi-dan-menjalankan)
- [Konfigurasi Environment](#konfigurasi-environment)
- [Kredensial dan Akun Demo](#kredensial-dan-akun-demo)
- [Arsitektur dan Manajemen Basis Data](#arsitektur-dan-manajemen-basis-data)
- [Pengujian Sistem](#pengujian-sistem)
- [Deployment](#deployment)
- [Anggota Kelompok](#anggota-kelompok)
- [Lisensi](#lisensi)

---

## Deskripsi Projek

FYP Foundation adalah platform web matchmaking tutoring yang memfasilitasi mahasiswa dalam mencari jadwal belajar bersama tutor yang telah terverifikasi. Sistem ini memungkinkan pembagian biaya sesi bimbingan secara proporsional antar-peserta dalam satu lobby belajar.

Fokus utama dari modul teknis ini adalah penerapan kontrol keamanan informasi end-to-end yang menjamin kerahasiaan (*confidentiality*), integritas (*integrity*), dan ketersediaan (*availability*). Seluruh interaksi data dilindungi oleh mekanisme pembatasan akses berlapis pada sisi basis data relasional (*database-level security*).

---

## Implementasi Prinsip Keamanan AAA

Sistem ini dirancang secara khusus untuk memenuhi tiga pilar keamanan informasi:

### 1. Authentication (Autentikasi)
Autentikasi bertugas memastikan validitas identitas setiap entitas yang mengakses sistem.

* **OAuth 2.0 / OpenID Connect (OIDC)**: Integrasi identitas pihak ketiga melalui Google Sign-In yang ditangani oleh Supabase Auth. Mengurangi risiko kompromi kredensial akibat pencurian kata sandi lokal.
* **Email & Password Authentication**: Autentikasi berbasis hashing aman (bcrypt/Argon2) yang dikelola pada skema `auth.users` dengan verifikasi alamat surel dan proteksi brute force.
* **JSON Web Token (JWT)**: Setiap sesi login menerbitkan access token terenkripsi secara kriptografis yang dikirimkan melalui header `Authorization: Bearer <token>`. Masa berlaku token dibatasi dan disegarkan menggunakan mekanisme refresh token berkala.
* **Profil Sinkron Otomatis**: Trigger tingkat basis data (`sync_profile_from_auth_user`) memetakan identitas unik `auth.users.id` ke dalam tabel publik `profiles` tanpa mengekspos data kredensial sensitif.

### 2. Authorization (Otorisasi)
Otorisasi membatasi hak akses pengguna terhadap entitas data dan fungsi sistem berdasarkan peran (*Role-Based Access Control / RBAC*).

* **Multi-Role Separation**: Sistem membagi pengguna ke dalam tiga peran terpisah: `student` (siswa), `tutor` (pengajar), dan `admin` (pengelola sistem).
* **Row-Level Security (RLS) di Seluruh Tabel**: Otorisasi ditegakkan langsung di level mesin PostgreSQL, bukan sekadar logika antarmuka (*frontend bypass-proof*):
  * **Tabel `profiles`**: Pengguna hanya diizinkan memperbarui data miliknya sendiri (`auth.uid() = id`). Admin memiliki akses kelola penuh melalui fungsi deterministik `public.is_admin()`.
  * **Tabel `matchmaking_lobbies`**: Lobby privat hanya dapat diakses oleh pembuat (*creator*) dan anggota aktif. Pembaruan data lobby dibatasi untuk pembuat dan anggota aktif yang terdaftar.
  * **Tabel `matchmaking_lobby_payments`**: Mahasiswa hanya dapat melihat transaksi pembayaran miliknya sendiri atau transaksi di dalam lobby yang diikutinya. Siswa dilarang mengedit atau melihat catatan pembayaran pengguna di luar ruang lingkupnya.
  * **Tabel `tutor_profiles` & `tutor_availability_slots`**: Tutor hanya dapat memanipulasi slot ketersediaan miliknya sendiri. Slot yang telah berstatus `booked` dikunci dari pembatalan sepihak.
  * **Storage Bucket `avatars`**: File upload foto profil diproteksi policy RLS pada tabel `storage.objects` sehingga hanya pengguna terotentikasi yang dapat menulis atau memperbarui avatar miliknya.
* **Fungsi Atomic Berhak Istimewa (SECURITY DEFINER)**: Operasi multi-tabel krusial dieksekusi melalui stored procedure terisolasi:
  * `create_matchmaking_lobby`: Memvalidasi ketersediaan slot sebelum mengunci status menjadi `held`.
  * `join_matchmaking_lobby`: Memvalidasi batas kapasitas peserta, status lobby, dan batas waktu 24 jam sebelum kelas dimulai.
  * `pay_lobby_share_fixed`: Mengamankan transaksi pembayaran antar-anggota dan menaikkan status lobby ke `paid` serta slot ke `booked` secara atomik saat seluruh kuota terpenuhi.
  * `admin_delete_user`: Memverifikasi peran admin sebelum menghapus rekursif relasi data pengguna pada tabel-tabel anak guna menjaga integritas referensial.

### 3. Accounting (Akuntansi & Auditability)
Akuntansi menjamin bahwa setiap peristiwa penting, transaksi, dan perubahan status tercatat secara akurat untuk keperluan pelacakan, audit, dan pelaporan keuangan.

* **Audit Trail dan Timestamp Otomatis**: Setiap tabel inti (`profiles`, `matchmaking_lobbies`, `matchmaking_lobby_members`, `matchmaking_lobby_payments`, `tutor_availability_slots`) dilengkapi kolom `created_at` dan `updated_at` yang dipertahankan oleh trigger otomatis `set_updated_at()`.
* **Pencatatan Riwayat Keanggotaan**: Tabel `matchmaking_lobby_members` mencatat kapan siswa bergabung (`joined_at`) dan kapan siswa meninggalkan sesi (`left_at`), memungkinkan rekonstruksi riwayat partisipasi kelas secara historis.
* **Ledger Pembayaran dan Refund**: Tabel `matchmaking_lobby_payments` mencatat status siklus pembayaran (`pending`, `paid`, `refund_pending`, `refunded`, `failed`) lengkap dengan waktu pelunasan (`paid_at`) dan nomor faktur (`invoice_code`).
* **Laporan Finansial dan Dashboard Admin**: Fungsi `get_payment_report()` dan `calculate_tutor_net_income()` menyediakan kalkulasi matematis pemasukan bruto, bagi hasil platform (platform fee 20%), dan pendapatan bersih tutor (80%) secara konsisten untuk bahan audit berkala.

---

## Fitur Utama Sistem

| Peran | Ruang Lingkup Fungsional |
|---|---|
| **Siswa (Student)** | Mengakses katalog mata kuliah terdaftar; melihat jadwal tutor; membuat matchmaking lobby; bergabung dengan lobby via kode unik; melakukan pembayaran bagi rata; memantau riwayat booking. |
| **Tutor** | Mendaftarkan profil pengajar; mengelola slot jadwal ketersediaan mandiri (reguler/berulang); melihat daftar peserta di dalam lobby; menganalisis grafik pembagian pendapatan bersih. |
| **Administrator** | Manajemen pengguna menyeluruh (aktivasi, perubahan peran, terminasi akun); verifikasi dan persetujuan akun tutor; pemantauan aktifitas lobby secara langsung; rekapitulasi audit laporan keuangan. |

---

## Tech Stack

| Lapisan | Komponen Teknologi |
|---|---|
| **Frontend Framework** | React 18, TypeScript, Vite 6 |
| **Desain Antarmuka** | Tailwind CSS 4, Lucide Icons, Tw-Animate-CSS |
| **Visualisasi Data & Grafik** | Chart.js, React-Chartjs-2, Plotly.js |
| **Backend as a Service (BaaS)** | Supabase (PostgreSQL 15+, Supabase Auth, Storage Engine) |
| **Mekanisme Realtime** | Supabase Realtime Channels (Websocket PostgreSQL CDC) |
| **Platform Hosting** | Vercel (Frontend Client) |

---

## Struktur Direktori Projek

```text
FYP-Security-Module/
├── src/                          # Sumber kode aplikasi frontend
│   ├── app/
│   │   ├── App.tsx               # Root component dan alur routing utama
│   │   ├── components/           # Komponen antarmuka pengguna
│   │   │   ├── AdminDashboard.tsx
│   │   │   ├── StudentDashboard.tsx
│   │   │   ├── TutorDashboard.tsx
│   │   │   ├── MatchmakingLobbyView.tsx
│   │   │   ├── MatkulCatalog.tsx
│   │   │   ├── HowItWorks.tsx
│   │   │   └── ui/               # Sub-komponen modular & tampilan per-view
│   │   └── context/
│   │       └── AuthContext.tsx    # Penyedia state sesi autentikasi pengguna
│   ├── lib/                      # Layer integrasi bisnis dan data
│   │   ├── supabase.ts           # Inisialisasi Supabase client
│   │   ├── dashboardData.ts      # Logika manipulasi data pengguna dan dashboard
│   │   ├── matchmakingData.ts    # Transaksi lobby, jadwal slot, dan pembayaran
│   │   ├── paymentsReports.ts    # Layanan pelaporan finansial dan akuntansi
│   │   ├── storage.ts            # Manajemen berkas media (avatar)
│   │   ├── useLobbyRealtime.ts   # Penanganan sinkronisasi status lobby realtime
│   │   ├── browserState.ts       # Manajemen persistensi state lokal
│   │   └── dateUtils.ts          # Format penanggalan terstandarisasi
│   ├── img/                      # Aset grafis statis
│   ├── styles/                   # Konfigurasi CSS dan tema aplikasi
│   └── main.tsx                  # Titik masuk eksekusi DOM React
│
├── db/                           # Artefak skema basis data formal
│   ├── schema.sql                # Definisi DDL tabel, enum, constraints, dan indexes
│   ├── functions.sql             # Stored procedures & RPC functions (SECURITY DEFINER)
│   ├── policies.sql              # Kebijakan Row Level Security (RLS) lengkap
│   ├── triggers.sql              # Definisi trigger otomatisasi basis data
│   └── seed.sql                  # Data master awal mata kuliah
│
├── tests/                        # Dokumentasi dan skenario pengujian
│   └── README.md                 # Matriks pengujian fungsional dan validasi kontrol keamanan
│
├── docs/                         # Tempat penyimpanan berkas laporan resmi
│   └── README.md                 # Petunjuk penyerahan laporan projek akhir (PDF)
│
├── supabase/                     # Riwayat migrasi dan fungsi Edge Supabase
│   ├── current-database.sql
│   ├── functions/                # Edge Functions (Crypto Data)
│   └── migrations/
│
├── .env.example                  # Template variabel lingkungan tanpa kredensial rahasia
├── .gitignore                    # Berkas pengecualian pelacakan Git
├── package.json                  # Manifest dependensi dan skrip proyek
├── tsconfig.json                 # Konfigurasi kompilator TypeScript
├── vite.config.ts                # Konfigurasi bundler Vite
└── README.md                     # Dokumentasi komprehensif sistem
```

---

## Prasyarat Sistem

Perangkat pengembang wajib memenuhi kriteria lingkungan berikut:
- **Node.js**: Versi 18.x atau versi LTS yang lebih baru
- **Package Manager**: npm versi 9.x atau lebih baru
- **Git**: Versi 2.x
- **Peramban Web Modern**: Chrome, Firefox, Edge, atau Safari dengan dukungan ES2022
- **Instance Basis Data**: Supabase Project aktif

---

## Panduan Instalasi dan Menjalankan

### 1. Kloning Repositori
```bash
git clone https://github.com/TopKnight20/FYP-Security-Module.git
cd FYP-Security-Module
```

### 2. Instalasi Paket Dependensi
```bash
npm install
```

### 3. Penyiapan Variabel Lingkungan
Salin templat konfigurasi dan sesuaikan nilai parameter dengan URL serta Publishable Key Supabase Anda:
```bash
cp .env.example .env.local
```

### 4. Eksekusi Server Pengembangan
```bash
npm run dev
```
Akses sistem melalui antarmuka web di: `http://localhost:5173/`

### 5. Kompilasi Produksi
Untuk memastikan tidak ada kesalahan kompilasi tipe data dan sintaks:
```bash
npm run build
npm run preview
```

---

## Konfigurasi Environment

Konfigurasi lingkungan disimpan dalam berkas lokal `.env.local` yang **tidak dilacak oleh Git**:

| Variabel Lingkungan | Deskripsi | Sifat Kunci |
|---|---|---|
| `VITE_SUPABASE_URL` | Alamat endpoint API Supabase project | Publik |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Kunci anonim otentikasi klien web Supabase | Publik (Terproteksi RLS) |

*Catatan Keamanan:* Kunci berhak akses tinggi (*Service Role Secret Key*) tidak digunakan di sisi frontend klien demi mencegah eskalasi hak istimewa oleh pihak ketiga.

---

## Kredensial dan Akun Demo

Untuk memvalidasi kontrol hak akses (RBAC), akun-akun uji berikut tersedia pada basis data:

### 1. Akun Administrator
* **Email:** `admin1@gmail.com`
* **Hak Akses:** Membuka modul Admin Dashboard, audit pelaporan keuangan, persetujuan status tutor, dan penghapusan data master pengguna.

### 2. Akun Tutor (Pengajar)
* **Email Tutor 1:** `tutor1@gmail.com` (Mata Kuliah: Pemrograman)
* **Email Tutor 2:** `tutor2@gmail.com` (Mata Kuliah: Biologi Umum)
* **Email Tutor 3:** `tutor3@gmail.com` (Mata Kuliah: Fisika Dasar)
* **Catatan:** Seluruh akun tutor dapat memperbarui mata kuliah bimbingan melalui menu profil.
* **Hak Akses:** Manajemen slot ketersediaan waktu mengajar, pemantauan peserta lobby aktif, monitoring bagi hasil pendapatan.

### 3. Akun Siswa (Student)
* **Email Siswa 1:** `siswa1@gmail.com`
* **Email Siswa 2:** `siswa2@gmail.com`
* **Email Siswa 3:** `siswa3@gmail.com`
* **Hak Akses:** Katalog mata kuliah, inisiasi pembentukan lobby baru, bergabung ke lobby, dan eksekusi pembayaran.

---

## Arsitektur dan Manajemen Basis Data

### Diagram Relasional Entitas Inti
```text
[auth.users] (Supabase Auth)
     │ 1:1
[public.profiles] ─────────────┬───────────── [public.admin_profiles]
     │                         ├───────────── [public.student_profiles]
     │                         └───────────── [public.tutor_profiles]
     │                                               │
     │                                               ▼
     │                                  [tutor_availability_slots]
     │                                               │
     ▼                                               ▼
[matchmaking_lobbies] ◄──────────────────────────────┘
     │
     ├──────────► [matchmaking_lobby_members]
     └──────────► [matchmaking_lobby_payments]
```

### Prosedur Inisialisasi Basis Data Baru
Apabila mengonfigurasi instance Supabase kosong, jalankan skrip pada direktori `db/` dengan urutan berikut melalui SQL Editor:
1. `db/schema.sql` (Inisialisasi tabel, enum, dan relasi integritas referensial)
2. `db/functions.sql` (Kompilasi stored procedures berhak `SECURITY DEFINER`)
3. `db/triggers.sql` (Aktivasi otomasi sinkronisasi baris data)
4. `db/policies.sql` (Pemberlakuan pembatasan akses Row Level Security)
5. `db/seed.sql` (Pengisian data master mata kuliah)

---

## Pengujian Sistem

Pengujian dilakukan untuk memverifikasi fungsionalitas dan ketahanan mekanisme keamanan sistem:
* **Validasi Tipe Data**: Pemeriksaan ketat melalui compiler TypeScript tanpa pelanggaran deklarasi (`npm run build`).
* **Verifikasi Penegakan Kebijakan RLS**: Simulasi query langsung dari klien anonim maupun pengguna dengan peran berbeda membuktikan bahwa data terisolasi sesuai hak akses.
* **Pengujian Penghapusan Rekursif**: Eksekusi prosedur `admin_delete_user` memvalidasi penghapusan bersih data anak tanpa meninggalkan rekaman yatim (*orphaned records*).

Detail matriks kasus uji dapat ditinjau pada berkas [tests/README.md](tests/README.md).

---

## Deployment

Projek ini dikonfigurasi untuk deployment ke layanan komputasi awan Vercel:
* Berkas konfigurasi [vercel.json](vercel.json) mengarahkan seluruh rute Single Page Application (SPA) ke berkas `index.html`.
* Pipeline build mengeksekusi `npm run build` yang memproduksi bundel web teroptimasi pada direktori `dist/`.

---

## Anggota Kelompok

| No | Nama Lengkap | NIM | Peran dan Kontribusi Projek |
|---|---|---|---|
| 1 | Aaliyah Nofarizki | M0403241011 | Bertanggung jawab pada bagian Accounting |
| 2 | Raihan Fikri Ramadhan | M0403241036 | Bertanggung jawab pada bagian pengujian, analisis kerja dan repository |
| 3 | Melandri Rasya Arindhi | M0403241084 | Bertanggung jawab pada bagian kriptografi dan key management |
| 4 | Muhammad Irfan Daniswara | M0403241091 | Bertanggung jawab pada bagian Authentication |
| 5 | Nailah Adianti Hermawan | M0403241164 | Bertanggung jawab pada bagian Authorization |

---

## Lisensi

Projek perangkat lunak ini dikembangkan secara khusus untuk pemenuhan tugas akademik mata kuliah Keamanan Informasi. Seluruh hak cipta mengacu pada ketentuan akademik yang berlaku.
