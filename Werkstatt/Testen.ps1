# Windows x64, PowerShell 7. Alle Spielinstanzen laufen im Testmodus.
[CmdletBinding()]
param(
    [string]$Godot = $env:GODOT4,
    [switch]$Bildschirm,
    [switch]$Kompatibel,
    [switch]$MitDienst,
    [switch]$Messung,
    [switch]$Fahrtprofil,
    [switch]$Fuhrpark,
    [switch]$Hindernisse,
    [switch]$Regen,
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
    $raw = if (Test-Path -LiteralPath $logfile) { [IO.File]::ReadAllText($logfile) } else { '' }
    $err = [IO.File]::ReadAllText("$log\$name.err")
    if ($runner.ExitCode -ne 0 -or !$raw -or ($raw+$err) -match '(?im)^\s*(SCRIPT ERROR|SHADER ERROR|ERROR):' -or ($name -eq 'Dienst' -and !$raw.Contains('Selbsttest OK'))) {
        if (Test-Path -LiteralPath $logfile) { Get-Content -LiteralPath $logfile -Tail 10 }
        Get-Content -LiteralPath "$log\$name.out" -Tail 10
        Get-Content -LiteralPath "$log\$name.err" -First 10
        throw "Die Prüfung $name ist fehlgeschlagen (Exitcode $($runner.ExitCode)). Protokolle unter $log"
    }
    if ($name -eq 'Messung') { $raw -split "\n" | Where-Object { $_ -match ' fps /' } }
    elseif ($name -eq 'Fahrtprofil') { $raw -split "\n" | Where-Object { $_ -match ' fps |^GESAMT |^Start |^Verzögerung ' } }
    elseif ($name -ne 'Import') { $raw.TrimEnd().Split([char]10)[-1] }
    $time.Stop()
    Write-Output ("Bestanden in {0:N1} s" -f $time.Elapsed.TotalSeconds)
}
Invoke-GameCheck 'Import'
foreach ($name in 'Fahrtest','Mitfahrt','Dynamik','Antrieb','Kurve','Bremsen','Antiblockieren','Vibration','Reifenspuren','Ausrollen','Kontur','Anstoss','Zweierstoss','Parkstoss','Gurt','Reifendruck','Lack','Abprall','Fremdstoss','Abgleiten','Radkontakt','Bodenfahrt','Wasserfilm','Abstellen','Bildlauf','Radlauf','Wischfeld','Heckwischer','Rangieren','Rueckfahrt','Beleuchtung','Ampelwechsel','Spurtreue','Ausweichen','Blickkontakt','Anprobe','Stoffe','Lidschlag','Dienstfunk','Schritte','Fussweg','Rundung','Bordsteig','Griff','Lenksaeule','Beinfreiheit','Haltezeichen','Anhalteweg','Fahrzeugwahl','Tuerbau','Dachkante','Radhaus','Federweg','Spiegelkontakt','Schwenkbereich','Umstieg','Ausstieg','Pedale','Handgeraet','Bedienung','Spielstand','Schichtstart','Torwache','Kennzeichen','Besuch','Empfang','Anlieferung','Markierungen','Vorrang','Strassen','Grafik') { Invoke-GameCheck $name }
$fahrt = "$Verkehr"
if ($Hindernisse) { $fahrt += ' hindernisse' }
if ($Regen) { $fahrt += ' nass' }
Invoke-GameCheck 'Fernverkehr' $fahrt
if ($Fuhrpark) { Invoke-GameCheck 'AlleAutos' }
if ($MitDienst) { Invoke-GameCheck 'Dienst' }
if ($Bildschirm) {
    Invoke-GameCheck 'Menues' '' $true
    Invoke-GameCheck 'Spiegel' '' $true
    Invoke-GameCheck 'Fenster' '' $true
    Invoke-GameCheck 'Pult' '' $true
    Invoke-GameCheck 'Nahlicht' '' $true
    Invoke-GameCheck 'Bildflaeche' '' $true
    Invoke-GameCheck 'Allee' '' $true
    Invoke-GameCheck 'Schaufenster' '' $true
    Invoke-GameCheck 'Spaltmass' '' $true
    Invoke-GameCheck 'Lichtglas' '' $true
    Invoke-GameCheck 'Ruecklicht' '' $true
    Invoke-GameCheck 'Fahrzeugkontrolle' '' $true
    Invoke-GameCheck 'Instrumente' '' $true
    Invoke-GameCheck 'Lieferbild' '' $true
    Invoke-GameCheck 'Radlast' '' $true
    Invoke-GameCheck 'Abdruck' '' $true
    Invoke-GameCheck 'Gischt' '' $true
    Invoke-GameCheck 'Glasregen' '' $true
    Invoke-GameCheck 'Handschuh' '' $true
    Invoke-GameCheck 'Regenschutz' '' $true
    Invoke-GameCheck 'Lacklicht' '' $true
    Invoke-GameCheck 'Laternen' '' $true
    Invoke-GameCheck 'Lichtkegel' '' $true
}
if ($Messung) { Invoke-GameCheck 'Messung' '1' $true }
if ($Fahrtprofil) { Invoke-GameCheck 'Fahrtprofil' '' $true }
Write-Output "Protokolle unter $log"
