# Windows x64, PowerShell 7. Alle Spielinstanzen laufen im Testmodus.
[CmdletBinding()]
param(
    [string]$Godot = $env:GODOT4,
    [switch]$Bildschirm,
    [switch]$Kompatibel,
    [switch]$MitDienst,
    [switch]$Messung,
    [switch]$Fuhrpark,
    [ValidateRange(15,3600)][int]$Verkehr = 120
)
$ErrorActionPreference = 'Stop'
if (!$Godot) { $Godot = 'godot.exe' }
$editor = (Get-Command -Name $Godot -CommandType Application -ErrorAction Stop).Source
$base = Split-Path -Parent $PSScriptRoot
$log = Join-Path $base '.build\Protokolle'
New-Item -ItemType Directory -Force -Path $log | Out-Null
if (!(Test-Path -LiteralPath "$base\.build\.gdignore")) {
    New-Item -ItemType File -Path "$base\.build\.gdignore" | Out-Null
}
function Invoke-GameCheck([string]$name, [string]$extras = '', [bool]$display = $false) {
    $time = [Diagnostics.Stopwatch]::StartNew()
    $logfile = "$log\$name.log"
    $options = '--headless'
    if ($display) {
        $options = '--resolution 1152x648 --position -4090,12 --disable-vsync'
        if ($Kompatibel) { $options += ' --rendering-method gl_compatibility --rendering-driver opengl3_angle' }
    }
    $options += ' --audio-driver Dummy --path "'+$base+'" --log-file "'+$logfile+'" '
    if ($name -eq 'Import') { $options += '--import' }
    elseif ($name -eq 'Dienst') { $options += '-- --selbsttest' }
    else { $options += '--script "'+$PSScriptRoot+'\Tests\'+$name+'.gd" -- '+$extras }
    Write-Output "Prüfe $name"
    $runner = Start-Process -FilePath $editor -ArgumentList $options -WindowStyle Hidden -WorkingDirectory $base -RedirectStandardOutput "$log\$name.out" -RedirectStandardError "$log\$name.err" -PassThru
    $handle = $runner.Handle
    if (!$runner.WaitForExit([Math]::Max(420000,$Verkehr*1500))) {
        if (!$runner.HasExited) { $runner.Kill() }
        throw "Zeitüberschreitung beim Test $name"
    }
    $raw = Get-Content -LiteralPath $logfile -Raw -Encoding UTF8
    $err = Get-Content -LiteralPath "$log\$name.err" -Raw -Encoding UTF8
    if ($runner.ExitCode -ne 0 -or ($raw+$err) -match '(?im)^\s*(SCRIPT ERROR|SHADER ERROR|ERROR):' -or ($name -eq 'Dienst' -and !$raw.Contains('Selbsttest OK'))) {
        Get-Content -LiteralPath $logfile -Tail 10
        Get-Content -LiteralPath "$log\$name.err" -First 10
        throw "Die Prüfung $name ist fehlgeschlagen. Protokoll $logfile"
    }
    if ($name -eq 'Messung') { $raw -split "\n" | Where-Object { $_ -match ' fps /' } }
    elseif ($name -ne 'Import') { $raw.TrimEnd().Split([char]10)[-1] }
    $time.Stop()
    Write-Output ("Bestanden in {0:N1} s" -f $time.Elapsed.TotalSeconds)
}
Invoke-GameCheck 'Import'
foreach ($name in 'Fahrtest','Mitfahrt','Dynamik','Kurve','Bremsen','Ausrollen','Kontur','Abprall','Fremdstoss','Bildlauf','Radlauf','Bedienung','Spielstand','Torwache','Strassen','Grafik') { Invoke-GameCheck $name }
Invoke-GameCheck 'Fernverkehr' "$Verkehr"
if ($Fuhrpark) { Invoke-GameCheck 'AlleAutos' }
if ($MitDienst) { Invoke-GameCheck 'Dienst' }
if ($Bildschirm) { Invoke-GameCheck 'Menues' '' $true }
if ($Messung) { Invoke-GameCheck 'Messung' '1' $true }
Write-Output "Protokolle unter $log"
