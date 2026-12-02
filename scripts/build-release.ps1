# Sofra - build za predaju: release APK + Windows Release folder, upakovani u fit-build-gggg-mm-dd.zip (bez .env).
#
# Pokretanje (iz bilo kojeg foldera):  powershell -File scripts/build-release.ps1
# Preduslovi: Flutter, Visual Studio sa "Desktop development with C++", Android SDK (Platform 35) i NDK (vidi README.md).
#
# Skripta staje s jasnom greskom cim bilo koji korak ne prodje i ne ostavlja polovican zip: arhiva se prvo pravi pod privremenim
# imenom, a preimenuje se tek kad je provjereno da sadrzi APK i Windows aplikaciju i da u njoj nema .env.
$ErrorActionPreference = "Stop"

$root    = Resolve-Path (Join-Path $PSScriptRoot "..")
$date    = Get-Date -Format "yyyy-MM-dd"
$zipName = "fit-build-$date.zip"
$zipPath = Join-Path $root $zipName
$tmpZip  = Join-Path $root "tmp-$zipName"
$stage   = Join-Path $root "release-stage"

$apkSource     = Join-Path $root "sofra_mobile/build/app/outputs/flutter-apk/app-release.apk"
$windowsSource = Join-Path $root "sofra_desktop/build/windows/x64/runner/Release"

# Nativne komande ne bacaju izuzetak same od sebe - kod izlaza se provjerava izricito.
function Invoke-Step {
    param([string]$Title, [string]$WorkingDirectory, [scriptblock]$Command)
    Write-Host "== $Title ==" -ForegroundColor Cyan
    Push-Location $WorkingDirectory
    try {
        & $Command
        if ($LASTEXITCODE -ne 0) { throw "Korak '$Title' nije uspio (izlazni kod $LASTEXITCODE)." }
    }
    finally {
        Pop-Location
    }
}

function Remove-IfExists([string]$Path) {
    if (Test-Path $Path) { Remove-Item $Path -Recurse -Force }
}

try {
    Remove-IfExists $tmpZip
    Remove-IfExists $stage

    Invoke-Step "Mobilna: flutter clean" (Join-Path $root "sofra_mobile") { flutter clean }
    Invoke-Step "Mobilna: APK (API = http://10.0.2.2:5000)" (Join-Path $root "sofra_mobile") {
        flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:5000
    }
    if (-not (Test-Path $apkSource)) { throw "APK nije napravljen: $apkSource" }

    Invoke-Step "Desktop: flutter clean" (Join-Path $root "sofra_desktop") { flutter clean }
    Invoke-Step "Desktop: Windows (API = http://localhost:5000)" (Join-Path $root "sofra_desktop") {
        flutter build windows --release --dart-define=API_BASE_URL=http://localhost:5000
    }
    if (-not (Test-Path (Join-Path $windowsSource "sofra_desktop.exe"))) { throw "Windows aplikacija nije napravljena: $windowsSource" }

    Write-Host "== ZIP ==" -ForegroundColor Cyan
    $apkStage = Join-Path $stage "sofra_mobile/build/app/outputs/flutter-apk"
    $winStage = Join-Path $stage "sofra_desktop/build/windows/x64/runner"
    New-Item -ItemType Directory -Path $apkStage, $winStage | Out-Null
    Copy-Item $apkSource $apkStage
    Copy-Item $windowsSource (Join-Path $winStage "Release") -Recurse

    Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $tmpZip

    # Provjera sadrzaja arhive prije nego sto dobije konacno ime.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::OpenRead($tmpZip)
    try {
        $names = $archive.Entries | ForEach-Object { $_.FullName }
    }
    finally {
        $archive.Dispose()
    }
    if (-not ($names | Where-Object { $_ -like "*app-release.apk" })) { throw "Arhiva ne sadrzi app-release.apk." }
    if (-not ($names | Where-Object { $_ -like "*sofra_desktop.exe" })) { throw "Arhiva ne sadrzi sofra_desktop.exe." }
    if ($names | Where-Object { $_ -match "(^|[\\/])\.env($|[\\/])" -or $_ -like "*.env-tajne*" }) { throw "Arhiva sadrzi .env - prekinuto." }

    Remove-IfExists $zipPath
    Move-Item $tmpZip $zipPath
    $sizeMb = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)
    Write-Host "Kreirano: $zipPath ($sizeMb MB). Ne sadrzi .env. Provjeri APK u AVD-u i .exe na Windowsu prije release-a." -ForegroundColor Green
}
catch {
    Write-Host "GRESKA: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Arhiva nije napravljena." -ForegroundColor Red
    exit 1
}
finally {
    Remove-IfExists $stage
    Remove-IfExists $tmpZip
}
