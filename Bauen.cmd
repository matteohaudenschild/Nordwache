@echo off
setlocal
cd /d "%~dp0"
set "dev=%LOCALAPPDATA%\Programs\LLVM-MinGW-23.1.8"
set "PATH=%dev%\bin;%dev%\cmake\bin;%dev%\ninja;%~dp0..\..\Tools\LLVM\bin;%~dp0..\..\Tools\CMake\bin;%~dp0..\..\Tools\Ninja;%PATH%"
for %%I in ("%~dp0..\..\..\work\nord\cpp-build") do set "build=%%~fI"
cmake.exe -S cpp -B "%build%" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=clang++.exe -DCMAKE_RC_COMPILER=llvm-windres.exe
if errorlevel 1 goto fehler
cmake.exe --build "%build%" --parallel 2
if errorlevel 1 goto fehler
cmake.exe "-Dbuild=%build:\=/%" -P cpp/Export.cmake
if errorlevel 1 goto fehler
echo Fertig. Die Windows-Version liegt in Nordwache\Nordwache.exe.
exit /b 0
:fehler
echo Der Bau wurde angehalten. Bitte die Meldung oben pruefen.
exit /b 1
