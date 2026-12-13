# Jurnal perkuliahan

Aplikasi React/Vite untuk jurnal kelas, kuis, tugas, SQL lab, dan studi kasus audit. Backend menggunakan Supabase Auth, PostgreSQL, dan Edge Functions; SQL lab juga terhubung ke MySQL melalui backend.

Live: https://jurnal.irfanradarma.my.id

## Menjalankan lokal

```powershell
npm ci
Copy-Item .env.example .env.local # hanya jika belum memiliki .env.local
npm run dev
```

Gunakan konfigurasi proyek yang sesuai di `.env.local`. Kredensial service role dan MySQL hanya untuk backend, bukan variabel `VITE_*`. File lingkungan lokal tidak masuk Git.

## Peta repository

| Lokasi | Isi |
| --- | --- |
| `src/` | Frontend Jurnal: halaman, komponen, styling |
| `public/`, `index.html`, `vite.config.js` | Aset publik dan konfigurasi build |
| `supabase/functions/` | Backend Edge Functions |
| `supabase/migrations/` | Riwayat migrasi database |
| `sql/` | Setup dan dataset SQL; menjalankannya dapat mengubah database |
| `docs/` | Dokumentasi serta HTML worksheet yang sudah memiliki path distribusi |
| `scripts/generators/` | Pembuatan worksheet dan dataset |
| `scripts/portal/` | Pembuatan bahan untuk repository tetangga `Audit SI` |
| `scripts/operations/` | Operasi akun dan penilaian; jalankan secara sengaja |
| `tests/` | Unit, browser lokal, validasi data, dan integrasi |
| `archive/bootstrap/` | ZIP starter autentikasi lama, bukan source aplikasi aktif |

Data lokal tetap tersedia di `UAS/` (scan/transkrip), `outputs/` (rekap/penilaian), `local-data/imports/` (impor spreadsheet/CSV), `scripts/local/` (alat penilaian lokal), dan `tmp/` (preview/hasil kerja). Lokasi-lokasi ini diabaikan Git. `.gitignore` tidak menghapus data dan tidak melindungi file yang sudah terlanjur dilacak Git.

## Pengecekan dan deployment

```powershell
npm test
npm run build
```

`npm test` menjalankan simulasi submission dan render antarmuka menggunakan fixture, tanpa menulis ke database. Lihat [panduan pengujian](tests/README.md) untuk pengecekan browser dan integrasi.

Push ke `main` menjalankan [GitHub Actions](.github/workflows/deploy.yml) untuk memublikasikan `dist/` ke GitHub Pages. Deploy frontend tidak menjalankan migrasi maupun deploy Edge Functions secara otomatis.

Portal materi berada di repository terpisah, folder tetangga `../Audit SI`, dengan domain https://audit-si.irfanradarma.my.id. URL materi yang sudah dibagikan harus dipertahankan ketika merapikan berkas.

Dokumentasi lanjutan: [setup awal dan MySQL](docs/setup-legacy.md), [operasional worksheet CISA](docs/cisa-case-quiz-operations.md), [perapihan repository](docs/repository-maintenance.md).
