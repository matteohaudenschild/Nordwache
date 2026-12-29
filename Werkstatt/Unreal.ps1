# Windows, PowerShell 7. Das Unreal-Projekt in Werkstatt bleibt unverändert.
[CmdletBinding()]
param(
    [string]$Editor = $env:UE_EDITOR,
    [switch]$Oeffnen
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$Editor) { $Editor = 'UnrealEditor.exe' }
$editorPath = (Get-Command -Name $Editor -CommandType Application -ErrorAction Stop).Source
$base = Split-Path -Parent $PSScriptRoot
$source = Join-Path $PSScriptRoot 'Unreal'
$build = Join-Path $base '.build'
New-Item -Path $build -ItemType Directory -Force | Out-Null
if (!(Test-Path -LiteralPath "$build\.gdignore")) {
    New-Item -Path "$build\.gdignore" -ItemType File | Out-Null
}
# Eine neue Arbeitskopie pro Aufruf schützt lokale Änderungen früherer Studien.
$destination = Join-Path $build ('UE-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '\Revier21')
New-Item -Path $destination -ItemType Directory | Out-Null
foreach ($file in 'Revier21.uproject','Config\DefaultEngine.ini','Config\DefaultGame.ini',
        'Modelle\Revier21.glb','Werkstatt\Import.py','Werkstatt\Pruefen.py') {
    $target = Join-Path $destination $file
    New-Item -Path (Split-Path -Parent $target) -ItemType Directory -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $source $file) -Destination $target
}
New-Item -Path "$destination\Content" -ItemType Directory | Out-Null
$project = Join-Path $destination 'Revier21.uproject'
function Invoke-ModelCheck([string]$script,[string]$marker) {
    $log = "$destination\$script.log"
    # Die internen UE-Testtexte sind sprachabhängig. Nur dieser Prozess nutzt Englisch.
    $arguments = '"'+$project+'" -ExecutePythonScript="'+$destination+'\Werkstatt\'+$script+'.py"'
    $arguments += ' -culture=en -unattended -NoSound -nosplash -nop4 -NoLogTimes -d3d11 -windowed -ResX=960 -ResY=600 -NoVsync -RenderOffscreen -NoLoadingScreen -NoWebBrowser -NoSourceControl -NoAutoLoad -NoRestoreOpenAssetTabs -noanalytics -stdout -FullStdOutLogOutput -NoLiveCoding -NoShaderWorkerDebug -NoAutoLoadPackages'
    Write-Output "Unreal Engine lädt $script.py"
    $process = Start-Process -FilePath $editorPath -ArgumentList $arguments -WindowStyle Hidden -WorkingDirectory $destination -RedirectStandardOutput $log -RedirectStandardError "$destination\$script.err" -Wait -PassThru
    $matchesCheck = Select-String -LiteralPath $log -SimpleMatch -Pattern ('LogPython: '+$marker)
    if ($process.ExitCode -ne 0 -or !$matchesCheck -or (Select-String -LiteralPath $log -SimpleMatch -Pattern 'LogPython: Error:')) {
        throw "Unreal konnte $script.py nicht erfolgreich ausführen. Protokoll $log"
    }
    $matchesCheck.Line
}
Invoke-ModelCheck 'Import' 'REVIER_STUDIO_OK'
Invoke-ModelCheck 'Pruefen' 'REVIER_TEST_OK'
$report = Get-Content -LiteralPath "$destination\Fahrzeug.json" -Raw -Encoding UTF8 | ConvertFrom-Json
if ($report.quelldatei -ine (Get-FileHash -LiteralPath "$destination\Modelle\Revier21.glb").Hash) {
    throw 'Die Daten stammen von einem anderen Modell.'
}
Write-Output "Studie öffnen mit $project"
if ($Oeffnen) {
    Start-Process -FilePath $editorPath -ArgumentList ('"'+$project+'" -d3d11') -WorkingDirectory $destination
}
