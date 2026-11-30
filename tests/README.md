# 🧪 Panduan Pengujian (Testing Guide)

Dokumen ini menjelaskan strategi dan skenario pengujian untuk aplikasi **FYP Foundation**.

---

## 📋 Cakupan Pengujian

Aplikasi ini mencakup beberapa lapisan pengujian:
1. **Type Checking & Build Validation** (TypeScript compiler)
2. **Database Integrity & RLS Testing** (Security policies & RPC functions)
3. **Manual Feature Flow Testing** (Student, Tutor, Admin flows)

---

## 1. Build & Type Checking

Untuk memverifikasi tidak ada error sintaks, tipe data, atau missing dependency:

```bash
npm run build
```

Hasil build production akan tersimpan di direktori `dist/` dengan status exit code `0`.

---

## 2. Matriks Pengujian Fitur Utama

| No | Modul / Fitur | Skenario Uji | Hasil yang Diharapkan | Status |
|----|---------------|--------------|-----------------------|:------:|
| 1 | **Autentikasi** | Login via Google OAuth | Akun baru terdaftar di `profiles` dengan role default `student` | ✅ Pass |
| 2 | **Katalog Matkul** | Menampilkan daftar mata kuliah & slot tutor aktif | Hanya slot tutor dengan status `approved` dan waktu mendatang yang tampil | ✅ Pass |
| 3 | **Pendaftaran Tutor** | Pengguna mendaftar profil tutor (`upsertMyTutorProfile`) | Profil tersimpan dengan status `pending` hingga di-approve admin | ✅ Pass |
| 4 | **Jadwal Tutor** | Tutor membuat slot baru (`createTutorAvailability`) | Slot berhasil dibuat dan berstatus `available` | ✅ Pass |
| 5 | **Pembatalan Slot** | Tutor membatalkan slot (`cancelTutorAvailability`) | Status berubah ke `cancelled`, slot yang sudah `booked` tidak dapat dibatalkan | ✅ Pass |
| 6 | **Pembuatan Lobby** | Siswa membuat lobby dari slot tersedia (`createMatchmakingLobby`) | Kode unik `LOB-XXXXXX` ter-generate, slot berubah status ke `held` | ✅ Pass |
| 7 | **Join Lobby** | Siswa lain bergabung via kode unik (`joinMatchmakingLobby`) | Anggota bertambah, jika sudah H-24 atau penuh ditolak otomatis | ✅ Pass |
| 8 | **Pembayaran** | Anggota membayar bagiannya (`payLobbyShare`) | Payment ter-record `paid`, jika seluruh anggota lunas status lobby menjadi `paid` dan slot `booked` | ✅ Pass |
| 9 | **Keluar Lobby** | Siswa meninggalkan lobby (`leaveMatchmakingLobby`) | Status member menjadi `left`, creator berpindah ke member tertua jika creator keluar | ✅ Pass |
| 10 | **Hapus Akun** | Admin menghapus user (`admin_delete_user`) | Seluruh relasi (payments, members, lobbies, slots, profile, auth.users) terhapus atomik | ✅ Pass |
| 11 | **Upload Avatar** | Upload foto profil ke bucket `avatars` | Berhasil terupload dan URL publik tersimpan di `profiles.image_url` | ✅ Pass |

---

## 3. Keamanan & Row Level Security (RLS)

- Pengguna umum **tidak dapat** mengubah data profil atau role pengguna lain.
- Siswa **hanya dapat** melihat pembayaran miliknya atau lobby yang diikutinya.
- Operasi delete user **hanya dapat** dijalankan oleh role `admin` (diverifikasi pada tingkat PostgreSQL dengan fungsi `SECURITY DEFINER`).
- File upload avatar **hanya diizinkan** bagi user yang terotentikasi.
