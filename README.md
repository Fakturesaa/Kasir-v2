# Kasir POS (Windows)

![Windows CI](https://github.com/Fakturesaa/Kasir-v2/actions/workflows/windows-ci.yml/badge.svg?branch=main)

Aplikasi kasir (point of sale) desktop untuk toko kecil–menengah, dibangun dengan Flutter dan
SQLite lokal. Semua data disimpan di perangkat, tidak memerlukan server atau koneksi internet.

## Fitur utama

- **Transaksi penjualan**: keranjang, diskon, pajak, pembayaran tunai/QRIS, kembalian, tahan
  (hold) transaksi, refund dengan pengembalian stok, cetak struk 80 mm atau simpan PDF.
- **Produk & kategori**: CRUD produk, harga jual/grosir, stok minimum, gambar produk, impor/ekspor
  CSV dan Excel (dibatasi 10 MiB / 5.000 baris per impor).
- **Stok**: penyesuaian stok dan riwayat pergerakan barang.
- **Supplier & pembelian**: supplier, pembelian langsung, purchase order (draft → menunggu →
  disetujui → diterima), pembayaran utang, retur barang, dan kredit retur yang otomatis dipakai
  pada pembelian berikutnya.
- **Pengeluaran**: pencatatan biaya operasional per kategori.
- **Laporan**: ringkasan periode, penjualan per kategori, laba kotor, produk terlaris, ekspor
  CSV/Excel dan cetak PDF.
- **Keamanan dasar**: akun admin dengan password (PBKDF2) dan lockout 5 menit setelah 5 percobaan
  login gagal; status lockout disimpan di database sehingga menutup dialog atau memulai ulang
  aplikasi tidak meresetnya.
- **Backup & restore**: backup memakai snapshot SQLite konsisten (`VACUUM INTO`), file backup
  divalidasi sebelum dipulihkan.

## Kebutuhan

- Windows 10/11 64-bit.
- [Flutter](https://docs.flutter.dev/get-started/install/windows) **3.44.8** (channel stable).
- Visual Studio 2022 dengan workload **Desktop development with C++** (termasuk Windows 10/11 SDK).

## Menjalankan dari source

```powershell
flutter pub get
flutter run -d windows
```

## Pemeriksaan sebelum commit

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Semua perintah di atas juga dijalankan otomatis oleh CI (`.github/workflows/windows-ci.yml`) pada
setiap push ke `main`/`fix/release-audit` dan pada pull request.

## Build release dan paket portabel

```powershell
flutter build windows --release
```

Hasil build ada di `build\windows\x64\runner\Release\`. Untuk membuat paket portabel, **salin
seluruh isi folder tersebut** (bukan hanya `flutter_pos.exe`), lalu kompres:

```powershell
$target = "dist\flutter_pos-win64"
New-Item -ItemType Directory -Force -Path $target | Out-Null
Copy-Item -Path "build\windows\x64\runner\Release\*" -Destination $target -Recurse -Force
Compress-Archive -Path $target -DestinationPath "dist\flutter_pos-win64.zip" -CompressionLevel Optimal
```

Catatan untuk pengguna paket portabel:

- Ekstrak ke satu folder (misalnya `D:\KasirPos`) lalu jalankan `flutter_pos.exe`. DLL dan folder
  `data\` harus tetap satu folder dengan file `.exe`.
- Build belum ditandatangani (unsigned), jadi Windows SmartScreen bisa menampilkan
  "Windows protected your PC" → **More info → Run anyway**.
- Bila muncul error `VCRUNTIME140.dll` tidak ditemukan, instal **Microsoft Visual C++ 2015–2022
  Redistributable (x64)**.

## Lokasi data dan backup

Database disimpan di folder aplikasi pengguna (bukan di folder hasil build):

```
%APPDATA%\Kasir V2\Kasir POS\kasir_local.sqlite
```

Build lama (sebelum metadata produk diperbarui) memakai folder `%APPDATA%\com.example\flutter_pos`.
Saat aplikasi versi baru pertama kali dijalankan, database lama di folder tersebut **disalin
otomatis** ke lokasi baru bila database baru belum ada.

Gunakan menu **Pengaturan → Backup/Restore** untuk memindahkan data antarkomputer. Jangan menyalin
folder build untuk memindahkan data toko.

## Struktur proyek

```
lib/
  app/            tema dan shell aplikasi
  core/           database (drift/SQLite), util, konstanta
  features/       fitur per domain (kasir, admin, produk, laporan, ...)
  shared/         provider Riverpod dan widget bersama
test/             unit dan widget test
windows/          runner Windows (metadata produk ada di runner/Runner.rc)
```

## Status rilis

Aplikasi **belum siap untuk distribusi publik**. Yang masih terbuka:

1. Pagination/filter SQL untuk riwayat penjualan, pengeluaran, pembelian, dan laporan sudah
   dipush ke `fix/release-audit` (`26559c1`).
2. CI Windows, README, metadata produk Windows, dan migrasi database lama sudah dipush
   (`5bb5865`).
3. Lockout admin persisten (schema 14) sudah dipush (`54ba126`); menutup dialog atau memulai
   ulang aplikasi tidak mereset penghitung percobaan gagal.
4. Audit advisori dependensi, keamanan, dan aksesibilitas masih berlangsung. Pemeriksaan OSV
   menghasilkan nol advisori untuk 120 paket Pub ter-resolve. Work factor PBKDF2 saat ini 310.000
   (kompromi terukur, di bawah 600.000 yang disebut rekomendasi OWASP dalam kode); keyboard dan
   screen reader Windows masih memerlukan verifikasi manual.
5. Persyaratan distribusi eksternal masih terbuka. Rincian status dan keputusan yang diperlukan
   ada di [RELEASE_REQUIREMENTS.md](RELEASE_REQUIREMENTS.md).

Jangan mengklaim aplikasi siap jual atau dipublikasikan sebelum semua hal di atas selesai.
