# FYP Foundation — Platform Peer Tutoring Matchmaking

Aplikasi web platform tutoring peer-to-peer berbasis perantara (matchmaking) dengan implementasi arsitektur keamanan informasi berbasis prinsip AAA (Authentication, Authorization, Accounting) dan modul kriptografi data sensitif. Dibangun menggunakan React 18, TypeScript, Tailwind CSS, Vite, dan Supabase (PostgreSQL BaaS).

**Mata Kuliah:** KOM1315 – Keamanan Informasi  
**Semester:** Genap 2026/2027  
**Dosen Pengampu:** Dr. Shelvie Nidya Neyman, S.Kom, M.Si  
**Repositori GitHub:** https://github.com/TopKnight20/FYP-Security-Module  
**Berkas Laporan Akhir:** [docs/](docs/)  

---

## Daftar Isi

- [Deskripsi Projek](#deskripsi-projek)
- [Implementasi Prinsip Keamanan AAA dan Kriptografi](#implementasi-prinsip-keamanan-aaa-dan-kriptografi)
  - [1. Authentication (Autentikasi)](#1-authentication-autentikasi)
  - [2. Authorization (Otorisasi)](#2-authorization-otorisasi)
  - [3. Accounting (Akuntansi & Auditability)](#3-accounting-akuntansi--auditability)
  - [4. Kriptografi & Key Management (Data at Rest & Data in Transit)](#4-kriptografi--key-management-data-at-rest--data-in-transit)
- [Fitur Utama Sistem](#fitur-utama-sistem)
- [Diagram Arsitektur Sistem](#diagram-arsitektur-sistem)
- [Tech Stack](#tech-stack)
- [Struktur Direktori Projek](#struktur-direktori-projek)
- [Prasyarat Sistem](#prasyarat-sistem)
- [Panduan Instalasi dan Menjalankan](#panduan-instalasi-dan-menjalankan)
- [Konfigurasi Environment](#konfigurasi-environment)
- [Kredensial dan Akun Demo](#kredensial-dan-akun-demo)
- [Panduan Pengujian Sistem](#panduan-pengujian-sistem)
- [Panduan Live Demo](#panduan-live-demo)
- [Deployment](#deployment)
- [Anggota Kelompok dan Kontribusi](#anggota-kelompok-dan-kontribusi)
- [Lisensi](#lisensi)

---

## Deskripsi Projek

FYP Foundation adalah platform web matchmaking tutoring yang memfasilitasi mahasiswa dalam mencari jadwal bimbingan belajar bersama tutor sebaya yang terverifikasi. Sistem ini memungkinkan pembagian biaya sesi bimbingan secara proporsional antar-peserta dalam satu lobby belajar.

Fokus utama dari pengembangan sistem ini adalah pemenuhan spesifikasi teknis mata kuliah Keamanan Informasi melalui penerapan kontrol keamanan berlapis yang menjamin prinsip CIA (*Confidentiality, Integrity, Availability*) dan kerangka kerja AAA (*Authentication, Authorization, Accounting*). Seluruh manipulasi data sensitif diproteksi secara deterministik pada tingkat mesin basis data (*database-level security*).

---

## Implementasi Prinsip Keamanan AAA dan Kriptografi

### 1. Authentication (Autentikasi)
Autentikasi bertugas menjamin validitas identitas setiap pengguna yang mengakses sistem.

* **OAuth 2.0 / OpenID Connect (Google Sign-In)**: Integrasi identitas pihak ketiga yang terkelola via Supabase Auth untuk meminimalkan risiko penyimpanan kata sandi plaintext pada server lokal.
* **Email & Password Authentication**: Autentikasi dengan penyimpanan password ter-hash secara aman menggunakan algoritma bcrypt/Argon2 dengan cryptographic salt unik pada skema `auth.users`.
* **JSON Web Token (JWT)**: Setiap sesi login menerbitkan access token bertanda tangan kriptografis (HMAC-SHA256 / RS256) dengan masa aktif terbatas serta refresh token untuk rotasi sesi berkala.
* **Sinkronisasi Profil Database**: Trigger otomatis `sync_profile_from_auth_user` memetakan pengidentifikasi unik `auth.users.id` ke dalam tabel `public.profiles` tanpa membocorkan kredensial rahasia.

### 2. Authorization (Otorisasi)
Otorisasi membatasi hak akses entitas terhadap data dan aksi berdasarkan prinsip *Least Privilege* dan *Role-Based Access Control* (RBAC).

* **Multi-Role Separation**: Pengguna diklasifikasikan ke dalam tiga peran: `student` (siswa), `tutor` (pengajar), dan `admin` (administrator).
* **Row-Level Security (RLS) di Seluruh Tabel**: Otorisasi ditegakkan langsung oleh PostgreSQL engine sehingga tidak dapat ditembus meskipun kode frontend dimanipulasi:
  * **Tabel `profiles`**: Pengguna hanya dapat memperbarui data miliknya sendiri (`auth.uid() = id`). Admin memiliki akses kelola penuh melalui fungsi `public.is_admin()`.
  * **Tabel `matchmaking_lobbies`**: Lobby privat hanya dapat diakses oleh pembuat (*creator*) dan anggota aktif. Pembaruan data dibatasi untuk pihak berkepentingan.
  * **Tabel `matchmaking_lobby_payments`**: Mahasiswa hanya diizinkan melihat transaksi pembayaran miliknya sendiri atau di dalam lobby yang diikutinya.
  * **Tabel `tutor_profiles` & `tutor_availability_slots`**: Tutor hanya dapat mengelola slot miliknya sendiri. Slot berstatus `booked` dikunci dari pembatalan sepihak.
  * **Storage Bucket `avatars`**: Berkas foto profil diproteksi policy pada `storage.objects` hanya untuk pengguna terotentikasi.
* **Stored Procedure Berhak Istimewa (SECURITY DEFINER)**: Operasi multi-tabel krusial dijalankan via fungsi terisolasi:
  * `create_matchmaking_lobby`: Memvalidasi ketersediaan slot sebelum mengubah status menjadi `held`.
  * `join_matchmaking_lobby`: Memvalidasi batas kapasitas peserta, status lobby, dan batas waktu 24 jam sebelum bimbingan dimulai.
  * `pay_lobby_share_fixed`: Mengamankan transaksi pembayaran bagi rata dan menaikkan status lobby ke `paid` serta slot ke `booked` saat kuota terpenuhi.
  * `admin_delete_user`: Memverifikasi peran admin sebelum menghapus rekursif relasi data pengguna hingga ke `auth.users`.

### 3. Accounting (Akuntansi & Auditability)
Akuntansi menjamin bahwa setiap transaksi, aktivitas, dan perubahan status tercatat secara akurat untuk kebutuhan pelacakan dan audit.

* **Audit Trail dan Timestamp Otomatis**: Setiap tabel utama (`profiles`, `matchmaking_lobbies`, `matchmaking_lobby_members`, `matchmaking_lobby_payments`, `tutor_availability_slots`) memiliki kolom `created_at` dan `updated_at` yang dikelola otomatis oleh trigger `set_updated_at()`.
* **Pencatatan Riwayat Keanggotaan**: Tabel `matchmaking_lobby_members` mencatat waktu siswa bergabung (`joined_at`) dan waktu keluar/dikeluarkan (`left_at`) untuk merekonstruksi riwayat kehadiran kelas.
* **Ledger Pembayaran dan Refund**: Tabel `matchmaking_lobby_payments` mencatat status siklus pembayaran (`pending`, `paid`, `refund_pending`, `refunded`, `failed`) lengkap dengan waktu pelunasan (`paid_at`) dan kode invoice (`invoice_code`).
* **Laporan Finansial dan Dashboard Admin**: Fungsi `get_payment_report()` dan `calculate_tutor_net_income()` menyediakan kalkulasi matematis pemasukan kotor, biaya platform (20%), dan bagi hasil bersih tutor (80%) secara konsisten untuk bahan audit.

### 4. Kriptografi & Key Management (Data at Rest & Data in Transit)
* **Data in Transit**: Seluruh komunikasi antara klien web, Supabase API, dan provider OAuth diamankan melalui protokol **HTTPS/TLS 1.3** dengan sertifikat SSL terenkripsi, mencegah serangan *Man-in-the-Middle* (MitM) dan *packet sniffing*.
* **Data at Rest**: Basis data PostgreSQL pada Supabase dienkripsi pada level media penyimpanan fisik (*disk encryption* AES-256).
* **Modul Edge Function Kriptografi (`crypto-data`)**: Modul fungsi serverless yang mengimplementasikan algoritma enkripsi simetris **AES-256-GCM** (Galois/Counter Mode) dengan initialization vector (IV) acak 96-bit dan authentication tag 128-bit untuk menjamin kerahasiaan sekaligus integritas data sensitif.
* **Key Management**: Kunci enkripsi (`CRYPTO_KEY`) disimpan pada environment variable terisolasi di sisi server Supabase Vault / Edge Functions Secret, tidak pernah di-hardcode ke dalam kode sumber repositori. Kunci frontend dibatasi hanya pada *Publishable Key* dengan hak akses terkontrol RLS.

---

## Fitur Utama Sistem

| Peran | Ruang Lingkup Fungsional |
|---|---|
| **Siswa (Student)** | Menjelajahi katalog mata kuliah; memeriksa slot ketersediaan tutor; membuat matchmaking lobby; bergabung via kode unik; simulasi pembayaran bagi rata; pemantauan riwayat booking. |
| **Tutor** | Mendaftarkan profil pengajar; mengelola slot jadwal bimbingan mandiri; memantau daftar anggota peserta; memeriksa grafik rekapitulasi bagi hasil pendapatan. |
| **Administrator** | Manajemen pengguna (aktivasi, perubahan peran, terminasi akun atomik); persetujuan status tutor; pemantauan aktifitas lobby secara langsung; rekapitulasi audit laporan keuangan. |

---

## Diagram Arsitektur Sistem

```text
                     +---------------------------------------+
                     |          Klien Web (Browser)          |
                     |       React 18 + Vite + Tailwind      |
                     +-------------------+-------------------+
                                         |
                       HTTPS / TLS 1.3   |   JWT Bearer Token
                                         v
                     +---------------------------------------+
                     |       Supabase Gateway / API          |
                     +---------+-------------------+---------+
                               |                   |
            PostgREST (RLS)    |                   |   Edge Functions
                               v                   v
                     +-------------------+   +---------------+
                     |  PostgreSQL 15+   |   |  crypto-data  |
                     |  - RLS Policies   |   |  AES-256-GCM  |
                     |  - SEC DEFINER    |   |  Key: Secrets |
                     |  - Audit Triggers |   +---------------+
                     +---------+---------+
                               |
              1:1 Auth Mapping |
                               v
                     +-------------------+
                     |    auth.users     |
                     | (Bcrypt / OAuth)  |
                     +-------------------+
```

---

## Tech Stack

| Lapisan | Komponen Teknologi |
|---|---|
| **Frontend Framework** | React 18, TypeScript, Vite 6 |
| **Desain Antarmuka** | Tailwind CSS 4, Lucide Icons, Tw-Animate-CSS |
| **Visualisasi Data & Grafik** | Chart.js, React-Chartjs-2, Plotly.js |
| **Backend as a Service (BaaS)** | Supabase (PostgreSQL 15+, Supabase Auth, Storage Engine) |
| **Modul Kriptografi** | Deno SubtleCrypto (AES-256-GCM, Bcrypt) |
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
├── tests/                        # Skrip dan dokumentasi pengujian
│   ├── security-audit.ts         # Skrip otomasi pengujian kontrol fungsional & RLS
│   └── README.md                 # Matriks pengujian fungsional dan keamanan
│
├── docs/                         # Tempat penyimpanan berkas laporan resmi
│   ├── README.md                 # Petunjuk penyerahan laporan projek akhir
│   └── 2026 - Ketentuan Presentasi Akhir PBL.pdf # Panduan resmi mata kuliah
│
├── supabase/                     # Riwayat migrasi dan fungsi Edge Supabase
│   ├── current-database.sql
│   ├── functions/                # Edge Functions (Crypto Data AES-256-GCM)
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

## Panduan Pengujian Sistem

Pengujian fungsionalitas dan ketahanan kontrol keamanan informasi dapat dijalankan secara otomatis dengan skrip uji:

```bash
npm test
```
atau:
```bash
npx tsx tests/security-audit.ts
```

Skrip ini akan memverifikasi 6 skenario kritis:
1. Akses pembacaan data katalog publik oleh pengguna anonim.
2. Penolakan akses pembacaan tabel laporan finansial oleh pengguna anonim (RLS).
3. Pencegahan modifikasi peran / eskalasi hak istimewa pengguna secara ilegal.
4. Pencegahan manipulasi status transaksi pembayaran oleh pihak tak berwenang.
5. Evaluasi hak akses fungsi `is_admin()` via Stored Procedure RPC.
6. Verifikasi filter tutor berstatus `approved` untuk publik.

Detail matriks kasus uji dapat ditinjau pada berkas [tests/README.md](tests/README.md).

---

## Panduan Live Demo

Sesuai ketentuan presentasi akhir (alokasi waktu demo 10 menit), aspek-aspek berikut telah disiapkan:

1. **Authentication**:
   - Tunjukkan proses registrasi dan login di antarmuka web.
   - Tunjukkan isi tabel `auth.users` di Supabase Dashboard untuk membuktikan bahwa password tersimpan dalam bentuk hash kriptografis (bcrypt), bukan plaintext.
2. **Authorization (RBAC)**:
   - Login sebagai Siswa: Tunjukkan tampilan katalog dan pembuatan lobby, serta ketidaktersediaan menu Admin Dashboard.
   - Login sebagai Tutor: Tunjukkan menu pembuatan slot jadwal dan dashboard pendapatan.
   - Login sebagai Admin: Tunjukkan menu kelola pengguna, approval tutor, dan rekapitulasi audit laporan keuangan.
   - Tunjukkan penegakan RLS pada tabel `profiles` dan `matchmaking_lobby_payments`.
3. **Accounting**:
   - Tunjukkan pencatatan otomatis `created_at` dan `updated_at` di database.
   - Tunjukkan perubahan status pembayaran dari `pending` ke `paid` di tabel `matchmaking_lobby_payments` serta pergeseran status lobby ke `paid`.
   - Tunjukkan menu Reports di Admin Dashboard untuk rekapitulasi keuangan.
4. **Data at Rest & Data in Transit**:
   - Tunjukkan protokol **HTTPS/TLS** aktif pada peramban web saat mengakses sistem.
   - Tunjukkan modul enkripsi AES-256-GCM pada folder `supabase/functions/crypto-data/`.
5. **Key Management**:
   - Tunjukkan berkas `.env.example` dan `.gitignore` untuk membuktikan bahwa private key dan kredensial rahasia tidak pernah di-hardcode ke repositori publik.

---

## Deployment

Projek ini dikonfigurasi untuk deployment ke layanan komputasi awan Vercel:
* Berkas konfigurasi [vercel.json](vercel.json) mengarahkan seluruh rute Single Page Application (SPA) ke berkas `index.html`.
* Pipeline build mengeksekusi `npm run build` yang memproduksi bundel web teroptimasi pada direktori `dist/`.

---

## Anggota Kelompok dan Kontribusi

| No | Nama Lengkap | NIM | Peran dan Kontribusi Projek |
|---|---|---|---|
| 1 | Aaliyah Nofarizki | M0403241011 | Bertanggung jawab pada bagian Accounting |
| 2 | Raihan Fikri Ramadhan | M0403241036 | Bertanggung jawab pada bagian pengujian, analisis kerja dan repository |
| 3 | Melandri Rasya Arindhi | M0403241084 | Bertanggung jawab pada bagian kriptografi dan key management |
| 4 | Muhammad Irfan Daniswara | M0403241091 | Bertanggung jawab pada bagian Authentication |
| 5 | Nailah Adianti Hermawan | M0403241164 | Bertanggung jawab pada bagian Authorization |

---

## Lisensi

Projek perangkat lunak ini dikembangkan secara khusus untuk pemenuhan tugas akademik mata kuliah KOM1315 - Keamanan Informasi. Seluruh hak cipta mengacu pada ketentuan akademik Institut Pertanian Bogor.
