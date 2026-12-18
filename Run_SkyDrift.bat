@echo off
cd /d "%~dp0"
echo Launching SKY DRIFT (Godot 4.8 Forward+)...
start "" "%~dp0tools\godot\Godot_v4.8-stable_win64.exe" --path "%~dp0"
