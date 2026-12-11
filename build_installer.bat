@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

set "PS_ARGS="
set "NO_PAUSE=0"
:parse_args
if "%~1"=="" goto :run_ps
if /i "%~1"=="--no-pause" (
    set "NO_PAUSE=1"
    shift
    goto :parse_args
)
if /i "%~1"=="--zip" (
    set "PS_ARGS=!PS_ARGS! -Zip"
    shift
    goto :parse_args
)
if /i "%~1"=="--debug" (
    set "PS_ARGS=!PS_ARGS! -Mode debug"
    shift
    goto :parse_args
)
if /i "%~1"=="--release" (
    set "PS_ARGS=!PS_ARGS! -Mode release"
    shift
    goto :parse_args
)
set "PS_ARGS=!PS_ARGS! %~1"
shift
goto :parse_args

:run_ps
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%\tools\build_installer.ps1"!PS_ARGS!
set "ERR=%ERRORLEVEL%"

if "%NO_PAUSE%"=="0" (
    echo.
    pause
)
exit /b %ERR%
