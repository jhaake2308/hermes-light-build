# update_and_start.ps1 - Hermes light client: silent auto-update + start.
#
# Lives NEXT TO the hermes-light-<sha> folders. On every start it compares
# the installed build (folder name, pinned via current.txt) against the
# latest GitHub release (token-free public repo), updates if needed, then
# starts the client.
#
# Design rules:
# - fail-open: any error -> start the installed version (network down,
#   rate limit, GitHub down: the client ALWAYS starts)
# - verify: downloaded zip is checked against the release sha256sums.txt
# - no elevation, no background process, one GitHub request per start
# - everything logged to update_log.txt next to the folders
# - ASCII-ONLY on purpose: Windows PowerShell 5.1 reads BOM-less files as
#   ANSI; a UTF-8 em-dash inside a string then looks like a closing quote
#   and breaks the parser. Keep this file 100% ASCII.
#
# Shortcuts: we deliberately do NOT create or maintain any Start Menu /
# Desktop shortcuts. The .exe name AND folder change with every release
# (hermes-light-<sha>), so a shortcut pointing at the .exe would silently
# launch an outdated build, bypassing this updater. Create them manually,
# pointing at this script - it stays valid across all updates:
#
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Minimized
#     -File "C:\path\to\hermes\update_and_start.ps1"

$ProgressPreference = 'SilentlyContinue'
$ErrorActionPreference = 'Stop'

$Root    = Split-Path -Parent $MyInvocation.MyCommand.Path
$Repo    = 'jhaake2308/hermes-light-build'
$Marker  = Join-Path $Root 'current.txt'
$Log     = Join-Path $Root 'update_log.txt'

function Log([string]$msg) {
    try { Add-Content -Path $Log -Value ("{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg) } catch {}
}

function Get-CurrentDir {
    if (Test-Path $Marker) {
        $name = (Get-Content $Marker -TotalCount 1 | Select-Object -First 1).Trim()
    } else {
        $name = (Get-ChildItem $Root -Directory -Filter 'hermes-light-*' |
                 Sort-Object LastWriteTime -Descending | Select-Object -First 1).Name
    }
    if (-not $name -or -not (Test-Path (Join-Path $Root $name))) {
        throw @"
No hermes-light-* installation found next to this script.

This script is an auto-updater, not an installer: it updates and starts an
EXISTING installation. For a first-time install:

1. Open https://github.com/jhaake2308/hermes-light-build/releases/latest
2. Download hermes-light-<sha>.zip and sha256sums.txt (no account needed)
3. Verify the zip hash against sha256sums.txt
4. Unpack it so the folder hermes-light-<sha> sits DIRECTLY next to this
   script, i.e. the .exe is at:
   ${Root}\hermes-light-<sha>\hermes-light-<sha>.exe
   If your unzip tool created a nested 'hermes-light-<sha>\hermes-light-<sha>'
   folder, move the inner one up one level.
5. Run this script again - it pins the version and starts the client.
"@
    }
    return (Join-Path $Root $name)
}

function Get-ClientExe([string]$dir) {
    # Die Binary heisst nicht fix "Hermes.exe", sondern hermes-light-<sha>.exe -
    # die groesste .exe im Ordner ist die Haupt-Binary.
    $exe = Get-ChildItem $dir -Filter '*.exe' |
        Sort-Object Length -Descending | Select-Object -First 1
    if (-not $exe) { throw "keine .exe in $dir gefunden" }
    return $exe.FullName
}

function Start-Client([string]$dir) {
    Start-Process -FilePath (Get-ClientExe $dir) -WorkingDirectory $dir
}

$cur = $null
try {
    $cur = Get-CurrentDir
    $curSha = (Split-Path $cur -Leaf) -replace '^hermes-light-', ''

    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -TimeoutSec 20
    $newSha = ($rel.tag_name) -replace '^light-', ''

    if ($newSha -eq $curSha) {
        # Marker nachziehen, falls er (z.B. nach manueller Installation) fehlt
        if (-not (Test-Path $Marker)) {
            Set-Content -Path $Marker -Value (Split-Path $cur -Leaf)
        }
        Log "aktuell ($curSha) - starte"
        Start-Client $cur
        exit 0
    }

    Log "Update $curSha -> ${newSha}: lade herunter"
    $asset = $rel.assets | Where-Object { $_.name -eq "hermes-light-$newSha.zip" }
    $sums  = $rel.assets | Where-Object { $_.name -eq 'sha256sums.txt' }
    if (-not $asset -or -not $sums) { throw "Release $($rel.tag_name) hat keine erwarteten Assets" }

    $tmp = Join-Path $env:TEMP 'hermes-light-update'
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    New-Item -ItemType Directory -Path $tmp | Out-Null

    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile (Join-Path $tmp $asset.name) -TimeoutSec 900
    Invoke-WebRequest -Uri $sums.browser_download_url -OutFile (Join-Path $tmp 'sha256sums.txt') -TimeoutSec 60

    $expected = ((Get-Content (Join-Path $tmp 'sha256sums.txt') | Select-Object -First 1) -split '\s+')[0].Trim().ToLower()
    $actual   = (Get-FileHash (Join-Path $tmp $asset.name) -Algorithm SHA256).Hash.ToLower()
    if ($expected -ne $actual) { throw "SHA256-Mismatch: $actual != $expected - Download verworfen" }

    Expand-Archive -Path (Join-Path $tmp $asset.name) -DestinationPath (Join-Path $tmp 'unpacked')
    $dest = Join-Path $Root "hermes-light-$newSha"
    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
    Move-Item (Join-Path $tmp 'unpacked') $dest
    Remove-Item $tmp -Recurse -Force
    Set-Content -Path $Marker -Value "hermes-light-$newSha"

    # alte Instanz stoppen - nur Prozesse, deren EXE unter $Root liegt. Vor
    # dem State-Carry-Over: eine laufende App koennte sonst nochmal in
    # connection.json schreiben und die Kopie veralten lassen.
    Get-Process -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($Root, [StringComparison]::OrdinalIgnoreCase) } |
        Stop-Process -Force
    Start-Sleep -Seconds 2

    # State-Carry-Over: das userData-Verzeichnis ist pro Build-Commit isoliert
    # (%APPDATA%\HermesLightCommit<sha7>) - ohne Kopie waere die Remote-URL/
    # Auth nach jedem Update weg und muesste neu eingegeben werden. Kopiert
    # wird nur, wenn das NEUE userData-Dir noch nicht existiert (der App-
    # Erststart erzeugt es sonst frisch). Non-fatal gekapselt: ein halb
    # angelegtes neues Dir wird bei Fehler wieder entfernt, damit der naechste
    # Lauf es nicht als 'schon vorhanden' ueberspringt.
    $oldData = Join-Path $env:APPDATA ("HermesLightCommit" + $curSha.Substring(0, [Math]::Min(7, $curSha.Length)))
    $newData = Join-Path $env:APPDATA ("HermesLightCommit" + $newSha.Substring(0, [Math]::Min(7, $newSha.Length)))
    try {
        if (Test-Path $oldData) {
            if (-not (Test-Path $newData)) {
                New-Item -ItemType Directory -Path $newData -Force | Out-Null
                foreach ($f in 'connection.json', 'active-profile.json', 'backend-ownership.json') {
                    if (Test-Path (Join-Path $oldData $f)) {
                        Copy-Item (Join-Path $oldData $f) (Join-Path $newData $f) -Force
                    }
                }
                Log "state carry-over: $curSha -> $newSha"
            }
        } else {
            Log "kein altes userData ($oldData) gefunden - vermutlich Erstinstallation, kein Carry-Over"
        }
    } catch {
        Log "WARNUNG carry-over fehlgeschlagen: $($_.Exception.Message)"
        if (Test-Path $newData) { Remove-Item $newData -Recurse -Force -ErrorAction SilentlyContinue }
    }

    Log "updated: $curSha -> $newSha - starte neue Version"
    Start-Client $dest
    exit 0
}
catch {
    Log "FEHLER: $($_.Exception.Message)"
    if ($cur -and (Get-ChildItem $cur -Filter '*.exe' -ErrorAction SilentlyContinue)) {
        Start-Client $cur
        exit 0
    }
    exit 1
}
