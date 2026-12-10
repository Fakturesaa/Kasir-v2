# Membuat paket Windows untuk Kasir POS

Skrip ini membuat paket distribusi yang **lengkap** dari hasil
`flutter build windows --release`, lalu (opsional) mengompilasi installer
Inno Setup.

## Pemakaian

```powershell
# Build release + ZIP portabel
powershell -ExecutionPolicy Bypass -File tool\package_windows.ps1

# Memakai hasil build yang sudah ada
powershell -ExecutionPolicy Bypass -File tool\package_windows.ps1 -SkipBuild

# Build + ZIP + installer (butuh Inno Setup)
powershell -ExecutionPolicy Bypass -File tool\package_windows.ps1 -Installer
```

Hasil:

- `build\dist\KasirPOS-<versi>-win64.zip` (paket portabel)
- `build\dist\KasirPOS-<versi>-win64.zip.sha256.txt`
- `build\installer\KasirPOS-<versi>-Setup.exe` (jika `-Installer`)
- `build\installer\KasirPOS-<versi>-Setup.exe.sha256.txt`

Skrip menolak membuat paket jika `sqlite3.dll`, `native_assets.json`, folder
`data\`, atau entri `sqlite3` di `NativeAssetsManifest.json` tidak ada. Ini
mencegah paket setengah jadi seperti kasus error `sqlite3_initialize` di PC lain.

## Installer (Inno Setup)

Instal Inno Setup 6.3 atau lebih baru:

```powershell
winget install --id JRSoftware.InnoSetup -e
```

Skrip installer ada di `installer/kasir_pos.iss`. Installer bersifat
per-user (`%LOCALAPPDATA%\Programs\Kasir POS`), jadi tidak meminta hak
administrator. Uninstaller tidak menghapus database pengguna di
`%APPDATA%\Kasir V2\Kasir POS`.

## Code-signing (belum tersedia)

Build saat ini belum ditandatangani; untuk penjualan pribadi 1 toko, code-signing
tidak dipakai (pasang langsung di PC pembeli). Untuk distribusi luas:

1. Pilih CA dan jenis sertifikat (OV untuk individu, EV untuk badan usaha).
2. Simpan private key di token/HSM, jangan di repository.
3. Tandatangani `flutter_pos.exe`, semua DLL, installer, dan uninstaller
   dengan `signtool` + timestamp.
4. Aktifkan baris `SignTool`/`SignedUninstaller` di `kasir_pos.iss`.
5. Verifikasi:

```powershell
Get-AuthenticodeSignature build\installer\KasirPOS-<versi>-Setup.exe
```

Status lengkap ada di [RELEASE_REQUIREMENTS.md](../RELEASE_REQUIREMENTS.md).
