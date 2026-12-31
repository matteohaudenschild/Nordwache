# PowerShell 7 auf Windows. Zur Laufzeit werden keine Quellen heruntergeladen.
[CmdletBinding()]
param(
    [string]$Ziel,
    [string]$Blender = 'blender.exe',
    [string]$Gltfpack = 'gltfpack.exe',
    [string]$Node = 'node.exe',
    [switch]$Uebernehmen
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
if (-not $Ziel) { $Ziel = Join-Path $project '.build\Werkstatt' }
$workspace = [IO.Path]::GetFullPath($Ziel)
$originals = Join-Path $workspace 'Originale'
$packs = Join-Path $workspace 'Dekodiert'
$stage = Join-Path $workspace 'Ausgabe'
$art = Join-Path $stage 'art'
foreach ($dir in $originals,$packs,$art) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
foreach ($app in $Blender,$Gltfpack,$Node) { Get-Command -Name $app -CommandType Application -ErrorAction Stop | Out-Null }
function Get-VerifiedResource([string]$source, [string]$file, [string]$expected) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        $part = $file + '.tmp'
        Invoke-WebRequest -Uri $source -OutFile $part -MaximumRetryCount 3 -TimeoutSec 120
        if ((Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash -ine $expected) {
            throw "Die Prüfsumme von $source stimmt nicht."
        }
        Move-Item -LiteralPath $part -Destination $file
    }
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ine $expected) {
        throw "Die vorhandene Datei weicht vom Katalog ab. Bitte prüfen Sie $file."
    }
}
$basis = 'https://raw.githubusercontent.com/BinomialLLC/basis_universal/c0a6c16fdc2bc1e0c8478d5834fec88af3550e6a/webgl/transcoder/build/'
Get-VerifiedResource ($basis+'basis_transcoder.js') (Join-Path $workspace 'basis_transcoder.js') '40e3c544d5e1ffe11d02194883f50b3e2373e8a4cb930e53ce47e507aaad6b19'
Get-VerifiedResource ($basis+'basis_transcoder.wasm') (Join-Path $workspace 'basis_transcoder.wasm') 'f8c22497bcbd26c50b8fbd1789f07e2e19f3ac45850bd42b0f73ca9ec04093a0'
$models = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Modelle.json') -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($model in $models) {
    if ($model.lizenz -cne 'CC0-1.0' -or $model.pfad -cnotmatch '^/models/([a-z0-9-]+)/v\d+/lod([0-2])\.glb$') { throw 'Ungültiger Eintrag im Modellkatalog.' }
    $key = $Matches[1] + '_' + $Matches[2]
    if ($model.datei -cne $key) { throw "Modellnamen prüfen. $key" }
    $inputFile = Join-Path $originals ($key+'.glb')
    Get-VerifiedResource ('https://tevy.dev'+$model.pfad) $inputFile $model.sha256
    $tasks = @($key)
    if ($key -in 'hatchback_0','estate-car_0','suv_0','delivery-van_0') {
        $tasks = @(($key -replace '_0$','_1'))
        $tasks += $key
    }
    # Die ungekürzte Limousine der Stufe 1 hat bereits rund 60.000 Dreiecke.
    # Sie wird intern als Nahmodell verwendet, dazu kommt die vereinfachte Stufe.
    if ($key -ceq 'family-sedan_1') { $tasks += 'family-sedan_0' }
    foreach ($id in $tasks) {
        $output = Join-Path $packs ($id+'.glb')
        $options = @('-i',$inputFile,'-o',$output,'-noq','-kn','-km','-ke')
        if ($id -ne $key -and $id -cne 'family-sedan_0') { $options += @('-si','0.35','-se','0.003','-slb') }
        if ($id -ceq 'family-sedan_1') { $options += @('-si','0.24','-se','0.003','-slb') }
        & $Gltfpack @options
        if ($LASTEXITCODE) { throw "gltfpack konnte $id nicht erstellen." }
    }
}
& $Node (Join-Path $PSScriptRoot 'Karten.cjs') $workspace
if ($LASTEXITCODE) { throw 'Die Bilddaten konnten nicht entpackt werden.' }
foreach ($file in 'folierung.png','kenn.png','lenker.png','einsaetze.png','optik.png') { Copy-Item -LiteralPath (Join-Path "$project\art" $file) -Destination $art -Force }
Copy-Item -LiteralPath (Join-Path $workspace 'Bauformen\hatchback_0_1.png') -Destination "$art\reifen_normal.png" -Force
foreach ($file in 'FlankeGL.png','ProfilGL.png') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $art -Force }
foreach ($script in 'Fahrzeuge.py','Kiez.py') {
    & $Blender --background --factory-startup --disable-autoexec --threads 3 --python-exit-code 1 --python (Join-Path $PSScriptRoot $script) -- $workspace $stage
    if ($LASTEXITCODE) { throw "Blender meldet einen Fehler in $script." }
}
foreach ($file in 'reifen_normal.png','fuhrpark.nord','kiez.nord') {
    if ($Uebernehmen) { Copy-Item -LiteralPath (Join-Path $art $file) -Destination "$project\art" -Force }
    Get-FileHash -LiteralPath (Join-Path $art $file) -Algorithm SHA256 | Select-Object Hash,Path
}
Write-Output "Spielressourcen liegen in $art"
Write-Output "Die Blender-Datei und beide GLB-Fassungen liegen in $workspace\Modelle"
