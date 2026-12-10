param(
  [switch]$SkipBuild,
  [switch]$Installer
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

function Find-Iscc {
  $command = Get-Command iscc.exe -ErrorAction SilentlyContinue
  if ($command) { return $command.Source }
  $candidates = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
  )
  foreach ($candidate in $candidates) {
    if ($candidate -and (Test-Path $candidate)) { return $candidate }
  }
  return $null
}

try {
  if (-not $SkipBuild) {
    Write-Host 'Membangun Windows release...'
    & flutter build windows --release
    if ($LASTEXITCODE -ne 0) { throw 'flutter build windows --release gagal.' }
  }

  $release = Join-Path $root 'build\windows\x64\runner\Release'
  if (-not (Test-Path $release)) {
    throw "Folder release tidak ditemukan: $release. Jalankan build terlebih dahulu."
  }

  $versionMatch = Select-String -Path (Join-Path $root 'pubspec.yaml') `
    -Pattern '^version:\s*([0-9]+(?:\.[0-9]+)*)' | Select-Object -First 1
  if (-not $versionMatch) { throw 'Versi tidak ditemukan di pubspec.yaml.' }
  $version = $versionMatch.Matches[0].Groups[1].Value

  $dist = Join-Path $root 'build\dist'
  $folderName = 'KasirPOS-win64'
  $target = Join-Path $dist $folderName
  if (Test-Path $target) { Remove-Item $target -Recurse -Force }
  New-Item -ItemType Directory -Path $target -Force | Out-Null

  # Salin hanya file yang memang bagian dari aplikasi. Folder build kadang
  # berisi file proyek lain; jangan ikutkan ke paket distribusi.
  $topLevel = @('flutter_pos.exe', 'flutter_windows.dll', 'sqlite3.dll', 'native_assets.json')
  foreach ($name in $topLevel) {
    $source = Join-Path $release $name
    if (-not (Test-Path $source)) { throw "File wajib tidak ada di build: $name" }
    Copy-Item $source (Join-Path $target $name) -Force
  }
  Get-ChildItem $release -Filter *.dll -File | ForEach-Object {
    if ($topLevel -notcontains $_.Name) {
      Copy-Item $_.FullName (Join-Path $target $_.Name) -Force
    }
  }
  # Hanya isi folder data yang memang dihasilkan Flutter. Folder build bisa
  # tercemar file proyek lain (mis. skills/), dan file seperti itu tidak boleh
  # ikut terdistribusi.
  $dataTarget = Join-Path $target 'data'
  New-Item -ItemType Directory -Path $dataTarget -Force | Out-Null
  foreach ($name in @('app.so', 'icudtl.dat')) {
    $source = Join-Path $release "data\$name"
    if (-not (Test-Path $source)) { throw "File wajib tidak ada di build: data\$name" }
    Copy-Item $source (Join-Path $dataTarget $name) -Force
  }
  Copy-Item (Join-Path $release 'data\flutter_assets') (Join-Path $dataTarget 'flutter_assets') -Recurse -Force
  Copy-Item (Join-Path $root 'installer\BACA-SAYA.txt') (Join-Path $target 'BACA-SAYA.txt') -Force
  Copy-Item (Join-Path $root 'PRIVACY.md') (Join-Path $target 'PRIVACY.md') -Force
  Copy-Item (Join-Path $root 'TERMS.md') (Join-Path $target 'TERMS.md') -Force

  # Tolak paket yang memuat file tak dikenal (mis. sisa folder proyek lain).
  $allowedTopLevel = @('flutter_pos.exe', 'flutter_windows.dll', 'sqlite3.dll', 'native_assets.json', 'BACA-SAYA.txt', 'PRIVACY.md', 'TERMS.md', 'data', 'pdfium.dll', 'printing_plugin.dll', 'file_selector_windows_plugin.dll')
  $unexpected = Get-ChildItem $target -Force | Where-Object { $allowedTopLevel -notcontains $_.Name } | Select-Object -ExpandProperty Name
  if ($unexpected) {
    throw "Paket memuat file tak diharapkan: $($unexpected -join ', ')"
  }

  $required = @(
    'flutter_pos.exe',
    'flutter_windows.dll',
    'sqlite3.dll',
    'native_assets.json',
    'data\app.so',
    'data\icudtl.dat',
    'data\flutter_assets\NativeAssetsManifest.json'
  )
  $missing = @()
  foreach ($relative in $required) {
    if (-not (Test-Path (Join-Path $target $relative))) { $missing += $relative }
  }
  if ($missing.Count -gt 0) {
    throw "Paket tidak lengkap: $($missing -join ', ')"
  }

  $manifestPath = Join-Path $target 'data\flutter_assets\NativeAssetsManifest.json'
  $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
  $assetNames = $manifest.'native-assets'.windows_x64.PSObject.Properties.Name
  if ($assetNames -notcontains 'package:sqlite3/src/ffi/libsqlite3.g.dart') {
    throw 'NativeAssetsManifest.json tidak memuat entri sqlite3.'
  }

  $zip = Join-Path $dist "KasirPOS-$version-win64.zip"
  if (Test-Path $zip) { Remove-Item $zip -Force }
  Compress-Archive -Path $target -DestinationPath $zip -CompressionLevel Optimal
  $hash = (Get-FileHash -Path $zip -Algorithm SHA256).Hash.ToLowerInvariant()
  "$hash  $(Split-Path -Leaf $zip)" | Set-Content -Path "$zip.sha256.txt" -Encoding ASCII

  Write-Host "ZIP portabel : $zip"
  Write-Host "SHA-256      : $hash"

  if ($Installer) {
    $iscc = Find-Iscc
    if (-not $iscc) {
      throw 'Inno Setup (ISCC.exe) tidak ditemukan. Instal dengan: winget install --id JRSoftware.InnoSetup -e'
    }
    & $iscc "/DAppVersion=$version" (Join-Path $root 'installer\kasir_pos.iss')
    if ($LASTEXITCODE -ne 0) { throw 'Kompilasi installer gagal.' }

    $setup = Join-Path $root "build\installer\KasirPOS-$version-Setup.exe"
    if (-not (Test-Path $setup)) { throw "Installer tidak dihasilkan: $setup" }
    $setupHash = (Get-FileHash -Path $setup -Algorithm SHA256).Hash.ToLowerInvariant()
    "$setupHash  $(Split-Path -Leaf $setup)" | Set-Content -Path "$setup.sha256.txt" -Encoding ASCII
    Write-Host "Installer    : $setup"
    Write-Host "SHA-256      : $setupHash"
  }
}
finally {
  Pop-Location
}
