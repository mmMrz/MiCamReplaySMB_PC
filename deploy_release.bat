@echo off
setlocal
cd /d "%~dp0"
title Build and Deploy MiCamReplay

set "SOURCE=%CD%\build\windows\x64\runner\Release"
set "DEST=G:\My Program Files\MiCamReplay"
if not "%~1"=="" set "DEST=%~1"

where flutter >nul 2>nul
if errorlevel 1 goto flutter_not_found

echo.
echo Building Windows Release...
echo.
call flutter build windows --release
if errorlevel 1 goto build_failed

if not exist "%SOURCE%\micam_replay_pc.exe" goto release_missing

if not exist "%DEST%" (
  mkdir "%DEST%"
  if errorlevel 1 goto create_failed
)

echo.
echo Copying Release files to:
echo "%DEST%"
echo Existing files with the same names will be overwritten.
echo Extra files already in the destination will be kept.
echo Close MiCamReplay first if it is running from the deployment folder.
echo.

robocopy "%SOURCE%" "%DEST%" /E /IS /IT /COPY:DAT /DCOPY:DAT /R:2 /W:1
if errorlevel 8 goto copy_failed

copy /y "%CD%\windows\runner\resources\app_icon.ico" "%DEST%\app_icon.ico" >nul

echo.
echo Build and deployment completed successfully.
pause
exit /b 0

:flutter_not_found
echo Flutter was not found in PATH. Install Flutter or add its bin directory to PATH.
pause
exit /b 1

:build_failed
echo.
echo Release build failed. Deployment was not started.
pause
exit /b 1

:release_missing
echo.
echo Build reported success, but the Release executable was not found:
echo "%SOURCE%\micam_replay_pc.exe"
pause
exit /b 1

:create_failed
echo Could not create deployment directory:
echo "%DEST%"
pause
exit /b 1

:copy_failed
echo.
echo Deployment failed. If MiCamReplay is open, close it and run this script again.
pause
exit /b 1
