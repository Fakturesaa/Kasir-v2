# Persyaratan Distribusi Windows

Status: **penjualan pribadi 1 toko (lisensi perpetual), belum untuk distribusi
publik luas**. ZIP dan installer sudah bisa dibuat; nama penjual, kanal
dukungan, ketentuan lisensi, dan kwitansi sudah disiapkan. Code-signing tidak
dipakai untuk transaksi ini; installer belum diuji di PC bersih.

| Area | Kondisi saat ini | Yang harus diputuskan atau dibuktikan | Keputusan saat ini |
|---|---|---|---|
| Model distribusi | Penjualan pribadi ke 1 pembeli/toko. Lisensi perpetual 1 perangkat/toko. Bukan freeware publik. | Tidak ada. | **Ditetapkan** |
| Identitas penjual | Anif Fakturesa Ravael dan Ibnu Abi Zakariya (perorangan, Indonesia), tercantum di installer, `PRIVACY.md`, `TERMS.md`, dan kwitansi. | Tidak ada. | **Ditetapkan** |
| Code-signing | Build, ZIP, dan installer belum ditandatangani; Windows 11 Smart App Control dapat memblokir, SmartScreen memperingatkan penerbit tidak dikenal. | Pasang langsung di PC pembeli dan tangani blokir saat itu, atau beli sertifikat bila distribusi diperluas. | **Tidak dipakai** untuk transaksi ini |
| Installer dan update | `tool/package_windows.ps1` membuat ZIP portabel yang divalidasi lengkap; `installer/kasir_pos.iss` membuat installer Inno Setup per-user. Pembaruan **manual**. | Uji installer di PC pembeli (Windows bersih). Setiap rilis: naikkan versi, buat installer, catat changelog, ingatkan backup. | **Manual — ditetapkan** |
| Privasi dan ketentuan | `PRIVACY.md` dan `TERMS.md` sudah diisi: penjual, kontak, yurisdiksi Indonesia, lisensi 1 toko, refund 7 hari, pembaruan manual. Data disimpan lokal; tidak ada telemetri/jaringan. | Tidak ada review formal; sesuaikan bila model berubah. | **Terisi** |
| Dukungan | Kanal: anipcode@gmail.com dan +62 821-3338-581 (WhatsApp). Best effort, hari kerja 16.00–20.00 WIB. | Tidak ada. | **Ditetapkan** |
| Panduan pengguna | Tidak dipaketkan. Panduan pemasangan dikirim via WhatsApp memakai `HANDOVER_WHATSAPP.md`. | Simpan/pin pesan agar pembeli bisa membuka lagi. | **Ditetapkan** |
| Backup di luar perangkat | Backup SQLite manual bisa dibuat/dipulihkan; belum ada enkripsi backup atau tujuan off-device. | Pembeli menyimpan salinan backup di Drive/flashdisk; penjual mengingatkan saat serah terima. | **Tanggung jawab pembeli** |

## Kemajuan 10 Desember 2026

- Model distribusi: **jual pribadi 1 toko**, bukan freeware publik.
  `TERMS.md` memuat lisensi perpetual 1 perangkat/toko, refund 7 hari, dan
  dukungan best effort. `INVOICE_TEMPLATE.md` disiapkan untuk kwitansi.
- `BACA-SAYA.txt` dihapus dari paket; panduan pemasangan diserahkan melalui
  WhatsApp menggunakan `HANDOVER_WHATSAPP.md` (template lengkap + singkat).
- Paket tetap menyertakan `PRIVACY.md` dan `TERMS.md`, plus shortcut-nya.
- Pencegahan error `sqlite3_initialize`: aplikasi memeriksa kelengkapan bundle
  sebelum membuka database dan menampilkan instruksi bila file hilang.
- Sisa: uji installer di PC pembeli, pastikan backup pertama dibuat, dan
  simpan salinan installer + kwitansi.

## Gate penyerahan

- Pastikan aplikasi terbuka di PC pembeli sebelum transaksi dinyatakan selesai.
- Jangan mengklaim "bebas peringatan Windows" selama artefak belum ditandatangani.
- Jangan menjanjikan update otomatis, backup off-device, atau SLA dukungan.
- Berikan kwitansi dan minta pembeli menyimpan pesan panduan WhatsApp.
