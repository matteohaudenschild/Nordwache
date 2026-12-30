@echo off
setlocal
cd /d "%~dp0"
set "cs=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%cs%" (
  echo Der Compiler aus .NET Framework 4.x fehlt.
  exit /b 1
)
if not exist "..\.build" mkdir "..\.build"
if not exist "..\.build\.gdignore" type nul > "..\.build\.gdignore"
if not exist "..\.build\werkzeug" mkdir "..\.build\werkzeug"
set "version="
for /f "tokens=2 delims==" %%v in ('findstr /b /c:"config/version=" "..\project.godot"') do set "version=%%~v"
if not defined version (
  echo Keine Versionsnummer gefunden.
  exit /b 1
)
set "ziel=..\.build\werkzeug"
> "%ziel%\Version.cs" echo using System.Reflection;[assembly: AssemblyVersion("%version%.0")][assembly: AssemblyFileVersion("%version%.0")][assembly: AssemblyProduct("Nordwache")][assembly: AssemblyTitle("Sicherheit Nord Simulator - Teilen und Updates")]
set "basis=/nologo /platform:x64 /optimize+ /codepage:65001 /r:System.Security.dll /r:System.IO.Compression.dll /r:System.Web.Extensions.dll /resource:PublicKey.txt,Vertrauen /resource:Repository.txt,Repository /win32icon:..\cpp\Nordwache.ico"
"%cs%" %basis% /target:winexe /r:System.Drawing.dll /r:System.Windows.Forms.dll /resource:..\docs\Vorschau.png,Titel /win32manifest:Anwendung.manifest /out:"%ziel%\Nordwache-Update.exe" "%ziel%\Version.cs" Vertrauen.cs Paket.cs GitHub.cs Fenster.cs
if errorlevel 1 exit /b 1
"%cs%" %basis% /target:exe /main:Nordwache.Verwaltung /out:"%ziel%\Nordwache-GitHub.exe" "%ziel%\Version.cs" Freigabe.cs Verwaltung.cs Veroeffentlichen.cs Quellstand.cs GitHub.cs Vertrauen.cs Paket.cs
if errorlevel 1 exit /b 1
echo Fertig. Die Programme liegen in .build\werkzeug.
exit /b 0
