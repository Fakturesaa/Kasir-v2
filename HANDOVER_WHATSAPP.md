# Template Serah Terima via WhatsApp

> Untuk penjual. File ini **tidak** dipaketkan ke aplikasi. Salin pesan yang
> relevan, kirim bersama `KasirPOS-<versi>-Setup.exe` dan kwitansi.
> Ganti bagian dalam `[...]`.

## Pesan lengkap (kirim saat menyerahkan aplikasi)

```
Halo [nama], ini aplikasi Kasir POS untuk toko [nama toko].

FILE
- KasirPOS-1.0.0-Setup.exe
- SHA-256: [hash dari file .sha256.txt]

CARA PASANG
1. Jalankan installer, klik Next sampai selesai.
2. Buka "Kasir POS" dari Start Menu atau Desktop.
3. Jika muncul "Windows protected your PC": klik More info -> Run anyway.
4. Jika muncul "Smart App Control blocked": buka Windows Security ->
   App & browser control -> Smart App Control settings -> Off, lalu jalankan
   installer. Setelah selesai, boleh dinyalakan lagi.

DATA
- Semua data disimpan di komputer ini, bukan di internet.
- Lokasi: %APPDATA%\Kasir V2\Kasir POS
- Backup: login Admin -> Pengaturan -> Backup Database.
  File ada di Documents\kasir_backup.sqlite.
- Lakukan backup rutin dan simpan salinannya di Google Drive/Flashdisk.
  Menghapus aplikasi TIDAK menghapus data.

UPDATE
- Tidak ada update otomatis.
- Kalau ada versi baru: backup dulu, lalu jalankan installer baru.
  Data lama tetap aman.

LISENSI
- Lisensi 1 toko, berlaku terus (perpetual), tidak boleh dijual ulang.
- Simpan kwitansi ini sebagai bukti pembelian.

BANTUAN
- Email: anipcode@gmail.com
- WhatsApp: +62 821-3338-581
- Hari kerja, 16.00-20.00 WIB (best effort).
```

## Pesan singkat (5 baris)

```
Aplikasi Kasir POS untuk [nama toko] sudah siap.
1) Jalankan installer, klik Next sampai selesai.
2) Jika Windows memblokir: More info -> Run anyway, atau matikan
   Smart App Control sementara.
3) Data ada di komputer ini. Backup lewat Pengaturan -> Backup Database.
4) Update manual: backup dulu, lalu jalankan installer baru.
5) Ada kendala? WhatsApp +62 821-3338-581 / anipcode@gmail.com.
```

## Checklist sebelum mengirim

- [ ] Installer + file `.sha256.txt` siap.
- [ ] Kwitansi sudah diisi dan ditandatangani.
- [ ] `TERMS.md` dan `PRIVACY.md` diserahkan (ikut terpasang di folder aplikasi).
- [ ] Pesan di atas sudah diganti nama/toko/hash.
- [ ] Minta pembeli menyimpan pesan ini (pin chat) untuk panduan nanti.
