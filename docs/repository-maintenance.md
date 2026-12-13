# Perapihan repository — 13 Desember 2026

Perapihan mengelompokkan alat pemeliharaan tanpa memindahkan frontend, backend, migrasi, dataset, atau HTML distribusi. Folder portal `Audit SI` tetap merupakan repository terpisah yang melayani file statis langsung dari root.

## Perpindahan

| Sebelumnya | Sekarang |
| --- | --- |
| `scripts/build-cisa-worksheet.cjs`, `scripts/generate-audit-incident-data.mjs` | `scripts/generators/` |
| Alat pembuatan COBIT dan PowerPoint di `scripts/` | `scripts/portal/` |
| `scripts/reset-passwords.mjs`, `scripts/apply-cisa-codex-grades.mjs` | `scripts/operations/` |
| `scripts/test-*` | `tests/unit/`, `tests/browser/`, atau `tests/integration/` |
| `scripts/verify-audit-incident-lab.py` | `tests/data/` |
| Script lokal penilaian dan transkripsi di `scripts/` | `scripts/local/` (lokal) |
| Dua impor spreadsheet/CSV di root | `local-data/imports/` (lokal) |
| `.tmp-data-explorer-preview/`, `.tmp-slide-preview/` | `tmp/previews/data-explorer/`, `tmp/previews/slides/` (lokal) |
| `npm-auth-app.zip` | `archive/bootstrap/npm-auth-app.zip` |
| README starter | `docs/setup-legacy.md` |

Perintah lama untuk script perlu mengikuti lokasi baru. Tidak ada file mahasiswa yang dihapus. `UAS/`, `outputs/`, dan file lingkungan dipertahankan di lokasi semula. File SQL yang sudah memiliki perubahan lokal sebelum perapihan tidak dimasukkan dalam commit perapihan.

## Jejak verifikasi lokal

`tmp/repo-cleanup-20261213/` menyimpan hash awal file yang dilacak, patch SQL yang sudah berubah sebelumnya, serta `moves.json` berisi pemetaan 41 perpindahan dan hash 1.295 file yang diverifikasi saat dipindahkan. Folder ini bersifat lokal dan tidak ikut dipublikasikan.

Build sebelum/sesudah dan hasil pengecekan dirangkum dalam `validation.json` pada folder lokal yang sama. Jangan menjalankan ulang generator dataset, generator worksheet, migrasi, reset password, atau script penilaian untuk sekadar memeriksa struktur folder.

Hasil pengecekan: 82 file runtime/backend/SQL Jurnal dan 156 file portal selain `.gitignore` tetap identik dengan hash awal. Sebanyak 1.258 file preview dan impor tetap identik setelah dipindahkan. Tes render submission mahasiswa/admin, worksheet offline beserta enkripsi ekspor, login portal dengan mock, 34 gambar slide, dan COBIT explorer lulus.

Build source sebelum dan sesudah perapihan menghasilkan empat file produksi dengan hash identik ketika memakai dependency terkunci yang sama. Instalasi `node_modules` awal berbeda dari lockfile, sehingga baseline kedua dibuat dari source sebelum perapihan dengan toolchain terkunci. Tidak ada versi dependency yang sudah tercatat di lockfile yang berubah; `playwright-core` ditambahkan sebagai dev dependency agar tes browser dapat dipasang kembali melalui `npm ci`.
