@echo off
setlocal

set "PROJECT_DIR=%~dp0"
set "LOG=%PROJECT_DIR%build\flutter-run.log"

title MiCamReplay PC - Debug

if not exist "%PROJECT_DIR%pubspec.yaml" goto :project_missing
where flutter >nul 2>nul
if errorlevel 1 goto :flutter_missing
if not exist "%PROJECT_DIR%build" mkdir "%PROJECT_DIR%build"

pushd "%PROJECT_DIR%"
if errorlevel 1 goto :project_missing

set "MI_CAM_LOG=%LOG%"
>"%LOG%" echo MiCamReplay PC Debug log
>>"%LOG%" echo Starting at %DATE% %TIME%

echo Getting Flutter dependencies...
powershell -NoProfile -Command "& { flutter pub get 2>&1 | Tee-Object -FilePath $env:MI_CAM_LOG -Append; exit $LASTEXITCODE }"
if errorlevel 1 goto :command_failed

echo.
echo Starting MiCamReplay PC in Windows Debug mode...
powershell -NoProfile -Command "& { flutter run -d windows 2>&1 | Tee-Object -FilePath $env:MI_CAM_LOG -Append; exit $LASTEXITCODE }"
if errorlevel 1 goto :command_failed

popd
echo.
echo Log saved to: %LOG%
pause
exit /b 0

:command_failed
set "RESULT=%ERRORLEVEL%"
popd
echo.
echo Flutter command failed with exit code %RESULT%.
echo Log saved to: %LOG%
echo If the error mentions symlink support, enable Windows Developer Mode and retry.
pause
exit /b %RESULT%

:project_missing
echo Project file not found. Run this script from the pcclient folder.
pause
exit /b 1

:flutter_missing
echo Flutter was not found on PATH. Add Flutter's bin folder to PATH and retry.
pause
exit /b 1
