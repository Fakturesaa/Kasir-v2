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

## Build release, paket portabel, dan installer

```powershell
# Build release + ZIP portabel yang divalidasi lengkap
powershell -ExecutionPolicy Bypass -File tool\package_windows.ps1

# Build + ZIP + installer (butuh Inno Setup 6.3+)
powershell -ExecutionPolicy Bypass -File tool\package_windows.ps1 -Installer
```

Hasil:

- `build\dist\KasirPOS-<versi>-win64.zip` dan `.sha256.txt`
- `build\installer\KasirPOS-<versi>-Setup.exe` dan `.sha256.txt` (dengan `-Installer`)

Skrip menolak membuat paket bila `sqlite3.dll`, `native_assets.json`, folder `data\`, atau entri
`sqlite3` di `NativeAssetsManifest.json` tidak ada. Ini mencegah paket setengah jadi. Detail
installer dan code-signing ada di [installer/README.md](installer/README.md).

Catatan untuk pengguna:

- Ekstrak **seluruh** isi ZIP ke satu folder (misalnya `D:\KasirPos`), lalu jalankan
  `flutter_pos.exe` dari folder itu. Jangan memindahkan hanya file `.exe`; DLL dan folder `data\`
  harus tetap satu folder.
- Bila folder tidak lengkap, aplikasi sekarang menampilkan layar **"Instalasi Kasir POS tidak
  lengkap"** beserta daftar file yang hilang, bukan error teknis `sqlite3_initialize`.
- Build belum ditandatangani (unsigned), jadi Windows SmartScreen bisa menampilkan
  "Windows protected your PC" → **More info → Run anyway**.
- Bila antivirus menghapus `sqlite3.dll`, tambahkan folder aplikasi ke pengecualian lalu ekstrak
  ulang.
- Bila muncul error `VCRUNTIME140.dll` tidak ditemukan, instal **Microsoft Visual C++ 2015–2022
  Redistributable (x64)**.

## Lokasi data dan backup

Database disimpan di folder aplikasi pengguna (bukan di folder hasil build):

```
%APPDATA%\Kasir V2\Kasir POS\kasir_local.sqlite
```

Build lama (sebelum metadata produk diperbarui) memakai folder `%APPDATA%\com.example\flutter_pos`.
Saat aplikasi versi baru pertama kali dijalankan, database lama di folder tersebut **disalin
otomatis** ke lokasi baru bila database baru belum ada. Penyalinan ini hanya terjadi di komputer
yang sama.

**Pindah data ke komputer lain:**

1. Di komputer lama: **Pengaturan → Backup Database**. File backup ada di
   `Documents\kasir_backup.sqlite`.
2. Salin file tersebut ke folder `Documents` komputer baru.
3. Di komputer baru: **Pengaturan → Restore Database**. Aplikasi menutup diri setelah restore.
4. Alternatif manual: tutup aplikasi, lalu salin `kasir_local.sqlite` (beserta `-wal`/`-shm` bila
   ada) ke `%APPDATA%\Kasir V2\Kasir POS\`.

Jangan menyalin folder build untuk memindahkan data toko. Backup tidak dienkripsi oleh aplikasi;
simpan di media yang aman.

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

Aplikasi **belum siap untuk distribusi publik secara luas**. Yang masih terbuka:

1. Pagination/filter SQL untuk riwayat penjualan, pengeluaran, pembelian, dan laporan sudah
   dipush ke `fix/release-audit` (`26559c1`).
2. CI Windows, README, metadata produk Windows, dan migrasi database lama sudah dipush
   (`5bb5865`).
3. Lockout admin persisten (schema 14) sudah dipush (`54ba126`); menutup dialog atau memulai
   ulang aplikasi tidak mereset penghitung percobaan gagal.
4. Audit advisori dependensi, keamanan, dan aksesibilitas sudah dikerjakan
   (`aca2e54`, `cfca2cd`, `eced473`). Pemeriksaan OSV menghasilkan nol advisori
   untuk paket Pub ter-resolve. Keyboard, screen reader, forced colors, dan zoom
   pada Windows masih memerlukan verifikasi manual.
5. Distribusi disiapkan untuk **penjualan pribadi 1 toko**: skrip paket ZIP +
   installer Inno Setup, `TERMS.md`, `PRIVACY.md`, template kwitansi, dan
   template serah terima WhatsApp. Code-signing tidak dipakai untuk transaksi
   ini. Yang masih terbuka: uji installer di PC bersih dan backup off-device.
   Rincian ada di [RELEASE_REQUIREMENTS.md](RELEASE_REQUIREMENTS.md).

Jangan mengklaim aplikasi "bebas peringatan Windows" atau siap dipublikasikan secara luas
sebelum semua hal di atas selesai.

## Pengembang, dukungan, dan pembaruan

- Lisensi: **1 perangkat/1 toko, perpetual** (lihat [TERMS.md](TERMS.md)).
- Pengembang: **Anif Fakturesa Ravael dan Ibnu Abi Zakariya**.
- Dukungan: **anipcode@gmail.com** · **+62 821-3338-581** (WhatsApp), best effort.
- Pembaruan bersifat **manual**: unduh installer versi baru dari pengembang, backup
  database, lalu jalankan installer. Tidak ada pembaruan otomatis.
- Kebijakan privasi: [PRIVACY.md](PRIVACY.md). Ketentuan lisensi: [TERMS.md](TERMS.md).
- Template transaksi: [INVOICE_TEMPLATE.md](INVOICE_TEMPLATE.md); panduan serah
  terima via WhatsApp: [HANDOVER_WHATSAPP.md](HANDOVER_WHATSAPP.md).

## Sebelum menyerahkan aplikasi

1. ~~Tetapkan nama pengembang~~ → sudah: Anif Fakturesa Ravael dan Ibnu Abi
   Zakariya (tercantum di installer, `PRIVACY.md`, dan `TERMS.md`).
2. Code-signing **tidak wajib** untuk penjualan pribadi; pasang langsung di PC
   pembeli dan tangani blokir Smart App Control saat itu.
3. Isi **kwitansi** dan serahkan bersama installer.
4. ~~Sediakan kanal dukungan~~ → sudah: anipcode@gmail.com dan +62 821-3338-581.
5. Tunjukkan cara **backup** dan simpan salinan di luar perangkat.
6. Uji installer di PC pembeli (Windows bersih) sebelum transaksi selesai.

Tanpa code-signing, Windows dapat menampilkan peringatan penerbit tidak dikenal
(SmartScreen) atau memblokir aplikasi (Smart App Control). Panduan penanganannya
ada di [HANDOVER_WHATSAPP.md](HANDOVER_WHATSAPP.md).
