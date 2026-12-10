# Persyaratan Distribusi Windows

Status: **gratis (freeware), belum siap didistribusikan secara luas**. ZIP dan
installer sudah bisa dibuat; nama pengembang, kanal dukungan, dan ketentuan
penggunaan sudah ditetapkan. Artefak belum ditandatangani (Smart App Control
masih memblokir), belum diuji di PC bersih, dan dokumen belum ditinjau.

| Area | Kondisi saat ini | Yang harus diputuskan atau dibuktikan | Keputusan saat ini |
|---|---|---|---|
| Model distribusi | Gratis untuk pribadi maupun usaha/toko komersial; kode tertutup (freeware). Tidak ada harga, lisensi berbayar, atau refund. | Tidak ada. | **Gratis — ditetapkan** |
| Identitas pengembang | Anif Fakturesa Ravael dan Ibnu Abi Zakariya (perorangan, Indonesia), tercantum di installer, `PRIVACY.md`, `TERMS.md`, dan `BACA-SAYA.txt`. | Samakan nama pada sertifikat code-signing bila nanti tersedia. | **Ditetapkan** |
| Code-signing | Build, ZIP, dan installer belum ditandatangani; Windows 11 Smart App Control memblokir aplikasi ini (tanpa tombol "Run anyway"), SmartScreen memperingatkan penerbit tidak dikenal. | Bila ingin distribusi luas: pilih CA dan sertifikat OV, amankan private key, lalu verifikasi signature dan timestamp. | **Sangat disarankan**; belum ada |
| Installer dan update | `tool/package_windows.ps1` membuat ZIP portabel yang divalidasi lengkap; `installer/kasir_pos.iss` membuat installer Inno Setup per-user. Pembaruan **manual**: installer baru menimpa program, data `%APPDATA%` tetap. | Uji installer dan ZIP di PC Windows bersih. Setiap rilis: naikkan versi di `pubspec.yaml`, buat installer, publikasikan changelog, ingatkan backup. | **Manual — ditetapkan** |
| Privasi dan ketentuan | `PRIVACY.md` dan `TERMS.md` sudah diisi: pengembang, kontak, yurisdiksi Indonesia, lisensi gratis, dukungan best effort, pembaruan manual. Data disimpan lokal; tidak ada telemetri/jaringan. | Tinjau dokumen bila aplikasi dipakai untuk data pelanggan nyata dalam skala besar. | Terisi; **belum ditinjau** |
| Dukungan | Kanal: anipcode@gmail.com dan +62 821-3338-581 (WhatsApp). Best effort, hari kerja 16.00–20.00 WIB. | Pastikan kanal dipantau; jangan meminta database berisi data pelanggan tanpa enkripsi. | **Ditetapkan** |
| Backup di luar perangkat | Backup SQLite manual bisa dibuat/dipulihkan; belum ada enkripsi backup atau tujuan off-device. | Pilih media/provider, enkripsi dan pengelolaan kunci, frekuensi, retensi, penanggung jawab, serta uji pemulihan berkala. | Belum diputuskan |

## Kemajuan 10 Desember 2026

- Model distribusi diubah menjadi **gratis** (freeware, kode tertutup) atas
  keputusan pemilik. `TERMS_OF_SALE.md` diganti menjadi `TERMS.md` (Ketentuan
  Penggunaan); harga, invoice, dan refund dihapus.
- Paket distribusi: `tool/package_windows.ps1` (ZIP bersih + SHA-256) dan
  `installer/kasir_pos.iss` (installer per-user, tanpa admin).
- Pencegahan error `sqlite3_initialize`: aplikasi memeriksa kelengkapan bundle
  sebelum membuka database dan menampilkan instruksi bila file hilang.
- Dokumen pengguna: `installer/BACA-SAYA.txt` (dipaketkan) dan README yang
  diperbarui, termasuk cara pindah data antarkomputer, penanganan blokir Smart
  App Control, dan alur pembaruan manual.
- Sisa: code-signing, review dokumen, backup off-device, dan uji installer di PC
  bersih.

Item yang memerlukan pembelian sertifikat, kebijakan bisnis, atau penyedia
eksternal tidak dapat dituntaskan dari perubahan kode saja.
Catat keputusan dan bukti verifikasinya di sini sebelum distribusi luas.

## Gate publikasi

- Jangan mengklaim aplikasi "bebas peringatan Windows" selama artefak belum
  ditandatangani.
- Jangan mengiklankan update otomatis, backup off-device, atau SLA dukungan
  sebelum mekanisme dan pemiliknya ditetapkan serta diuji.
- Tinjau `PRIVACY.md` dan `TERMS.md` sebelum menerima data pelanggan melalui
  penggunaan publik dalam skala besar.
