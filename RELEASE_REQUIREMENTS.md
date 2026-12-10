# Persyaratan Distribusi Windows

Status: **belum siap untuk distribusi publik atau penjualan**. ZIP/installer
sudah bisa dibuat, nama penjual dan kanal dukungan sudah ditetapkan, tetapi
artefak belum ditandatangani, belum diuji di PC bersih, dan dokumen legal belum
ditinjau.

| Area | Kondisi saat ini | Yang harus diputuskan atau dibuktikan | Keputusan saat ini |
|---|---|---|---|
| Identitas penerbit | Penjual perorangan: Anif Fakturesa Ravael dan Ibnu Abi Zakariya (Indonesia). Nama sudah dipakai di installer, `PRIVACY.md`, `TERMS_OF_SALE.md`, dan `BACA-SAYA.txt`. | Samakan nama pada sertifikat code-signing dan invoice. Tambahkan alamat lengkap bila diminta CA. | **Ditetapkan** |
| Code-signing | Build, ZIP, dan installer belum ditandatangani; Windows 11 Smart App Control memblokir aplikasi ini (tanpa tombol "Run anyway"), SmartScreen memperingatkan penerbit tidak dikenal. | Pilih CA dan jenis sertifikat (OV untuk perorangan), amankan private key di token/HSM, lalu verifikasi signature dan timestamp pada artefak rilis. | Belum diputuskan — **wajib sebelum dijual** |
| Installer dan update | `tool/package_windows.ps1` membuat ZIP portabel yang divalidasi lengkap; `installer/kasir_pos.iss` membuat installer Inno Setup per-user. Pembaruan dilakukan **manual** (installer baru menimpa program, data `%APPDATA%` tetap). | Uji installer dan ZIP di PC Windows bersih. Untuk setiap rilis: naikkan versi di `pubspec.yaml`, buat installer, publikasikan changelog, dan ingatkan backup. | **Manual — diputuskan** |
| Privasi dan ketentuan jual | `PRIVACY.md` dan `TERMS_OF_SALE.md` sudah diisi penjual, kontak, yurisdiksi Indonesia, lisensi perpetual 1 perangkat/toko, kebijakan refund 7 hari, dan pembaruan manual. Data disimpan lokal; tidak ada telemetri/jaringan. | Mintakan peninjauan hukum dan sesuaikan bila model lisensi/harga berubah. | Terisi; **review hukum belum** |
| Dukungan pengguna | Kanal: anipcode@gmail.com dan +62 821-3338-581 (WhatsApp). Jam respons Senin–Jumat 16.00–20.00 WIB, target 1×24 jam hari kerja. | Pastikan kanal dipantau dan jangan meminta database berisi data pelanggan tanpa enkripsi. | **Ditetapkan** |
| Backup di luar perangkat | Backup SQLite manual bisa dibuat/dipulihkan; belum ada enkripsi backup atau tujuan off-device. | Pilih media/provider, enkripsi dan pengelolaan kunci, frekuensi, retensi, penanggung jawab, serta uji pemulihan berkala. | Belum diputuskan |

## Kemajuan 10 Desember 2026

- Paket distribusi: `tool/package_windows.ps1` (ZIP bersih + SHA-256) dan
  `installer/kasir_pos.iss` (installer per-user, tanpa admin).
- Pencegahan error `sqlite3_initialize`: aplikasi memeriksa kelengkapan bundle
  sebelum membuka database dan menampilkan instruksi bila file hilang.
- Dokumen pengguna: `installer/BACA-SAYA.txt` (dipaketkan) dan README yang
  diperbarui, termasuk cara pindah data antarkomputer dan penanganan blokir
  Smart App Control.
- Legal: `PRIVACY.md`, `TERMS_OF_SALE.md` sudah diisi; masih **bukan nasihat
  hukum** dan belum ditinjau.
- Sisa: code-signing, review hukum, backup off-device, dan uji installer di PC
  bersih.

Item yang memerlukan identitas legal, pembelian sertifikat, kebijakan bisnis,
atau penyedia eksternal tidak dapat dituntaskan dari perubahan kode saja.
Catat keputusan dan bukti verifikasinya di sini sebelum distribusi publik.

## Gate publikasi

- Jangan memublikasikan artefak yang belum ditandatangani sebagai rilis publik.
- Jangan mengiklankan update otomatis, backup off-device, atau dukungan sebelum
  mekanisme dan pemiliknya ditetapkan serta diuji.
- Tinjau isi kebijakan privasi dan ketentuan jual sesuai yurisdiksi sebelum
  menerima data pelanggan melalui penggunaan publik.
