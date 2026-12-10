# Persyaratan Distribusi Windows

Status: **belum siap untuk distribusi publik atau penjualan**. ZIP/installer
sudah bisa dibuat, tetapi belum ditandatangani, belum diuji di PC bersih, dan
kebijakan legal masih berupa draf.

| Area | Kondisi saat ini | Yang harus diputuskan atau dibuktikan | Keputusan saat ini |
|---|---|---|---|
| Identitas penerbit | Metadata Windows menampilkan `Kasir V2`; nama legal penerbit belum diverifikasi. | Tetapkan nama legal dan negara penerbit yang akan ditampilkan pada sertifikat, installer, dan materi produk. | Belum diputuskan |
| Code-signing | Build, ZIP, dan installer belum ditandatangani; SmartScreen akan memperingatkan penerbit tidak dikenal. | Pilih penerbit/CA dan jenis sertifikat (OV untuk individu, EV untuk badan usaha), amankan private key di token/HSM, lalu verifikasi signature dan timestamp pada artefak rilis. | Belum diputuskan — **wajib sebelum dijual** |
| Installer dan update | `tool/package_windows.ps1` membuat ZIP portabel yang divalidasi lengkap; `installer/kasir_pos.iss` membuat installer Inno Setup per-user. Belum ada update otomatis. | Uji installer dan ZIP di PC Windows bersih, lalu pilih kanal distribusi. Jika update otomatis didukung, tetapkan sumber rilis, verifikasi signature, kebijakan versi, dan rollback. | Alat siap; kanal update belum diputuskan |
| Privasi dan ketentuan jual | Draf `PRIVACY.md` dan `TERMS_OF_SALE.md` tersedia. Data disimpan lokal; tidak ada telemetri/jaringan. Data toko dapat memuat informasi pelanggan. | Isi identitas/yurisdiksi/kontak, tentukan model lisensi dan kebijakan refund, lalu mintakan peninjauan hukum. | Draf siap; finalisasi belum |
| Dukungan pengguna | Belum ada kanal atau cakupan dukungan yang dipublikasikan. | Tetapkan alamat kontak, pemilik dukungan, jam/cakupan respons, serta cara menerima laporan tanpa meminta pengguna mengirim database berisi data pribadi secara tidak aman. | Belum diputuskan |
| Backup di luar perangkat | Backup SQLite manual bisa dibuat/dipulihkan; belum ada enkripsi backup atau tujuan off-device. | Pilih media/provider, enkripsi dan pengelolaan kunci, frekuensi, retensi, penanggung jawab, serta uji pemulihan berkala. | Belum diputuskan |

## Kemajuan 10 Desember 2026

- Paket distribusi: `tool/package_windows.ps1` (ZIP bersih + SHA-256) dan
  `installer/kasir_pos.iss` (installer per-user, tanpa admin).
- Pencegahan error `sqlite3_initialize`: aplikasi memeriksa kelengkapan bundle
  sebelum membuka database dan menampilkan instruksi bila file hilang.
- Dokumen pengguna: `installer/BACA-SAYA.txt` (dipaketkan) dan README yang
  diperbarui, termasuk cara pindah data antarkomputer.
- Draf legal: `PRIVACY.md`, `TERMS_OF_SALE.md` — **bukan nasihat hukum**.
- Sisa: code-signing, identitas legal, kanal dukungan, review hukum, backup
  off-device, dan uji installer di PC bersih.

Item yang memerlukan identitas legal, pembelian sertifikat, kebijakan bisnis,
atau penyedia eksternal tidak dapat dituntaskan dari perubahan kode saja.
Catat keputusan dan bukti verifikasinya di sini sebelum distribusi publik.

## Gate publikasi

- Jangan memublikasikan artefak yang belum ditandatangani sebagai rilis publik.
- Jangan mengiklankan update otomatis, backup off-device, atau dukungan sebelum
  mekanisme dan pemiliknya ditetapkan serta diuji.
- Tinjau isi kebijakan privasi dan ketentuan jual sesuai yurisdiksi sebelum
  menerima data pelanggan melalui penggunaan publik.
