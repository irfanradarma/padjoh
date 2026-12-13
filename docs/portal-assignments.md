# Tugas pada portal Audit SI

Frontend berada pada repository tetangga `../Audit SI`, bukan halaman React Jurnal. Setelah login, tombol **Tugas** muncul di sebelah **Cari materi**. Bubble menghitung tugas yang belum memiliki submission, termasuk yang sudah ditutup. Halaman tugas memakai akordion dengan judul, deadline WIB, status, dan empat bagian: instruksi, konteks, contoh PDF, serta submission.

## Tugas pertama

- Designing to-do-list for IT Governance Improvement, kelompok dalam kelas yang sama.
- Kelas `7-Sisfo-2` dan `7-Sisfo-4`, Ganjil 2026.
- Deadline awal 18 Desember 2026 pukul 23.59 WIB, diterapkan server sampai detik 59 pada menit tersebut.
- Lima varian: klinik, distribusi/logistik, ritel, perguruan tinggi, dan layanan perizinan.
- Pembagian tersimpan: Sisfo-2 berisi 10 kelompok berdua; Sisfo-4 berisi 10 kelompok berdua dan 1 kelompok bertiga (pengecualian disetujui dosen untuk jumlah 23 mahasiswa). Total 21 kelompok/43 mahasiswa. Pengacakan deterministik dilakukan sekali dalam migrasi, lalu anggota dan varian disimpan. Login/reload tidak mengacak ulang. Penambahan roster setelah pembagian memerlukan penetapan kelompok oleh pengelola; sistem tidak diam-diam memindahkan anggota yang sudah ada.
- Satu perwakilan mengunggah satu paket PDF laporan dan Excel toolkit `.xlsx`, masing-masing maksimal 20 MB. Bukti/screenshot toolkit tidak perlu masuk PDF; cuplikan practice/activities COBIT tetap wajib. Server baru mencatat submission setelah kedua objek Storage terkonfirmasi. Semua anggota mendapat status, dua file, waktu, versi dan pengunggah yang sama.
- Penggantian berlaku untuk satu paket lengkap sebelum deadline. Optimistic revision check menolak penimpaan jika anggota lain sudah submit sejak form mulai diisi. Retry path yang sama tidak menambah versi. File lama yang sudah tidak direferensikan dibersihkan melalui Storage API setelah penggantian berhasil. Refresh metadata tiap 15 detik/saat kembali fokus memperbarui status tanpa membangun ulang input file atau narasi yang sedang dibaca.

Admin membuka tombol yang sama, lalu **Submission & pengaturan** untuk melihat satu baris per kelompok beserta seluruh anggota, jumlah kelompok submit/mahasiswa terwakili, PDF + Excel terakhir, dan filter kelas. Admin dapat mengatur deadline WIB dan publikasi. Mahasiswa tidak dapat memilih kelompok/varian lain atau mengubah deadline lewat RPC.

## Penyimpanan dan akses

Migrasi `20261213010000_portal_assignments.sql` dan `20261213020000_portal_assignment_lifecycle.sql` menambahkan tabel bernama `portal_assignment*`, RPC, dan bucket privat `portal-assignment-reports`. Akses isi tabel dicabut dari anon/authenticated; RPC memeriksa akun dan whitelist. Path file berformat `user-id/assignment-id/random-id.pdf`. Storage membatasi ukuran/MIME, kepemilikan, serta deadline. Unduhan memakai signed URL singkat. Konten PDF juga diperiksa signature-nya oleh browser sebelum upload; validasi ini bukan pemeriksaan malware.

Migrasi `20261213030000_portal_assignment_teams.sql` menambahkan mode kelompok, tabel teams/members/team_submissions, RPC paket dua file, serta kebijakan akses anggota kelompok pada Storage. Path kelompok: `teams/team-id/random-id.pdf` atau `.xlsx`. Identitas kelompok diturunkan dari akun terverifikasi dan whitelist; nilai team ID dari browser tidak dipercaya. Helper internal roster tidak dapat dipanggil langsung oleh authenticated. Anggota kelompok lain tidak dapat membaca kedua objek. Mode individual/RPC lama tetap berlaku untuk tugas individual; mode kelompok tidak menerima submit PDF-only melalui endpoint lama.

Kasus organisasi tidak berada di HTML/JS publik. Source narasi tersimpan lokal di `local-data/assignments/governance-improvement-cases.json` (diabaikan Git), kemudian dimuat ke tabel kasus. Mahasiswa hanya memperoleh satu varian melalui RPC terautentikasi; admin dapat preview kelimanya.

Watermark nama/NPM dan tampilan baca bertahap membantu atribusi. CSS dan handler narasi mempersulit copy biasa, tetapi DOM, respons API, dan screenshot perangkat tetap dapat diakses pemilik akun. Jangan menganggapnya DRM atau jaminan anti-screenshot. Navigasi baca tetap dapat diulang dan digunakan dengan keyboard.

Metadata submission kelompok terikat pada kelompok, bukan akun perwakilan. Penghapusan akun pengunggah tidak menghapus paket kelompok; NPM pengunggah tetap tercatat. Aturan penghapusan akun pada mode individual mengikuti migrasi lama. Binary yang kehilangan referensi perlu dibersihkan melalui Storage API, bukan penghapusan langsung `storage.objects`. Tidak ada pembersihan otomatis terhadap data mahasiswa.

## Materi dan regenerasi

Instruksi: `portal-assignment-content.js` di repository portal. PDF contoh: `Externals/assignments/contoh-laporan-it-governance.pdf`. Panduan HTML: `Externals/assignments/panduan-it-governance.html`.

```powershell
node scripts/generators/build-governance-assignment-guide.mjs
python scripts/generators/build-governance-assignment-example.py
```

Generator PDF membutuhkan ReportLab, PyMuPDF, font Calibri Windows, PDF COBIT sumber, dan core model explorer pada repository portal. Contoh 56 halaman menggunakan organisasi ilustrasi keenam, seluruh 27 practice/161 activities dari EDM03, APO12, APO13, DSS04 dan DSS05, cuplikan practice asli (termasuk halaman lanjutan), tabel to-do kontekstual, serta penjelasan keseluruhan. Tabel hanya berisi nomor activity, pekerjaan dan output/bukti selesai yang diharapkan. Tidak ada kolom penanggung jawab/waktu atau bagian rencana implementasi/evaluasi. Angka importance dilabeli ilustratif. Bukti toolkit tetap berupa workbook Excel terpisah.

Data pekerjaan contoh berada di `scripts/generators/governance-assignment-actions.json`. Generator memeriksa kecocokan hash PDF sumber, daftar seluruh practice, jumlah activities per practice, dan nomor activity yang terlihat pada setiap cuplikan. `python tests/unit/test-governance-assignment-materials.py` memeriksa 27 practice/161 pekerjaan dan output dalam PDF, batas halaman, serta kesesuaian instruksi HTML. Jumlah practice/activities tugas mahasiswa mengikuti lima objective mereka sendiri, bukan harus sama dengan contoh.

Untuk memperbarui narasi, edit source lokal, lalu buat SQL dengan `python scripts/operations/seed-portal-assignment-cases.py`. Review `tmp/portal-assignments/seed-cases.sql` sebelum diterapkan melalui CLI. Script seed menerbitkan tugas; alokasi yang sudah ada tidak diubah. Backup source lokal secara terpisah karena tidak ikut clone Git.

## Validasi

`npm run test:assignments`: validasi PDF/deadline serta simulasi browser login, bubble, akordion, narasi, ekspor contoh, submit, retry, reload, deadline, admin, mobile dan tema gelap. Memakai mock Supabase dan Edge Windows; membutuhkan repository portal sebagai sibling.

`tests/integration/portal-assignments-rollback.sql`: pengecekan RPC/RLS di transaksi rollback; tidak mengubah akun atau menyisakan metadata fixture.

`node --dns-result-order=ipv4first tests/integration/test-portal-assignment-storage.mjs --allow-fixtures`: opt-in yang membuat kelas, akun, tugas dan upload privat sementara; memverifikasi upload/download nyata, penolakan akses teman, penggantian, retry, serta deadline server, kemudian membersihkan seluruh fixture. Jangan memasukkannya dalam `npm test` otomatis.

Pengujian kelompok: `tests/browser/test-portal-assignment-teams.cjs` mensimulasikan dua browser anggota, kegagalan Excel/konfirmasi, status otomatis, download dua file, form yang tetap utuh, konflik versi, kelompok bertiga, filter admin dan mobile. `tests/integration/portal-assignment-teams-rollback.sql` memeriksa RPC/RLS dalam transaksi rollback. `tests/integration/test-portal-team-storage.mjs --allow-fixtures` menguji upload PDF/XLSX nyata, kecocokan hash unduhan oleh teman sekelompok, penolakan kelompok lain, pergantian oleh teman, deadline dan pembersihan seluruh fixture.
