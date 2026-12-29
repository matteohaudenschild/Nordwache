@echo off
setlocal
cd /d "%~dp0"
set "dev=%LOCALAPPDATA%\Programs\LLVM-MinGW-23.1.8"
set "PATH=%dev%\bin;%dev%\cmake\bin;%dev%\ninja;%~dp0..\..\Tools\LLVM\bin;%~dp0..\..\Tools\CMake\bin;%~dp0..\..\Tools\Ninja;%PATH%"
set "lokal=OFF"
if exist "%~dp0..\..\Tools\Godot\godot.windows.editor.x86_64.exe" if exist "%~dp0..\Nordwache-Release\Verwaltung.cs" set "lokal=ON"
if /I "%~1"=="--eigenstaendig" set "lokal=OFF"
if "%lokal%"=="ON" (
  for %%I in ("%~dp0..\..\..\work\nord\cpp-build") do set "build=%%~fI"
) else (
  set "build=%~dp0.build\cpp"
  if not exist "%~dp0.build" mkdir "%~dp0.build"
  if not exist "%~dp0.build\.gdignore" type nul > "%~dp0.build\.gdignore"
)
cmake.exe -S cpp -B "%build%" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=clang++.exe -DCMAKE_RC_COMPILER=llvm-windres.exe
if errorlevel 1 goto fehler
cmake.exe --build "%build%" --parallel 2
if errorlevel 1 goto fehler
cmake.exe "-Dbuild=%build:\=/%" "-Dlokal=%lokal%" -P cpp/Export.cmake
if errorlevel 1 goto fehler
echo Fertig. Der Ausgabepfad steht oben.
exit /b 0
:fehler
echo Der Bau wurde angehalten. Bitte die Meldung oben pruefen.
exit /b 1
