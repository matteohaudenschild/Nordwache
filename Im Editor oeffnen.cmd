@echo off
cd /d "%~dp0"
start "" "..\..\Tools\Godot\godot.windows.editor.x86_64.exe" --rendering-driver opengl3_angle --editor --path "%CD%"
