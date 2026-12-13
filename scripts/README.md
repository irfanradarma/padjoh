# Alat pemeliharaan

Jalankan dari root repository. Script tidak otomatis dijalankan oleh build/deploy frontend.

| Folder | Penggunaan |
| --- | --- |
| `generators/` | `node scripts/generators/build-cisa-worksheet.cjs` membuat ulang HTML worksheet dari source dan sandi lokal. `generate-audit-incident-data.mjs` menimpa dataset SQL; simpan perubahan dataset dahulu. |
| `portal/` | Generator COBIT explorer dan alat PowerPoint untuk `../Audit SI`. Membutuhkan PDF sumber, dependensi Python seperti PyMuPDF/lxml, atau PowerPoint desktop sesuai script. Dapat menimpa materi; bukan bagian build Jurnal. |
| `operations/` | `reset-passwords.mjs` mengubah akun. `apply-cisa-codex-grades.mjs` adalah operasi penilaian historis dengan ID submission spesifik; bukan alat penilaian generik. Keduanya dapat menulis ke layanan sungguhan. |
| `local/` | Alat pribadi transkripsi/rekap/penilaian, tetap di disk dan diabaikan Git karena memuat referensi pekerjaan mahasiswa. Input tetap di `UAS/`, output di `outputs/`. |

Pengujian berada di [tests/](../tests/README.md), bukan dicampur dengan script operasional.
