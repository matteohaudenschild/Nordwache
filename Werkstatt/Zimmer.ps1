# Die Bilder werden mitgeliefert. Dieser Schritt ist nur für Änderungen
# an der Einrichtung nötig. Ohne -Uebernehmen bleibt das Spiel unangetastet.
[CmdletBinding(DefaultParameterSetName='Rendern')]
param(
    [string]$Ziel,
    [string]$Blender='blender.exe',
    [Parameter(ParameterSetName='Rendern')][ValidateRange(0,23)][int[]]$Raum,
    [Parameter(ParameterSetName='Rendern')][ValidateRange(1,1024)][int]$Samples=24,
    [Parameter(ParameterSetName='Packen',Mandatory)][switch]$NurPacken,
    [switch]$Uebernehmen
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
$render=Join-Path $PSScriptRoot 'Zimmer.py'
if (!$Ziel) { $Ziel=Join-Path $project '.build\Zimmer' }
$path=[IO.Path]::GetFullPath($Ziel)
$game=Join-Path $project 'art'
if ($path.TrimEnd('\','/') -ieq $game) { throw 'Einen Arbeitsordner außerhalb von art wählen.' }
New-Item -ItemType Directory -Force -Path $path | Out-Null
if ([IO.Path]::GetDirectoryName($path) -ieq (Join-Path $project '.build')) {
    $marker=Join-Path $project '.build\.gdignore'
    if (!(Test-Path -LiteralPath $marker)) { New-Item -Path $marker -ItemType File | Out-Null }
}
$app=(Get-Command -Name $Blender -CommandType Application -ErrorAction Stop).Source
$base=@('--background','--factory-startup','--disable-autoexec','--threads','3','--python-exit-code','1','--python',$render,'--',$project,$path,'512',"$Samples")
$todo=@('alle')
if ($NurPacken) { $todo=@('packen') }
elseif ($PSBoundParameters.ContainsKey('Raum')) {
    $todo=@($Raum | Sort-Object -Unique | ForEach-Object {"$_"})
    if ($Uebernehmen) { $todo+='packen' }
}
& $app @base @todo
if ($LASTEXITCODE) { throw 'Blender konnte die Innenräume nicht fertigstellen.' }
if ('alle' -in $todo -or 'packen' -in $todo) {
    $package=Join-Path $path 'zimmer.nord'
    $expected=12+48*4
    $seen=[Collections.Generic.HashSet[string]]::new()
    foreach ($id in 0..23) {
        foreach ($layer in 0,1) {
            $png=Join-Path $path ('{0:00}_{1}.png' -f $id,$layer)
            $expected+=(Get-Item -LiteralPath $png).Length
            if (!$seen.Add((Get-FileHash -LiteralPath $png -Algorithm SHA256).Hash)) { throw "Doppeltes Motiv bei $png" }
        }
    }
    if ((Get-Item -LiteralPath $package).Length -ne $expected) { throw 'Unvollständiges Zimmerpaket' }
    if ($Uebernehmen) { Copy-Item -LiteralPath $package -Destination $game -Force }
    Get-FileHash -LiteralPath $package -Algorithm SHA256 | Select-Object Hash,Path
}
Write-Output "Zimmerbilder liegen in $path"
