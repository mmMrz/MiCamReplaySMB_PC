@echo off
setlocal

set "PROJECT_DIR=%~dp0"
set "LOG=%PROJECT_DIR%build\flutter-run.log"

title MiCamReplay PC - Debug

if not exist "%PROJECT_DIR%pubspec.yaml" goto :project_missing
where flutter >nul 2>nul
if errorlevel 1 goto :flutter_missing
if not exist "%PROJECT_DIR%tool\debug_run.ps1" goto :script_missing

echo Getting Flutter dependencies and starting MiCamReplay PC (Windows Debug)...
echo Log: %LOG%
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%PROJECT_DIR%tool\debug_run.ps1" -ProjectDir "%PROJECT_DIR%"
set "CODE=%ERRORLEVEL%"

echo.
if not "%CODE%"=="0" (
  echo Flutter exited with code %CODE%.
  echo Check the log: %LOG%
  echo If the error mentions symlink support, enable Windows Developer Mode and retry.
) else (
  echo Done. Log saved to: %LOG%
)
pause
exit /b %CODE%

:project_missing
echo Project file not found. Run this script from the pcclient folder.
pause
exit /b 1

:flutter_missing
echo Flutter was not found on PATH. Add Flutter's bin folder to PATH and retry.
pause
exit /b 1

:script_missing
echo tool\debug_run.ps1 is missing. Restore it from the repository and retry.
pause
exit /b 1
