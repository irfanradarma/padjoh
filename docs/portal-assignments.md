# Tugas pada portal Audit SI

Frontend berada pada repository tetangga `../Audit SI`, bukan halaman React Jurnal. Setelah login, tombol **Tugas** muncul di sebelah **Cari materi**. Bubble menghitung tugas yang belum memiliki submission, termasuk yang sudah ditutup. Halaman tugas memakai akordion dengan judul, deadline WIB, status, dan empat bagian: instruksi, konteks, contoh PDF, serta submission.

## Tugas pertama

- Designing to-do-list for IT Governance Improvement, individu.
- Kelas `7-Sisfo-2` dan `7-Sisfo-4`, Ganjil 2026.
- Deadline awal 18 Desember 2026 pukul 23.59 WIB, diterapkan server sampai detik 59 pada menit tersebut.
- Lima varian: klinik, distribusi/logistik, ritel, perguruan tinggi, dan layanan perizinan.
- Pembagian awal berdasarkan urutan NPM per kelas: 4 mahasiswa per varian di Sisfo-2; 4-5 mahasiswa per varian di Sisfo-4. Sebanyak 43 NPM telah dialokasikan. Alokasi disimpan dan tidak berubah ketika halaman dimuat ulang. Mahasiswa baru mendapat alokasi tetap saat akses pertama.
- Laporan satu PDF maksimal 20 MB. Penggantian sebelum deadline menghasilkan revisi berikutnya; PDF terakhir yang dinilai. Submission dicatat setelah objek Storage terkonfirmasi. Retry memakai path sama agar tidak membuat revisi ganda. PDF pengganti lama dihapus melalui Storage API setelah pencatatan berhasil.

Admin membuka tombol yang sama, lalu **Submission & pengaturan** untuk melihat seluruh roster, jumlah submit, PDF terakhir, dan filter kelas. Admin dapat mengatur deadline dalam WIB dan status publikasi. Mahasiswa tidak dapat memilih varian lain atau mengubah deadline lewat RPC.

## Penyimpanan dan akses

Migrasi `20261213010000_portal_assignments.sql` dan `20261213020000_portal_assignment_lifecycle.sql` menambahkan tabel bernama `portal_assignment*`, RPC, dan bucket privat `portal-assignment-reports`. Akses isi tabel dicabut dari anon/authenticated; RPC memeriksa akun dan whitelist. Path file berformat `user-id/assignment-id/random-id.pdf`. Storage membatasi ukuran/MIME, kepemilikan, serta deadline. Unduhan memakai signed URL singkat. Konten PDF juga diperiksa signature-nya oleh browser sebelum upload; validasi ini bukan pemeriksaan malware.

Kasus organisasi tidak berada di HTML/JS publik. Source narasi tersimpan lokal di `local-data/assignments/governance-improvement-cases.json` (diabaikan Git), kemudian dimuat ke tabel kasus. Mahasiswa hanya memperoleh satu varian melalui RPC terautentikasi; admin dapat preview kelimanya.

Watermark nama/NPM dan tampilan baca bertahap membantu atribusi. CSS dan handler narasi mempersulit copy biasa, tetapi DOM, respons API, dan screenshot perangkat tetap dapat diakses pemilik akun. Jangan menganggapnya DRM atau jaminan anti-screenshot. Navigasi baca tetap dapat diulang dan digunakan dengan keyboard.

Menghapus akun melalui administrasi juga menghapus metadata submission akun itu. Binary Storage yang kehilangan referensi perlu dibersihkan melalui Storage API; jangan menghapus baris `storage.objects` langsung. Tidak ada pembersihan otomatis terhadap data mahasiswa.

## Materi dan regenerasi

Instruksi: `portal-assignment-content.js` di repository portal. PDF contoh: `Externals/assignments/contoh-laporan-it-governance.pdf`. Panduan HTML: `Externals/assignments/panduan-it-governance.html`.

```powershell
node scripts/generators/build-governance-assignment-guide.mjs
python scripts/generators/build-governance-assignment-example.py
```

Generator PDF membutuhkan ReportLab, PyMuPDF, font Calibri Windows, dan PDF COBIT sumber pada repository portal. Contoh 14 halaman menggunakan organisasi ilustrasi keenam, lima screenshot practice asli, seluruh 31 activities dari practice terpilih, serta to-do dan penjelasan kontekstual. Angka importance di contoh dilabeli ilustratif; mahasiswa harus menyertakan hasil toolkit sendiri.

Untuk memperbarui narasi, edit source lokal, lalu buat SQL dengan `python scripts/operations/seed-portal-assignment-cases.py`. Review `tmp/portal-assignments/seed-cases.sql` sebelum diterapkan melalui CLI. Script seed menerbitkan tugas; alokasi yang sudah ada tidak diubah. Backup source lokal secara terpisah karena tidak ikut clone Git.

## Validasi

`npm run test:assignments`: validasi PDF/deadline serta simulasi browser login, bubble, akordion, narasi, ekspor contoh, submit, retry, reload, deadline, admin, mobile dan tema gelap. Memakai mock Supabase dan Edge Windows; membutuhkan repository portal sebagai sibling.

`tests/integration/portal-assignments-rollback.sql`: pengecekan RPC/RLS di transaksi rollback; tidak mengubah akun atau menyisakan metadata fixture.

`node --dns-result-order=ipv4first tests/integration/test-portal-assignment-storage.mjs --allow-fixtures`: opt-in yang membuat kelas, akun, tugas dan upload privat sementara; memverifikasi upload/download nyata, penolakan akses teman, penggantian, retry, serta deadline server, kemudian membersihkan seluruh fixture. Jangan memasukkannya dalam `npm test` otomatis.
