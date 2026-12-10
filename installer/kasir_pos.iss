; Skrip Inno Setup untuk Kasir POS (Windows x64).
;
; Kompilasi:
;   powershell -ExecutionPolicy Bypass -File tool\package_windows.ps1 -Installer
;
; Aplikasi gratis (freeware); AppPublisher sudah diisi nama pengembang.
; Perbarui AppPublisher bila pengembang berganti.
; Build harus sudah dibuat: flutter build windows --release

#define MyAppName "Kasir POS"
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#define MyAppPublisher "Anif Fakturesa Ravael dan Ibnu Abi Zakariya"
#define MyAppExeName "flutter_pos.exe"
#define MyAppId "{{D3B1B7F2-6C1E-4A55-9B0E-2E7F3A9C5D41}"

; Inno Setup belum menyediakan Indonesian.isl resmi, jadi wizard memakai
; bahasa Inggris. Tambahkan file terjemahan di folder installer/ lalu isi
; [Languages] jika ingin wizard berbahasa Indonesia.

[Setup]
AppId={#MyAppId}
AppName={#MyAppName}
AppVersion={#AppVersion}
AppVerName={#MyAppName} {#AppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\build\installer
OutputBaseFilename=KasirPOS-{#AppVersion}-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
; Aktifkan setelah sertifikat code-signing tersedia:
; SignTool=signtool sign /fd sha256 /tr http://timestamp.digicert.com /td sha256 $f
; SignedUninstaller=yes

[Tasks]
Name: "desktopicon"; Description: "Buat shortcut di Desktop"; GroupDescription: "Shortcut:"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\flutter_pos.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\native_assets.json"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\data\app.so"; DestDir: "{app}\data"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\data\icudtl.dat"; DestDir: "{app}\data"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\data\flutter_assets\*"; DestDir: "{app}\data\flutter_assets"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "BACA-SAYA.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\PRIVACY.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\TERMS.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Panduan Singkat"; Filename: "{app}\BACA-SAYA.txt"
Name: "{group}\Ketentuan Penggunaan"; Filename: "{app}\TERMS.md"
Name: "{group}\Kebijakan Privasi"; Filename: "{app}\PRIVACY.md"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Jalankan {#MyAppName}"; Flags: nowait postinstall skipifsilent

; Catatan: uninstaller tidak menghapus data pengguna di
; %APPDATA%\Kasir V2\Kasir POS. Hapus manual bila data memang ingin dihapus.
