# Authorization (RBAC)

## Role
- admin (admin_profiles)
- tutor (tutor_profiles)
- student (student_profiles)

## Prinsip
- Least privilege: hak akses diberikan sesedikit mungkin.
- Penegakan di database lewat Row Level Security (db/policies.sql), bukan hanya di frontend.

## Temuan dan perbaikan
- View tutor_profiles_with_profiles berjalan sebagai Security Definer sehingga
  melewati RLS. Diperbaiki dengan security_invoker = true.

## Matriks hak akses
(isi setelah policies.sql dicek)