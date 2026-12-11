@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul

set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"
for %%I in ("%PROJECT_DIR%\..") do set "PARENT_DIR=%%~fI"
set "MODE=%~1"
set "GODOT_BIN="
set "GODOT_CONSOLE="

rem 1. Prefer user-defined GODOT_EXE environment variable
if defined GODOT_EXE (
    if exist "%GODOT_EXE%" set "GODOT_BIN=%GODOT_EXE%"
)

rem 2. Search project folder, parent folder (e.g. C:\Test), and common install locations
if not defined GODOT_BIN call :find_in_dir "%PROJECT_DIR%"
if not defined GODOT_BIN call :find_in_dir "%PARENT_DIR%"
if not defined GODOT_BIN call :find_in_root "%PARENT_DIR%"
if not defined GODOT_BIN call :find_in_dir "C:\Test"
if not defined GODOT_BIN call :find_in_root "C:\Test"
if not defined GODOT_BIN call :find_in_dir "%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
if not defined GODOT_BIN call :find_in_root "%LOCALAPPDATA%\Microsoft\WinGet\Packages"
if not defined GODOT_BIN call :find_in_dir "%LOCALAPPDATA%\Microsoft\WinGet\Links"
if not defined GODOT_BIN call :find_in_root "%USERPROFILE%\scoop\apps"
if not defined GODOT_BIN call :find_in_root "C:\Program Files"
if not defined GODOT_BIN call :find_in_dir "C:\Godot"
if not defined GODOT_BIN call :find_in_root "C:\Godot"
if not defined GODOT_BIN call :find_in_dir "D:\Godot"
if not defined GODOT_BIN call :find_in_root "D:\Godot"
if not defined GODOT_BIN call :find_in_dir "%USERPROFILE%\Downloads"
if not defined GODOT_BIN call :find_in_root "%USERPROFILE%\Downloads"
if not defined GODOT_BIN call :find_in_dir "%USERPROFILE%\Desktop"
if not defined GODOT_BIN call :find_in_root "%USERPROFILE%\Desktop"

rem 3. Fallback to PATH lookup (skip orphaned console wrappers)
if not defined GODOT_BIN (
    for %%N in (Godot_v4.7.2-stable_win64.exe godot4.exe godot.exe Godot_v4.7.2-stable_win64_console.exe) do (
        if not defined GODOT_BIN (
            for /f "delims=" %%P in ('where "%%N" 2^>nul') do (
                if not defined GODOT_BIN call :try_candidate "%%P"
            )
        )
    )
)

if not defined GODOT_BIN goto :not_found

rem Resolve companion console wrapper if available
echo "%GODOT_BIN%" | findstr /i "_console.exe" >nul
if not errorlevel 1 (
    set "GODOT_CONSOLE=%GODOT_BIN%"
    set "MAYBE_GUI=!GODOT_BIN:_console.exe=.exe!"
    if exist "!MAYBE_GUI!" set "GODOT_BIN=!MAYBE_GUI!"
) else (
    set "MAYBE_CON=!GODOT_BIN:.exe=_console.exe!"
    if exist "!MAYBE_CON!" (
        set "GODOT_CONSOLE=!MAYBE_CON!"
    ) else (
        set "GODOT_CONSOLE=%GODOT_BIN%"
    )
)

echo [SoloFarm] Godot: %GODOT_BIN%

if /i "%MODE%"=="--editor" goto :run_editor
if /i "%MODE%"=="--test" goto :run_test

if not exist "%PROJECT_DIR%\.godot\imported" (
    echo [SoloFarm] 首次启动，正在导入 SVG 美术、序列帧与 WAV 音效资源...
    "%GODOT_CONSOLE%" --headless --path "%PROJECT_DIR%" --import --quit
    if errorlevel 1 goto :import_failed
)

echo [SoloFarm] 正在启动 SoloFarm 开心农场...
start "" "%GODOT_BIN%" --path "%PROJECT_DIR%"
exit /b 0

:run_editor
echo [SoloFarm] 正在以编辑器模式打开项目...
start "" "%GODOT_BIN%" --path "%PROJECT_DIR%" --editor
exit /b 0

:run_test
if not exist "%PROJECT_DIR%\.godot\imported" (
    echo [SoloFarm] 首次运行，正在导入资源...
    "%GODOT_CONSOLE%" --headless --path "%PROJECT_DIR%" --import --quit
    if errorlevel 1 goto :import_failed
)
echo [SoloFarm] 正在运行自动化核心逻辑测试...
"%GODOT_CONSOLE%" --headless --path "%PROJECT_DIR%" -s res://tests/test_farm_logic.gd
set "TEST_EXIT=%ERRORLEVEL%"
echo.
if "%TEST_EXIT%"=="0" echo [SoloFarm] 测试全部通过！
if not "%TEST_EXIT%"=="0" echo [SoloFarm] 测试失败，退出码: %TEST_EXIT%
pause
exit /b %TEST_EXIT%

:try_candidate
set "CAND=%~1"
if not exist "%CAND%" exit /b 0
echo "%CAND%" | findstr /i "_console.exe" >nul
if not errorlevel 1 (
    "%CAND%" --version 2>&1 | findstr /i "not found" >nul
    if not errorlevel 1 exit /b 0
)
set "GODOT_BIN=%CAND%"
exit /b 0

:find_in_dir
if not exist "%~1" exit /b 0
for %%F in ("%~1\Godot*.exe") do (
    echo %%~nxF | findstr /i "_console" >nul
    if errorlevel 1 (
        if not defined GODOT_BIN call :try_candidate "%%~fF"
    )
)
if not defined GODOT_BIN (
    for %%F in ("%~1\Godot*.exe") do (
        if not defined GODOT_BIN call :try_candidate "%%~fF"
    )
)
exit /b 0

:find_in_root
if not exist "%~1" exit /b 0
for /d %%D in ("%~1\*Godot*") do (
    if not defined GODOT_BIN call :find_in_dir "%%~fD"
)
exit /b 0

:not_found
echo.
echo [错误] 未能自动找到可用的 Godot 4.7.2 可执行文件。
echo 请任选以下方式之一解决：
echo   1. 设置环境变量 GODOT_EXE 指向 Godot_v4.7.2-stable_win64.exe 完整路径
echo   2. 将 Godot_v4.7.2-stable_win64.exe 放在 C:\Test 或系统 PATH 目录中
echo.
pause
exit /b 1

:import_failed
echo.
echo [错误] 资源导入失败，请确认 Godot 4.7.2 主程序完整可用。
echo.
pause
exit /b 1
