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

## Update progres (lanjutan sesi) — 9 Desember 2026

Status: item #1 (pagination/filter SQL) dan item #2 (CI, README, metadata Windows) **selesai dan terverifikasi** di working tree, **belum di-commit**. Jangan commit/push ke `main`.

### Verifikasi terakhir (setelah item #1 + #2)

- `dart format --output=none --set-exit-if-changed lib test` → bersih
- `flutter analyze` → No issues found
- `flutter test` → 39 test lulus (11 test pagination/filter + 4 test migrasi database + test lama)
- `flutter build windows --release` → sukses (135 detik)

### Item #1 — pagination/filter SQL

- `lib/core/database/app_database.dart`
  - Helper rentang tanggal `_startOfDay` + `_dateRangeExpr`.
  - Query paged/filtered (SQL-level `where/orderBy/limit/offset`): `listTransactionsPage`/`countTransactions`, `listExpensesPage`/`countExpenses`, `listPurchasesPage`/`countPurchases`.
  - Query laporan berbasis periode: `listTransactionsForReport`, `listExpensesForReport`, `listPurchasesForReport`.
  - Query pendukung: `listTransactionItemsByTransactionIds`, `listPurchaseItemsByPurchaseIds`, `sumExpenses` (SUM per periode, dipakai header "Hari ini"), `listExpenseCategories` (kategori distinct untuk filter).
- `lib/features/admin/presentation/management_screens.dart`
  - `_PagedResult<T>`, `_ReportData`, `_SupplierPurchaseData` sebagai penampung hasil query.
  - `TransactionManagementScreen`: stateful + filter (cari nomor/catatan, status, rentang tanggal) + paging 50 + total; refund memicu refresh.
  - `ExpenseManagementScreen`: stateful + filter (cari keterangan/catatan, kategori, rentang tanggal) + paging 50 + total; total hari ini via `sumExpenses`; simpan/hapus memicu refresh.
  - `SupplierPurchaseScreen`: stateful + filter (status, supplier, rentang tanggal) + paging 50 + total; item pembelian diambil sekaligus per halaman via `listPurchaseItemsByPurchaseIds` (bukan `FutureBuilder` per baris); kredit supplier dari query `remainingAmount > 0`; semua aksi (PO/pembayaran/retur/supplier) memicu refresh.
  - `SalesReportScreen`: data periode diambil via `list*ForReport` + item hanya untuk transaksi selesai di periode itu; CSV/Excel/PDF memakai sumber data yang sama. **Makna total tidak berubah** (transaksi selesai, refund, penjualan bersih, laba kotor, pajak, kategori, pengeluaran, pembelian, utang).
- `test/paged_queries_test.dart` (baru): 11 test untuk filter/paging/sum/kategori/query laporan.

### Item #2 — CI, README, metadata Windows

- `.github/workflows/windows-ci.yml` (baru): Windows runner, Flutter 3.44.8, `pub get`, cek `dart format`, `flutter analyze`, `flutter test`, `flutter build windows --release`, lalu ZIP `build/dist/flutter_pos-win64.zip` diunggah sebagai artefak 14 hari.
- `README.md`: ditulis ulang (fitur, kebutuhan, cara run/test/build, pembuatan paket portabel, lokasi database, backup/restore, struktur proyek, status audit).
- Metadata produk: `windows/runner/Runner.rc` → CompanyName `Kasir V2`, ProductName/FileDescription `Kasir POS`, LegalCopyright `Kasir V2`; judul jendela di `windows/runner/main.cpp` → `Kasir POS`; `pubspec.yaml` deskripsi diperbarui. Nama binary tetap `flutter_pos.exe`.
- Migrasi data otomatis: `migrateLegacyDatabase` di `lib/core/database/app_database.dart` menyalin `%APPDATA%\com.example\flutter_pos\kasir_local.sqlite` (+ `-wal`/`-shm`) ke `%APPDATA%\Kasir V2\Kasir POS\` bila database baru belum ada; folder lama dibiarkan. Test: `test/database_migration_test.dart` (4 test).

### Langkah berikutnya

1. Commit perubahan item #1 dan #2 di branch `fix/release-audit` (user minta commit per perubahan; tunggu instruksi/konfirmasi). Jangan commit `main`.
2. Workflow CI baru aktif di GitHub setelah `.github/workflows/windows-ci.yml` dipush.
3. Lanjut item #3–#5 pada daftar "Pekerjaan yang masih terbuka".
4. Jangan sentuh/commit `skills/`, `_demo_build/`, `MASTER_PROMPT_AI_SOFTWARE_COMPANY.md`, `_dist/` (berisi ZIP build portabel untuk review).

