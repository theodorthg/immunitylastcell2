# Richtet die lokalen Werkzeuge für „Immunity the last cell 2“ unter Windows ein.
#   powershell -ExecutionPolicy Bypass -File tools\setup.ps1            # Godot + Export-Templates
#   powershell -ExecutionPolicy Bypass -File tools\setup.ps1 -Android   # zusätzlich Android-SDK
# Voraussetzungen: Git (zum Klonen), für Android ein JDK 17, für MCP und Web-Tests Node.js 22+.
# Optional -Ffmpeg: lädt ffmpeg nach tools\ffmpeg (nur für tools/gen_audio.py nötig).
param([switch]$Android, [switch]$Ffmpeg)
$ErrorActionPreference = 'Stop'
$ver = '4.8'
$root = Split-Path -Parent $PSScriptRoot
$tools = Join-Path $root 'tools'
$dl = Join-Path $tools 'downloads'
New-Item -ItemType Directory -Force $dl | Out-Null

function Get-File($url, $out) {
    if (-not (Test-Path $out)) {
        Write-Host "Lade $url"
        curl.exe -fSL --retry 3 -o $out $url
        if ($LASTEXITCODE -ne 0) { throw "Download fehlgeschlagen: $url" }
    }
}

# Godot-Editor
$godotDir = Join-Path $tools 'godot'
if (-not (Test-Path (Join-Path $godotDir "Godot_v$ver-stable_win64.exe"))) {
    $zip = Join-Path $dl "godot.zip"
    Get-File "https://github.com/godotengine/godot/releases/download/$ver-stable/Godot_v$ver-stable_win64.exe.zip" $zip
    Expand-Archive $zip -DestinationPath $godotDir -Force
}

# Export-Templates
$tplDst = Join-Path $env:APPDATA "Godot\export_templates\$ver.stable"
if (-not (Test-Path (Join-Path $tplDst 'version.txt'))) {
    $tpz = Join-Path $dl 'templates.tpz'
    Get-File "https://github.com/godotengine/godot/releases/download/$ver-stable/Godot_v$ver-stable_export_templates.tpz" $tpz
    $tmp = Join-Path $dl 'tpl'
    New-Item -ItemType Directory -Force $tmp, $tplDst | Out-Null
    tar.exe -xf $tpz -C $tmp
    Move-Item (Join-Path $tmp 'templates\*') $tplDst -Force
}
Write-Host "Godot $ver und Export-Templates sind bereit."

if ($Ffmpeg -and -not (Test-Path (Join-Path $tools 'ffmpeg\bin\ffmpeg.exe'))) {
    $zip = Join-Path $dl 'ffmpeg.zip'
    Get-File 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip' $zip
    $tmp = Join-Path $dl 'ff'
    Expand-Archive $zip -DestinationPath $tmp -Force
    $inner = Get-ChildItem $tmp -Directory | Select-Object -First 1
    Move-Item $inner.FullName (Join-Path $tools 'ffmpeg') -Force
    Write-Host "ffmpeg liegt in tools\ffmpeg."
}

# Klassen-Cache und Importe einmal erzeugen (sonst fehlen class_name-Typen beim ersten Start)
$env:GODOT_MCP_RUNTIME = '0'
& (Join-Path $godotDir "Godot_v$ver-stable_win64_console.exe") --headless --path $root --import | Out-Null
Write-Host "Projekt importiert. Editor: tools\godot\Godot_v$ver-stable_win64.exe --path . -e"

if ($Android) {
    $sdk = Join-Path $tools 'android-sdk'
    $sm = Join-Path $sdk 'cmdline-tools\latest\bin\sdkmanager.bat'
    if (-not (Test-Path $sm)) {
        $zip = Join-Path $dl 'cmdline.zip'
        Get-File 'https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip' $zip
        $tmp = Join-Path $dl 'cl'
        Expand-Archive $zip -DestinationPath $tmp -Force
        New-Item -ItemType Directory -Force (Join-Path $sdk 'cmdline-tools') | Out-Null
        Move-Item (Join-Path $tmp 'cmdline-tools') (Join-Path $sdk 'cmdline-tools\latest') -Force
    }
    if (-not $env:JAVA_HOME) { Write-Warning 'JAVA_HOME ist nicht gesetzt - bitte auf ein JDK 17 zeigen lassen.' }
    Write-Host 'Bitte die Android-SDK-Lizenzen lesen und bestätigen:'
    & $sm --sdk_root=$sdk --licenses
    & $sm --sdk_root=$sdk 'platform-tools' 'build-tools;36.1.0' 'platforms;android-36'
    Write-Host ''
    Write-Host "Im Godot-Editor unter Editor > Editoreinstellungen > Export > Android eintragen:"
    Write-Host "  Android SDK Path: $sdk"
    Write-Host "  Java SDK Path:    (Pfad zu deinem JDK 17)"
}
