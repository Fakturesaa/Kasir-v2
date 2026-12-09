# Progres audit rilis — 9 Desember 2026

Dokumen ini adalah handoff progres untuk AI/kontributor berikutnya. Target tahap pertama yang disepakati adalah aplikasi Flutter POS untuk Windows desktop. Jangan menyatakan aplikasi siap dijual atau dipublikasikan sebelum pekerjaan tertunda dan kebutuhan eksternal di bawah dituntaskan.

## Status Git

- Kerjakan perubahan audit pada branch `fix/release-audit`, yang melacak `origin/fix/release-audit`.
- Jangan membuat commit audit di `main` atau mendorong perubahan audit ke `main`. `main` dan `origin/main` saat ini berada pada `827083f`.
- Branch audit sudah dipush untuk PR. Commit audit saat ini:
  - `74ab8fc` — mempertahankan data pelanggan saat upgrade.
  - `b3d9854` — mencatat kredit retur supplier dan menerapkannya pada pembelian berikutnya.
  - `07892bb` — memvalidasi snapshot SQLite sebelum restore.
  - `4592d12` — membatasi impor produk dan mengurangi query duplikat berulang.
- File untracked `skills/`, `_demo_build/`, dan `MASTER_PROMPT_AI_SOFTWARE_COMPANY.md` sudah ada sebelum dokumen ini dibuat. Jangan mengubah, menghapus, atau memasukkannya ke commit tanpa instruksi eksplisit.

## Pekerjaan yang sudah dilakukan

- Migrasi schema 12 tidak lagi menghapus data pelanggan; data toko, admin, transaksi, dan produk lama dipertahankan.
- Schema 13 menambahkan ledger kredit supplier. Kelebihan pembayaran akibat retur tercatat sebagai kredit dan diterapkan ke pembelian berikutnya.
- Backup memakai snapshot SQLite konsisten (`VACUUM INTO`); file backup divalidasi sebelum restore dan tersedia mekanisme pemulihan jika penggantian gagal.
- Impor produk dibatasi maksimal 10 MiB dan 5.000 baris; CSV dibaca dengan UTF-8 strict. Pencarian SKU/barcode dibatch dan kategori dimuat sekali per impor.

## Verifikasi terakhir

Semua pemeriksaan berikut lulus setelah commit `4592d12`:

- `flutter test`
- `flutter analyze`
- `flutter build windows --release`

Artefak build dibuat di `build\windows\x64\runner\Release\flutter_pos.exe`. Build berhasil bukan bukti bahwa installer atau distribusi publik sudah siap.

## Pekerjaan yang masih terbuka

1. Batasi query dan tambahkan pagination/filter SQL untuk riwayat penjualan, pengeluaran, pembelian supplier, dan laporan. Jangan menghilangkan akses ke data historis atau mengubah makna total laporan/ekspor.
2. Tambahkan CI untuk format, analyze, test, dan build Windows; perbarui README serta metadata produk Windows yang masih memakai identitas template.
3. Tinjau lockout admin yang saat ini dapat direset saat dialog ditutup.
4. Lakukan audit advisori dependensi, keamanan, dan aksesibilitas runtime pada Windows (keyboard, screen reader, kontras).
5. Catat dan selesaikan persyaratan distribusi eksternal: identitas penerbit, sertifikat code-signing, installer dan mekanisme update, kebijakan privasi/ketentuan jual, dukungan, serta backup di luar perangkat.

Jangan mengklaim aplikasi siap rilis sebelum verifikasi dan blocker tersebut ditangani. Jangan melakukan upgrade massal dependensi tanpa review; `flutter pub get` sebelumnya melaporkan 35 paket memiliki versi lebih baru yang tidak sesuai constraint saat ini.
