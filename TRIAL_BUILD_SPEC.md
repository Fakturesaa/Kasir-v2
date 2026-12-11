# Spesifikasi Build Uji Coba Kasir POS

Dokumen ini adalah handoff implementasi untuk AI/kontributor yang akan membuat versi uji coba. Pemilik menyetujui **aplikasi yang sama dengan watermark uji coba**, tanpa batas waktu atau batas transaksi. Jangan mulai implementasi berdasarkan asumsi bahwa trial harus mengunci fitur atau data.

## Keputusan yang sudah disetujui

- Buat **dua build dari basis kode yang sama**: build normal dan build uji coba.
- Build uji coba menampilkan watermark **“UJI COBA”** di seluruh layar aplikasi (kasir, dashboard/admin, setiap halaman/tab, dialog dan overlay aplikasi yang relevan).
- Watermark juga ditambahkan ke hasil cetak/ekspor yang sudah tersedia, sehingga tanda uji coba ikut terbawa pada dokumen yang dihasilkan.
- Fitur dan alur kerja selain penandaan tetap sama dengan build normal. Tidak ada kedaluwarsa, hitung mundur, kuota transaksi, mode baca-saja, aktivasi, atau license key.
- Paket uji coba dibedakan dari paket normal lewat nama file, nama aplikasi/shortcut, dan **AppId installer terpisah**. Pemasangan trial dan penuh tidak boleh saling menimpa.
- Kedua build menggunakan database pengguna yang sama di `%APPDATA%\Kasir V2\Kasir POS\`. Jangan mengubah lokasi, schema, atau isi database hanya untuk mengaktifkan trial. Upgrade trial ke build normal harus mempertahankan data.
- Watermark adalah penanda visual, **bukan perlindungan teknis/DRM**. Jangan menjanjikan bahwa watermark tak dapat dihapus atau bahwa trial tidak bisa dipakai terus-menerus.

## Perilaku yang diharapkan

### Build normal

- Watermark tidak terlihat.
- Judul jendela, nama, dan perilaku paket tetap seperti sekarang: `Kasir POS`.
- Nama artefak dan AppId installer normal tidak berubah.

### Build uji coba

- Tampilkan label tegas **“VERSI UJI COBA”** serta pola watermark **“UJI COBA”** berulang secara diagonal dengan transparansi rendah. Tetap pastikan teks utama, kontrol, tabel, dialog, dan grafik mudah dibaca.
- Tampilkan pada seluruh route/tampilan Flutter, termasuk halaman POS, halaman admin, setiap tab, serta dialog yang dirender di dalam aplikasi. Watermark tidak boleh menangkap klik, menghalangi input keyboard/fokus, atau dibaca berulang sebagai konten oleh screen reader.
- Tambahkan “UJI COBA” yang terlihat pada setiap keluaran cetak/ekspor yang relevan dan telah ada. Audit seluruh jalur cetak/ekspor di kode, termasuk struk/dokumen pembelian/laporan PDF serta ekspor Excel/CSV produk atau laporan. Jangan mengubah nilai, struktur data, rumus, atau isi bisnis dari keluaran tersebut; watermark hanya penandaan.
- Gunakan nama yang jelas, misalnya `Kasir POS (Uji Coba)` pada judul jendela, aplikasi, shortcut, dan wizard installer jika bisa dilakukan tanpa merusak build normal.
- Nama artefak harus terpisah, misalnya:
  - `KasirPOS-<versi>-TRIAL-win64.zip`
  - `KasirPOS-<versi>-TRIAL-Setup.exe`
  - checksum SHA-256 masing-masing dengan nama yang sama-sama menyebut `TRIAL`.

## Rekomendasi desain implementasi

1. Tambahkan satu penanda compile-time, misalnya `const bool kTrialBuild = bool.fromEnvironment('KASIR_TRIAL')`, dengan nilai default `false`. Build trial menggunakan `--dart-define=KASIR_TRIAL=true`; build normal tidak mengirim define.
2. Buat komponen watermark terpusat (mis. `lib/app/trial_watermark.dart`) dan pasang di tingkat aplikasi (`MaterialApp.builder` atau pendekatan setara) agar halaman dan dialog baru tidak mudah terlewat. Komponen visual harus memakai `IgnorePointer` dan dikecualikan dari semantics; jangan menutupi elemen interaktif. Uji kontras/keterbacaan, ukuran layar berbeda, scroll, dialog, dan fokus keyboard.
3. Gunakan helper terpusat untuk menambahkan penandaan pada dokumen hasil cetak/ekspor bila pola implementasi saat ini memungkinkan. Tetap telusuri semua jalur secara eksplisit; overlay layar saja **tidak** menandai PDF/Excel/CSV yang disimpan atau dicetak.
4. Perbarui `tool/package_windows.ps1` agar opsi trial membangun dengan define trial dan menghasilkan nama folder, ZIP, checksum, serta installer yang berbeda. Jangan menghapus atau menimpa artefak varian lain. Pertahankan daftar file paket yang eksplisit dan validasi bundle; **jangan menyalin seluruh folder `data`** karena build dapat berisi file proyek asing.
5. Atur `installer/kasir_pos.iss` untuk dua identitas installer yang berbeda. Gunakan AppId dan direktori instalasi terpisah untuk trial; pertahankan installer normal yang sudah ada. Kedua varian harus tetap memakai lokasi database pengguna yang sama. Uninstall salah satu varian tidak boleh menghapus database.
6. Judul jendela Windows saat ini ditetapkan native di `windows/runner/main.cpp`. Jika judul trial hendak dibedakan, pilih solusi yang benar-benar bekerja pada build Windows dan jangan mengubah judul build normal. Hindari menambah dependency hanya untuk mengganti judul kecuali ada alasan dan review.
7. Jangan menambah tabel/schema, file status trial persisten, logika jam, server aktivasi, kuota, atau penanda trial ke backup. Tidak dibutuhkan untuk keputusan ini.

## File/lokasi yang perlu ditinjau

- `lib/main.dart` dan tema/layout aplikasi untuk overlay global.
- `lib/features/pos/presentation/pos_screen.dart` untuk tampilan kasir serta keluaran terkait POS.
- `lib/features/admin/presentation/management_screens.dart` untuk layar admin, laporan, cetak dan ekspor.
- Seluruh pemanggil generator PDF/Excel/CSV, bukan hanya file di atas; telusuri seluruh `lib/`.
- `tool/package_windows.ps1` untuk build dan nama paket.
- `installer/kasir_pos.iss` untuk AppId, nama aplikasi, jalur instalasi, shortcut, dan keluaran installer.
- `windows/runner/main.cpp` untuk judul jendela native.
- `README.md` dan dokumen handover/penjualan hanya bila perlu menjelaskan cara membedakan dan batasan trial. Jangan membuat klaim legal baru tanpa persetujuan pemilik.

## Kriteria penerimaan

- Build normal dan build trial sama-sama dapat dikompilasi. Build normal tidak menampilkan watermark atau label trial dan artefak normal tetap tersedia.
- Build trial menampilkan watermark di POS, dashboard/admin, halaman/tab, dan dialog yang sesuai; overlay tidak menghalangi klik, input, scroll, fokus, atau navigasi keyboard, serta tidak membacakan watermark berulang oleh screen reader.
- Semua keluaran cetak/ekspor yang sudah ada telah diaudit. Keluaran trial menampilkan tanda “UJI COBA”; keluaran normal tidak. Isi dan total bisnis tetap identik selain penambahan tanda tersebut.
- Checkout, refund, impor/ekspor, pembelian, laporan, backup/restore, login, dan fitur lain tetap berfungsi seperti build normal. Tidak ada limit, tanggal kedaluwarsa, atau data yang dihapus/dikunci.
- Nama ZIP/installer/checksum trial tidak menimpa artefak normal. Installer trial dan normal memiliki identitas berbeda dan dapat dipasang tanpa saling mengganti; keduanya membaca database pengguna yang sama.
- Menghapus salah satu aplikasi tidak menghapus database `%APPDATA%`.
- Uji transisi: buat data dengan trial, tutup/uninstall trial tanpa menghapus data, pasang build normal, lalu verifikasi data yang sama terbaca dan tetap dapat digunakan.
- `dart format`, `flutter analyze`, `flutter test`, build Windows release normal dan trial, validasi paket, serta uji installer/uninstaller lulus. Laporkan dengan jelas jika uji Windows bersih belum tersedia.

## Batasan dan komunikasi ke pembeli

Watermark hanya menunjukkan bahwa paket tersebut adalah versi evaluasi. Karena tidak ada aktivasi, kedaluwarsa, atau pembatasan, pembeli secara teknis dapat terus memakai build trial dengan watermark. Jelaskan batasan ini dengan jujur; jangan menyebutnya sebagai lisensi terkunci atau perlindungan anti-pembajakan. Data trial tetap data pengguna dan tidak boleh dihapus sebagai cara mendorong pembelian.

## Catatan untuk AI pelaksana

Sebelum mengubah kode, periksa status Git dan instruksi `AGENTS.md`. Pertahankan perubahan/untracked yang sudah ada; khususnya jangan mengubah atau memasukkan `skills/`, `_demo_build/`, `_dist/`, atau `MASTER_PROMPT_AI_SOFTWARE_COMPANY.md` ke commit. Kerjakan di branch audit yang benar, perubahan file dibatasi pada kebutuhan fitur ini, jalankan verifikasi, lalu laporkan daftar file/hasil tes dan keterbatasan yang belum diuji. Jangan membuat commit atau push kecuali pemilik memintanya.
