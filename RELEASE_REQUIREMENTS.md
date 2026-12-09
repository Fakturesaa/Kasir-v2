# Persyaratan Distribusi Windows

Status: **belum siap untuk distribusi publik**. Build dan ZIP CI saat ini hanya
untuk review; bukan installer atau kanal update yang didukung.

| Area | Kondisi saat ini | Yang harus diputuskan atau dibuktikan | Keputusan saat ini |
|---|---|---|---|
| Identitas penerbit | Metadata Windows menampilkan `Kasir V2`; nama legal penerbit belum diverifikasi. | Tetapkan nama legal dan negara penerbit yang akan ditampilkan pada sertifikat, installer, dan materi produk. | Belum diputuskan |
| Code-signing | Build belum ditandatangani; README menyebut peringatan SmartScreen mungkin muncul. | Pilih penerbit/CA dan jenis sertifikat, amankan private key di luar repository, lalu verifikasi signature dan timestamp pada artefak rilis. | Belum diputuskan |
| Installer dan update | CI menghasilkan ZIP portabel dengan retensi artefak 14 hari. Tidak ada installer atau mekanisme update yang terkonfigurasi. | Pilih kanal distribusi dan installer. Jika update otomatis didukung, tetapkan sumber rilis, verifikasi signature, kebijakan versi, dan prosedur rollback. | Belum diputuskan |
| Privasi dan ketentuan jual | Data aplikasi disimpan pada SQLite lokal; tidak ditemukan integrasi jaringan/telemetri pada kode aplikasi. Data toko dapat memuat informasi pelanggan. | Tentukan yurisdiksi dan pihak pengendali data; siapkan kebijakan privasi dan ketentuan jual yang ditinjau secara hukum, termasuk tujuan, retensi, ekspor/penghapusan, dan penanganan backup. | Belum diputuskan |
| Dukungan pengguna | Belum ada kanal atau cakupan dukungan yang dipublikasikan. | Tetapkan alamat kontak, pemilik dukungan, jam/cakupan respons, serta cara menerima laporan tanpa meminta pengguna mengirim database yang berisi data pribadi secara tidak aman. | Belum diputuskan |
| Backup di luar perangkat | Backup SQLite dapat dibuat dan dipulihkan secara manual; tidak ada enkripsi backup atau tujuan penyimpanan di luar perangkat yang dikonfigurasi. | Pilih media/provider, enkripsi dan pengelolaan kunci, frekuensi, retensi, penanggung jawab, serta uji pemulihan berkala. | Belum diputuskan |

Item yang memerlukan identitas legal, pembelian sertifikat, kebijakan bisnis,
atau penyedia eksternal tidak dapat dituntaskan dari perubahan kode saja.
Catat keputusan dan bukti verifikasinya di sini sebelum distribusi publik.

## Gate publikasi

- Jangan memublikasikan artefak yang belum ditandatangani sebagai rilis publik.
- Jangan mengiklankan update otomatis, backup off-device, atau dukungan sebelum
  mekanisme dan pemiliknya ditetapkan serta diuji.
- Tinjau isi kebijakan privasi dan ketentuan jual sesuai yurisdiksi sebelum
  menerima data pelanggan melalui penggunaan publik.
