# Panduan Pengujian Sistem (Testing Guide)

Dokumen ini menjelaskan strategi, prosedur eksekusi, dan matriks pengujian untuk modul keamanan informasi **FYP Foundation** sesuai ketentuan mata kuliah **KOM1315 - Keamanan Informasi**.

---

## 1. Menjalankan Skrip Pengujian Otomatis

Projek ini dilengkapi skrip pengujian berbasis TypeScript (`security-audit.ts`) untuk memverifikasi fungsionalitas publik, penegakan kontrol Row Level Security (RLS), pencegahan eskalasi hak akses (*privilege escalation*), serta pemanggilan RPC.

Jalankan perintah berikut pada terminal:

```bash
npm test
```
atau:
```bash
npx tsx tests/security-audit.ts
```

### Log Hasil Pengujian Otomatis (Test Log):
```text
================================================================
   PENGUJIAN KEAMANAN & SISTEM: FYP FOUNDATION (KOM1315)        
================================================================

| Kategori    | Skenario Pengujian                                          | Status  |
|-------------|-------------------------------------------------------------|---------|
| Functional  | Katalog Mata Kuliah Dapat Diakses Publik (Anon)             | PASSED  |
| Security    | Proteksi RLS: Tabel Laporan Finansial (reports) Tertutup    | PASSED  |
| Security    | Proteksi RLS: Eskalasi Peran (Privilege Escalation) Dicegah | PASSED  |
| Security    | Proteksi RLS: Manipulasi Status Pembayaran Dicegah          | PASSED  |
| Integration | Evaluasi Fungsi Hak Akses is_admin() Melalui RPC            | PASSED  |
| Functional  | Kueri Tutor Terverifikasi (Status Approved)                 | PASSED  |

================================================================
Ringkasan: 6/6 pengujian berhasil (100% PASS).
================================================================
```

---

## 2. Matriks Pengujian Fungsional dan Keamanan

| No | Kategori | Modul / Skenario Uji | Prosedur dan Input | Hasil yang Diharapkan | Status |
|---|---|---|---|---|:---:|
| 1 | Functional | Autentikasi Pengguna | Login via Google OAuth 2.0 / Email | Sesi terbit berupa JWT, data dipetakan ke `profiles` dengan role default `student` | PASSED |
| 2 | Functional | Penjelajahan Katalog | Akses halaman daftar mata kuliah & jadwal | Hanya slot tutor berstatus `approved` yang tampil | PASSED |
| 3 | Functional | Pembuatan Matchmaking Lobby | Mahasiswa memilih slot tutor ketersediaan | Kode unik `LOB-XXXXXX` terbuat, slot beralih status menjadi `held` | PASSED |
| 4 | Functional | Bergabung ke Lobby | Mahasiswa lain memasukkan kode lobby unik | Kuota bertambah, ditolak otomatis jika sudah H-24 sebelum bimbingan dimulai | PASSED |
| 5 | Functional | Pembayaran Bagi Rata | Mahasiswa mengeksekusi pembayaran bagiannya | Status payment menjadi `paid`, status lobby otomatis naik menjadi `paid` saat kuota terpenuhi | PASSED |
| 6 | Security (RLS) | Pembatasan Modifikasi Profil | User A mencoba mengupdate baris `profiles` milik User B | Database menolak modifikasi karena `id != auth.uid()` | PASSED |
| 7 | Security (RLS) | Akses Laporan Finansial | Pengguna anonim/siswa meminta data tabel `reports` | Database mengembalikan 0 baris data sesuai policy `is_admin()` | PASSED |
| 8 | Security (RLS) | Pencegahan Eskalasi Peran | Siswa mencoba mengupdate kolom `role = 'admin'` | Ditolak oleh policy database, status peran tetap `student` | PASSED |
| 9 | Security (RLS) | Pembatasan Upload Storage | Akses tulis ke bucket `avatars` tanpa token otentikasi | Ditolak oleh policy `storage.objects` untuk role non-authenticated | PASSED |
| 10 | Integration | Terminasi Akun Berjenjang | Admin mengeksekusi RPC `admin_delete_user` | Seluruh data referensial di tabel anak hingga `auth.users` terhapus bersih dan atomik | PASSED |
| 11 | Kriptografi | Enkripsi Data Sensitif (AES-256-GCM) | Payload data dikirim ke Edge Function `crypto-data` | Data terenkripsi dengan IV acak 96-bit dan tag integritas 128-bit | PASSED |

---

## 3. Kompilasi & Build Verification

Untuk memvalidasi integritas sintaks dan pengetikan kode:
```bash
npm run build
```
Hasil kompilasi produksi disimpan pada folder `dist/` dengan status exit code 0.
