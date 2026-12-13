# Pengujian

Jalankan perintah dari root `supa/`. Pemisahan folder membedakan pengujian lokal dengan pengujian yang memakai akun/database sungguhan.

| Perintah/lokasi | Prasyarat dan efek |
| --- | --- |
| `npm test` / `tests/unit/` | Simulasi workflow dan render komponen. Tidak memakai kredensial atau menulis database. Test worksheet dijalankan terpisah. |
| `npm run test:worksheet` | Memeriksa HTML terenkripsi dan roundtrip ekspor dengan kunci lokal `.env.cisa.local`; tidak menghubungi Supabase. |
| `npm run test:browser` / `tests/browser/` | Edge headless di Windows, `playwright-core`, dan repository tetangga `../Audit SI`. Pengujian portal memakai mock Supabase. Screenshot masuk `tmp/`. |
| `node tests/browser/test-cisa-browser.cjs` | Pengujian worksheet offline; memerlukan kunci lokal dan Edge. |
| `npm run test:assignments` | Validasi file/deadline dan browser menu Tugas portal menggunakan mock. Memerlukan repository sibling `Audit SI` dan Edge. |
| `python tests/unit/test-governance-assignment-materials.py` | Memeriksa kelengkapan seluruh practice/activities contoh PDF dan kesesuaian instruksi HTML; membutuhkan PyMuPDF dan repository portal. |
| `tests/data/verify-audit-incident-lab.py` | Validator dataset lama berbasis SQLite. Tidak terhubung MySQL; format dump MySQL saat ini dapat memerlukan konversi sebelum bisa dimuat. |
| `tests/integration/` | Menggunakan Supabase sungguhan. Sebagian membuat akun/whitelist, mengubah bintang, atau submission. Tidak dijalankan oleh `npm test` maupun perapihan repository. Baca script dan pilih proyek pengujian sebelum menjalankan. |

Pengujian browser menggunakan Edge di `C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe`. Pengujian portal dan COBIT melayani file dari server lokal; login portal memakai respons fixture, bukan akun mahasiswa.

Rincian dua pengujian integrasi tugas (SQL rollback dan upload Storage sungguhan dengan fixture sementara) ada di [panduan tugas portal](../docs/portal-assignments.md).

`test-cisa-submission-workflow.cjs` adalah simulasi dan pemeriksaan source. `test-cisa-submission-ui.mjs` merender komponen aplikasi sebenarnya melalui Vite SSR. Keduanya tidak menggantikan pengujian integrasi end-to-end di proyek Supabase pengujian.
