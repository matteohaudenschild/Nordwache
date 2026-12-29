@echo off
cd /d "%~dp0"
set "editor=%GODOT4%"
if exist "..\..\Tools\Godot\godot.windows.editor.x86_64.exe" set "editor=..\..\Tools\Godot\godot.windows.editor.x86_64.exe"
if not exist "%editor%" (
  echo Bitte project.godot in Godot 4.7.2 oeffnen oder GODOT4 setzen.
  exit /b 1
)
start "" "%editor%" --rendering-driver opengl3_angle --editor --path "%CD%"
