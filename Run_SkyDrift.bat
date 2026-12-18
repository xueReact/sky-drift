@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "GODOT_EXE=%~dp0tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_EXE%" (
    echo [ERROR] Godot executable not found: %GODOT_EXE%
    pause
    exit /b 1
)
echo Launching SKY DRIFT (Godot 4.8 Forward+)...
start "" /D "%CD%" "%GODOT_EXE%" --path .
