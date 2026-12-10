# Kebijakan Privasi Kasir POS

> **STATUS: DRAF — BELUM DITINJAU HUKUM.**
> Ganti semua teks dalam `[...]`, lalu mintakan peninjauan sesuai yurisdiksi
> sebelum dijual atau dipakai untuk data pelanggan nyata. Dokumen ini bukan
> nasihat hukum.

Berlaku sejak: **[tanggal]**

## 1. Pengendali data

**[Nama penjual / badan usaha]**
[Alamat]
[Email kontak privasi]

## 2. Ringkasan

Kasir POS adalah aplikasi kasir desktop yang berjalan **secara lokal di
komputer pengguna**. Aplikasi tidak memiliki server, tidak mengirim data ke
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
[email kontak privasi].

## 8. Perubahan kebijakan

Perubahan akan dicantumkan pada versi baru aplikasi atau halaman distribusi.
Tanggal berlaku akan diperbarui.

## 9. Kontak

[Email] · [Nomor telepon/WhatsApp, opsional] · [Alamat]
