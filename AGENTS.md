# Progres audit rilis — 9 Desember 2026

Dokumen ini adalah handoff progres untuk AI/kontributor berikutnya. Target tahap pertama yang disepakati adalah aplikasi Flutter POS untuk Windows desktop. Jangan menyatakan aplikasi siap dijual atau dipublikasikan sebelum pekerjaan tertunda dan kebutuhan eksternal di bawah dituntaskan.

## Aturan handoff (wajib)

Jika sesi mendekati batas konteks, waktu, atau kuota: **sebelum berhenti, tulis progres ke `AGENTS.md`**. Catat apa yang sudah selesai, file yang berubah, perintah verifikasi yang sudah/belum dijalankan, commit yang dibuat, dan langkah berikutnya. Jangan meninggalkan sesi tanpa catatan, agar AI berikutnya tidak mengulang pekerjaan atau merusak perubahan yang ada.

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
3. ~~Tinjau lockout admin yang saat ini dapat direset saat dialog ditutup.~~ Selesai: lihat "Item #3" di bawah (schema 14).
4. Lakukan audit advisori dependensi, keamanan, dan aksesibilitas runtime pada Windows (keyboard, screen reader, kontras).
5. Catat dan selesaikan persyaratan distribusi eksternal: identitas penerbit, sertifikat code-signing, installer dan mekanisme update, kebijakan privasi/ketentuan jual, dukungan, serta backup di luar perangkat.

Jangan mengklaim aplikasi siap rilis sebelum verifikasi dan blocker tersebut ditangani. Jangan melakukan upgrade massal dependensi tanpa review; `flutter pub get` sebelumnya melaporkan 35 paket memiliki versi lebih baru yang tidak sesuai constraint saat ini.

## Update progres (lanjutan sesi) — 9 Desember 2026

Status: item #1 (pagination/filter SQL), item #2 (CI, README, metadata Windows), dan item #3 (lockout admin persisten) **selesai dan terverifikasi**. Item #1 dan #2 sudah di-commit dan dipush ke `origin/fix/release-audit`; item #3 masih di working tree, belum di-commit. Jangan commit/push ke `main`.

### Verifikasi terakhir (setelah item #3)

- `dart format --output=none --set-exit-if-changed lib test` → bersih
- `flutter analyze` → No issues found
- `flutter test` → 44 test lulus (11 pagination, 4 migrasi DB, 4 migrasi v12→v14, 5 lockout admin, sisanya test lama)
- `flutter build windows --release` → sukses (120 detik)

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

### Item #3 — lockout admin persisten

- Masalah: `failedAttempts`/`lockedUntil` dulu hanya state widget `AdminLoginDialog`, jadi menutup dialog mereset penghitung dan penyerang bisa mencoba 5 password per dialog.
- Perbaikan: schema 14 menambah kolom `failed_attempts` (int, default 0) dan `locked_until` (datetime nullable) di `admin_accounts`; migrasi `if (from < 14)` menambah kedua kolom.
- Method DB baru di `lib/core/database/app_database.dart`: `adminLockedUntil(username)` (mengembalikan lock aktif dan membersihkan lock yang sudah kedaluwarsa), `registerFailedAdminLogin(username)` (increment atomik dalam transaksi; percobaan ke-5 memasang lock 5 menit dan mereset penghitung), `clearAdminLoginFailures(username)` (dipanggil setelah login sukses).
- `lib/features/authentication/presentation/admin_login_dialog.dart`: tidak lagi menyimpan state lockout di widget; cek lock dari DB sebelum verifikasi password, catat kegagalan ke DB, reset saat sukses. Password yang benar tetap ditolak selama lock aktif.
- Test: `test/admin_lockout_test.dart` (5 test) mencakup ambang 5 percobaan, pembersihan lock kedaluwarsa, reset setelah sukses, username tak dikenal, dan regresi "lockout bertahan setelah dialog ditutup lalu dibuka lagi". `test/database_reset_migration_test.dart` kini juga memverifikasi kolom baru pada upgrade v12→v14.

### Langkah berikutnya

1. Commit item #3 di branch `fix/release-audit` (user minta commit per perubahan; tunggu instruksi/konfirmasi). Jangan commit `main`.
2. Lanjut item #4–#5 pada daftar "Pekerjaan yang masih terbuka".
3. Jangan sentuh/commit `skills/`, `_demo_build/`, `MASTER_PROMPT_AI_SOFTWARE_COMPANY.md`, `_dist/` (berisi ZIP build portabel untuk review).

## Update progres audit — 9 Desember 2026 (setelah push schema 14)

Status Git telah diverifikasi: branch `fix/release-audit` dan
`origin/fix/release-audit` sama-sama menunjuk `54ba126`. Catatan lama di atas yang
menyebut item #3 masih belum di-commit sudah tidak berlaku. Commit terpisah yang
sudah ada di branch:

- `26559c1` — pagination/filter SQL.
- `5bb5865` — CI, README, metadata Windows, dan migrasi database lama.
- `54ba126` — lockout admin persisten.

### Item #4 — audit dependensi, keamanan, aksesibilitas

- OSV query pada 120 paket Pub ter-resolve tidak mengembalikan advisori. SDK Dart
  3.12.2 yang terpasang tidak menyediakan `dart pub audit`; hasil OSV bukan bukti
  bahwa semua risiko supply-chain sudah tertutup. Tidak ada upgrade massal.
- Work factor PBKDF2 saat ini 310.000; komentar implementasi mencatat ini sebagai
  kompromi terukur di bawah rekomendasi OWASP 600.000. Perlu penerimaan risiko/
  keputusan pemilik sebelum rilis.
- Perubahan working tree menambahkan validasi batas kerja hash password, menyamakan
  pesan login gagal agar tidak membocorkan jumlah percobaan/lock akun, dan
  menyeimbangkan biaya hash untuk format hash lama serta username tak dikenal.
- Tes kontras menemukan ikon sidebar dashboard berkontras 2.10:1 terhadap latar
  (di bawah 3:1); warna ikon diperbaiki. Material lokal juga ditambahkan agar
  latar sidebar tidak menutupi efek fokus/ink ListTile.
- Tes widget kontras dan target interaksi untuk POS, dialog admin, serta sidebar
  lulus. Keyboard, NVDA/screen reader, forced colors, dan zoom pada runtime Windows
  belum diuji manual; tidak tersedia NVDA/Accessibility Insights pada environment
  ini.
- Perubahan kode item #4 dipisah ke commit `aca2e54` (dependensi), `cfca2cd`
  (keamanan), dan `eced473` (aksesibilitas); ketiganya sudah dipush.
- Dokumentasi README/persyaratan distribusi juga sudah dipush dalam `8ce7bfc`.
- Format bersih, `flutter analyze` tanpa masalah, 60 tes lulus, dan build Windows
  release berhasil. Verifikasi aksesibilitas manual Windows tetap terbuka.

### Item #5 — persyaratan distribusi

- Rincian kondisi dan bukti yang dibutuhkan tercatat di `RELEASE_REQUIREMENTS.md`.
- Masih perlu keputusan pemilik tentang identitas legal penerbit, sertifikat,
  installer/update, yurisdiksi serta kebijakan legal, kanal dukungan, dan solusi
  backup di luar perangkat. Item ini belum dapat dinyatakan selesai sebelum
  keputusan dan verifikasi eksternal tersedia.
- Artefak CI tetap ZIP portabel untuk review, unsigned; bukan installer atau
  distribusi publik.

Jangan menyatakan aplikasi siap rilis. Pertahankan perubahan/untracked yang sudah
ada; khususnya jangan menyentuh `skills/`, `_demo_build/`, `_dist/`, atau
`MASTER_PROMPT_AI_SOFTWARE_COMPANY.md`.


## Update progres — 10 Desember 2026 (paket distribusi + preflight)

Status: aplikasi kini bisa dipaketkan sebagai ZIP portabel yang divalidasi dan
installer Inno Setup per-user. Error `sqlite3_initialize` di komputer lain
ditangani dengan layar peringatan yang jelas. Branch `fix/release-audit` memiliki
commit baru; item #5 tetap belum selesai karena keputusan eksternal.

### Yang selesai di sesi ini

- `feat: use neutral default store name for new databases` (`dd031f5`):
  default nama toko baru `Toko Saya` (bukan `JTE Mart`) di skema, fallback UI,
  dan test. Nama toko yang sudah tersimpan tidak diubah.
- `feat: detect incomplete Windows bundles before opening the database`
  (`f575eb6`): `lib/core/utils/installation_check.dart` memeriksa
  `flutter_pos.exe`, `flutter_windows.dll`, `sqlite3.dll`, `native_assets.json`,
  `data/app.so`, `data/icudtl.dat`, serta entri sqlite3 pada
  `data/flutter_assets/NativeAssetsManifest.json`. Jika kurang, aplikasi
  menampilkan `InstallationErrorApp` ("Instalasi Kasir POS tidak lengkap") dengan
  daftar file hilang, folder aplikasi, tombol buka folder, dan tombol keluar.
  Pemeriksaan hanya aktif di release Windows, sehingga `flutter run`/`flutter test`
  tidak terpengaruh. Judul jendela menjadi `Kasir POS`.
- `build: add validated Windows ZIP packaging and Inno Setup installer`
  (`b26fe0e`): `tool/package_windows.ps1` membuat
  `build\dist\KasirPOS-<versi>-win64.zip` + `.sha256.txt`, menolak paket tidak
  lengkap, dan menolak file tak dikenal. `installer/kasir_pos.iss` memasang
  per-user ke `%LOCALAPPDATA%\Programs\Kasir POS` tanpa admin;
  `installer/BACA-SAYA.txt` ikut dipaketkan.
- Perbaikan paket: folder `build\windows\...\Release` ternyata tercemar
  `data\skills`, `.agents`, `.claude`, `store-dashboard`, dan `skills-lock.json`
  dari pekerjaan lain. Skrip lama menyalin seluruh `data`, sehingga ZIP dan
  installer memuat `data\skills\frontend-design`. Sekarang skrip hanya menyalin
  `data\app.so`, `data\icudtl.dat`, dan `data\flutter_assets`, dan installer
  memakai daftar file eksplisit. ZIP akhir bersih (22 entri) dan installer tidak
  memuat file tersebut. **Jangan** menambahkan kembali penyalinan `data\*`.
- Inno Setup: `Indonesian.isl` tidak tersedia di Inno Setup 6.7.3, jadi wizard
  memakai bahasa Inggris; catatan ada di `installer/kasir_pos.iss`.

### Verifikasi yang sudah dijalankan

- `dart format --output=none --set-exit-if-changed lib test` → bersih.
- `flutter analyze` → No issues found.
- `flutter test` → 69 test lulus.
- `flutter build windows --release` → sukses.
- `powershell -ExecutionPolicy Bypass -File tool\package_windows.ps1 -SkipBuild -Installer`
  → ZIP + installer sukses; SHA-256 tercatat di file `.sha256.txt`.
- ZIP diekstrak ke folder kosong dan dijalankan: judul `Kasir POS`, katalog tampil.
- Installer diuji silent install (`/VERYSILENT /DIR=...`): layout benar, aplikasi
  berjalan, uninstaller menghapus file aplikasi dan tidak menghapus database
  pengguna di `%APPDATA%`.
- Uji regresi preflight: `sqlite3.dll` dihapus dari folder instalasi → layar
  "Instalasi Kasir POS tidak lengkap" tampil dan menyebut `sqlite3.dll`; tidak ada
  lagi error FFI mentah.
- Belum diuji: PC Windows bersih tanpa Flutter/Visual Studio, SmartScreen pada
  file dari internet, dan penandatanganan.

### Dokumen dan status #5

- Draf `PRIVACY.md` dan `TERMS_OF_SALE.md` ditambahkan (status: draf, belum
  ditinjau hukum). `RELEASE_REQUIREMENTS.md` dan `README.md` diperbarui.
- Masih terbuka dan butuh keputusan pemilik: nama legal penerbit, sertifikat
  code-signing (OV/EV) dan penyimpanan private key, kanal distribusi/update,
  finalisasi legal + yurisdiksi, kanal dukungan, backup di luar perangkat, serta
  uji installer di PC bersih. Jangan menyatakan siap jual sebelum itu selesai.

### Langkah berikutnya

1. Uji ZIP/installer di PC Windows bersih dan catat hasilnya.
2. Putuskan identitas penerbit + sertifikat; aktifkan `SignTool` di
   `installer/kasir_pos.iss` dan tandatangani exe, DLL, installer, uninstaller.
3. Finalkan `PRIVACY.md`/`TERMS_OF_SALE.md`, isi kontak dukungan, dan tetapkan
   backup off-device.
4. Jangan sentuh/commit `skills/`, `_demo_build/`, `_dist/`,
   `MASTER_PROMPT_AI_SOFTWARE_COMPANY.md`. Artefak build ada di `build/`
   (gitignored).

### Keputusan pemilik — 10 Desember 2026 (terbaru: jual pribadi 1 toko)

Keputusan "gratis/freeware" sebelumnya **digantikan** oleh keputusan berikut.
Jangan diubah tanpa instruksi baru.

- **Model distribusi**: penjualan pribadi ke **1 pembeli/1 toko**, lisensi
  perpetual untuk 1 perangkat/toko. Bukan freeware publik. Tidak ada license
  key/aktivasi dan tidak memakai code-signing (tidak ekonomis untuk 1 pembeli).
- **Penjual/pengembang**: Anif Fakturesa Ravael dan Ibnu Abi Zakariya
  (perorangan, Indonesia). Dipakai di `installer/kasir_pos.iss` (AppPublisher),
  `PRIVACY.md`, `TERMS.md`, `INVOICE_TEMPLATE.md`, dan README.
- **Dukungan**: `anipcode@gmail.com` dan `+62 821-3338-581` (WhatsApp).
  Best effort, hari kerja Senin–Jumat 16.00–20.00 WIB.
- **Pembaruan**: manual. Tidak ada update otomatis. Alur: naikkan versi di
  `pubspec.yaml`, build, buat installer, catat changelog, pembeli menjalankan
  installer baru; data `%APPDATA%` tidak dihapus. Pembeli diminta backup dulu.
- **Panduan pengguna**: `installer/BACA-SAYA.txt` **dihapus** dan tidak lagi
  dipaketkan. Panduan pemasangan diserahkan lewat WhatsApp memakai template
  `HANDOVER_WHATSAPP.md` (versi lengkap + singkat). Ini keputusan pemilik;
  jangan menambahkan kembali file panduan ke paket tanpa instruksi.
- **Transaksi**: isi `INVOICE_TEMPLATE.md` (kwitansi), serahkan installer +
  kwitansi, pasang langsung di PC pembeli, buat backup pertama.
- `PRIVACY.md` dan `TERMS.md` sudah diisi (bukan placeholder), tetapi **belum
  ditinjau penasihat hukum**. `TERMS_OF_SALE.md` sudah diganti menjadi
  `TERMS.md` sejak perubahan gratis.
- Status: belum untuk distribusi publik luas; code-signing belum ada, installer
  belum diuji di PC pembeli.

### Artefak terbaru (build 10 Desember 2026, jual pribadi)

- `build\dist\KasirPOS-1.0.0-win64.zip` — SHA-256
  `de90264bd18f42724afab579855c1e4dbbbe9291eea4735ec4607514bea6e795`
  (23 entri; memuat `PRIVACY.md` dan `TERMS.md`, **tanpa** panduan).
- `build\installer\KasirPOS-1.0.0-Setup.exe` — SHA-256
  `8749bb0787bde5bd48526fb0bb519d959739414dfa3804e9f868bec6c90df1b0`
  (CompanyName = nama pengembang; shortcut Ketentuan & Privasi).
- Keduanya **unsigned**; Smart App Control di Windows 11 tetap dapat memblokir.
  Panduan penanganannya ada di `HANDOVER_WHATSAPP.md`.
- Installer diuji silent install + launch (`title=Kasir POS`) + uninstall.

### Langkah berikutnya

1. Uji installer di PC pembeli (Windows bersih) sebelum transaksi selesai.
2. Isi kwitansi dan serahkan bersama installer; kirim panduan WhatsApp.
3. Buat backup pertama dan tunjukkan cara backup berikutnya.
4. Jangan klaim "bebas peringatan Windows" selama artefak belum ditandatangani.
5. Jika nanti dijual ke banyak orang, tinjau ulang code-signing, dokumen, dan
   mekanisme update.

## Update optimasi performa dan kenyamanan — 10 Desember 2026

Status: optimasi kode selesai dan terverifikasi; perubahan **belum di-commit**.
Tetap di branch `fix/release-audit`; jangan menyentuh file/folder untracked yang
sudah dilindungi (`skills/`, `_demo_build/`, `_dist/`, dan
`MASTER_PROMPT_AI_SOFTWARE_COMPANY.md`).

### Perubahan

- Schema 15 menambahkan indeks tanggal transaksi, pembelian, pengeluaran, serta
  indeks foreign key item transaksi. Migrasi versi lama membuat indeks dengan
  `IF NOT EXISTS`; generated Drift schema diperbarui.
- Dashboard hanya memantau transaksi dalam jangkauan grafik (maksimal 12 bulan),
  item transaksi untuk penjualan hari ini, dan pengeluaran bulan ini; nilai dan
  cakupan periode angka tidak diubah.
- Kasir memakai debounce 140 ms untuk ketikan pencarian (input scanner tetap
  langsung diproses), menyimpan formatter Rupiah untuk dipakai ulang, dan
  memakai lookup produk berbasis ID untuk hitung/tampilan keranjang.
- Tes migrasi memeriksa semua indeks performa dibuat saat upgrade.

### Verifikasi sesi ini

- `dart format --output=none --set-exit-if-changed lib test` → bersih.
- `flutter analyze` → No issues found.
- `flutter test` → 69 tes lulus.
- `flutter build windows --release` → sukses; artefak ada di
  `build\windows\x64\runner\Release\flutter_pos.exe`.
- `git diff --check` → bersih.
- Belum ada benchmark FPS/memori pada PC kasir atau dataset historis besar;
  skor performa akhir harus diperlakukan sebagai penilaian kode/verifikasi,
  bukan hasil pengukuran hardware.
- File perubahan kode: `lib/core/database/app_database.dart`,
  `lib/core/database/app_database.g.dart`,
  `lib/features/dashboard/presentation/admin_dashboard.dart`,
  `lib/features/pos/presentation/pos_screen.dart`,
  `test/database_reset_migration_test.dart`, dan `AGENTS.md`.

Belum ada commit. Jangan mengklaim aplikasi siap rilis; verifikasi distribusi dan
uji aksesibilitas manual Windows yang tertulis di atas masih berlaku.


