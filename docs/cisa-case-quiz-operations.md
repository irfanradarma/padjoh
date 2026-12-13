# Kuis studi kasus Domain 4–5: alur dan operasi

## Kertas kerja mahasiswa

- Buka `docs/cisa-domain-4-5-case-quiz.html` langsung di Chrome/Edge; halaman tidak mengambil data atau library dari internet. Narasi, pertanyaan, dan bukti tiap paket disimpan sebagai ciphertext AES-256-GCM dengan kunci yang diturunkan dari sandi melalui PBKDF2-SHA-256. Konten baru dimasukkan ke halaman setelah sandi berhasil mendekripsi paket.
- Mahasiswa hanya melihat satu kolom kata sandi; masing-masing sandi berupa satu kata dan menentukan paket soal di balik layar. Kedua sandi dibagikan dosen secara terpisah dan tidak ditulis di dokumen ini. Di dalam paket, tombol **Rubrik penilaian** memperlihatkan faktor penilaian umum tanpa kunci jawaban.
- Setelah masuk, pilih `Audit-2` atau `Audit-BL`, lalu 2–3 anggota. Snapshot roster di HTML berasal dari profil Supabase tanggal 20 September 2026: masing-masing 26 dan 19 mahasiswa.
- Jawaban tersimpan otomatis di penyimpanan browser perangkat tersebut. Untuk cadangan dan pengumpulan, ekspor satu file `.cisaenc` per paket. File berisi identitas tim dan 16 jawaban paket itu, dienkripsi dengan AES-256-GCM; kunci AES dibungkus dengan RSA-OAEP-SHA-256.
- Bila roster berubah, HTML harus dibuat ulang sebelum didistribusikan. Server tetap membandingkan anggota dengan profil Supabase saat upload.

## Jurnal (aktif sejak 20 September 2026)

- `Post-UTS → UAS Prep → Exercise` menerima `.cisaenc` dari akun salah satu anggota tim. Fitur Exercise yang sudah ada tetap dipertahankan.
- Satu upload berlaku bagi seluruh anggota yang tercantum. Edge Function mencari submission berdasarkan ID profil di array `members`, lalu melakukan pemeriksaan keanggotaan kedua sebelum mengembalikan data. Mahasiswa hanya melihat versi terbaru tiap tim dan paket.
- Edge Function `cisa-case-submission` mendekripsi di server, memvalidasi kelas dan anggota terhadap `profiles`, dan menyimpan setiap upload sebagai versi tersendiri. Penilaian AI baru dipanggil oleh tindakan admin.
- Upload baru berstatus menunggu dan tidak langsung memanggil AI. Admin dapat menilai semua submission terbaru yang masih menunggu per kelas, memantau progres, melihat versi lama, atau menilai ulang satu submission. Sesudah dinilai, seluruh anggota tim melihat skor per butir dan feedback di Exercise. Skor ditandai `needs_instructor_review`; belum otomatis menjadi nilai final dosen.
- Tabel migrasi `20260920010000_cisa_case_submissions.sql` memiliki RLS aktif dan tidak memberikan akses langsung kepada `anon`/`authenticated`; akses melalui Edge Function yang mengecek sesi dan peran.

## Kunci dan aktivasi

- Kunci publik ada di HTML. Kunci privat ada hanya dalam `.env.cisa.local` yang diabaikan Git. **Cadangkan kunci privat secara aman.** Jika hilang, file ekspor lama tidak dapat dibuka kembali.
- Migrasi `20260920010000`, secret server-only `CISA_CASE_PRIVATE_JWK` dan `ANTHROPIC_API_KEY`, Edge Function, serta build aplikasi telah diterapkan di lingkungan live. Uji browser offline, dekripsi file ekspor, dan respons fungsi tanpa autentikasi telah lolos. Alur unggah terautentikasi dari akun mahasiswa nyata serta hasil penilaian AI tetap perlu diuji dengan akun uji yang sah sebelum penggunaan kelas.
- Jangan menaruh kunci privat di HTML, `VITE_*`, repository, atau browser. Jangan membagikan `.env.cisa.local` kepada mahasiswa.
- Sandi paket tidak disimpan sebagai teks atau hash pembanding di HTML. Namun, karena dekripsi terjadi pada perangkat mahasiswa, isi dapat dilihat atau disalin setelah sandi dibagikan dan paket berhasil dibuka. Enkripsi ini melindungi soal sebelum sandi diberikan, bukan DRM setelah pembukaan.
- Sumber soal tanpa enkripsi dan dua sandi disimpan hanya pada file lokal yang masuk `.gitignore`. Setiap perubahan soal perlu diikuti `node scripts/generators/build-cisa-worksheet.cjs` untuk menghasilkan kembali HTML distribusi.
- File ekspor terenkripsi menjaga kerahasiaan isi saat dipindahkan. Karena kunci publik memang tersedia untuk mahasiswa, enkripsi **bukan** bukti bahwa isi jawaban autentik; validasi identitas uploader dan review dosen tetap diperlukan.
