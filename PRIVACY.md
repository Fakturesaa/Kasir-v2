# Kebijakan Privasi Kasir POS

Berlaku sejak: **10 Desember 2026**

> Catatan: dokumen ini menjelaskan cara kerja aplikasi saat ini, tetapi belum
> ditinjau oleh penasihat hukum. Sesuaikan bila diperlukan sebelum dipakai untuk
> data pelanggan dalam skala besar.

## 1. Pengembang dan pengendali data

**Anif Fakturesa Ravael dan Ibnu Abi Zakariya** (perorangan)
Indonesia

Kontak: **anipcode@gmail.com** · **+62 821-3338-581**
Alamat lengkap dapat diminta melalui kontak tersebut.

## 2. Ringkasan

Kasir POS adalah aplikasi kasir desktop **gratis** yang berjalan **secara lokal
di komputer pengguna**. Aplikasi tidak memiliki server, tidak mengirim data ke
internet, dan tidak memiliki telemetri atau iklan.

## 3. Data yang disimpan

Aplikasi dapat menyimpan data berikut di perangkat pengguna:

- pengaturan toko (nama, alamat, telepon, pajak);
- data produk, kategori, harga, stok, dan foto produk;
- transaksi penjualan, item transaksi, diskon, pajak, pembayaran, dan refund;
- transaksi tertahan (hold), pengeluaran, supplier, pembelian, dan kredit;
- catatan yang diketik pengguna, yang **dapat berisi data pelanggan**;
- akun admin: username, salt, dan hash password (PBKDF2, bukan password asli).

Aplikasi **tidak** mengumpulkan: lokasi, kontak, riwayat penjelajahan, iklan,
atau data analitik.

## 4. Lokasi penyimpanan

- Database: `%APPDATA%\Kasir V2\Kasir POS\kasir_local.sqlite`
- Foto produk: folder `product_images` di folder Documents pengguna
- Backup manual: `Documents\kasir_backup.sqlite`
- File backup sebelum restore: `Documents\kasir_before_restore_<waktu>.sqlite`

Data berada di komputer pengguna dan tunduk pada keamanan akun Windows serta
kebijakan cadangan/cloud yang pengguna pilih sendiri.

## 5. Backup dan keamanan

- Backup dibuat manual oleh pengguna dan **tidak dienkripsi oleh aplikasi**.
  Simpan backup di media yang aman; pertimbangkan enkripsi tambahan.
- Database lokal juga tidak dienkripsi. Gunakan akun Windows yang dilindungi
  password dan aktifkan enkripsi disk (mis. BitLocker) bila diperlukan.
- Aplikasi membatasi percobaan login admin, tetapi keamanan fisik perangkat
  tetap menjadi tanggung jawab pengguna.

## 6. Retensi dan penghapusan

Data disimpan sampai pengguna menghapusnya. Menghapus aplikasi **tidak**
menghapus database. Untuk menghapus data:

1. Tutup aplikasi.
2. Hapus folder `%APPDATA%\Kasir V2\Kasir POS`.
3. Hapus backup dan foto produk bila ada.
4. Kosongkan Recycle Bin.

## 7. Hak pengguna

Pengguna dapat melihat dan mengekspor data melalui menu laporan (CSV/Excel/PDF),
serta menghapus data seperti di atas. Pertanyaan lain dapat dikirim ke
**anipcode@gmail.com**.

## 8. Pembaruan aplikasi

Pembaruan dilakukan **secara manual**: pengguna mengunduh installer versi baru
dari kanal distribusi resmi, lalu menjalankannya. Aplikasi tidak memeriksa atau
mengirim data pembaruan secara otomatis. Data pada `%APPDATA%` tidak dihapus
oleh proses pembaruan.

## 9. Perubahan kebijakan

Perubahan akan dicantumkan pada versi baru aplikasi atau halaman distribusi.
Tanggal berlaku akan diperbarui.

## 10. Kontak

**anipcode@gmail.com** · **+62 821-3338-581**
