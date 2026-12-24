@echo off
rem Turns this folder into my-mod.zip, ready for Groove's mods folder.
cd /d "%~dp0"
if not exist "settings.json" (
  echo Could not find settings.json. Keep this file in the same folder as settings.json.
  pause
  exit /b 1
)
powershell -NoProfile -Command "$p = 'settings.json','load.txt','CREDITS.txt','bike','person','splashscreens' | Where-Object { Test-Path $_ }; Compress-Archive -Path $p -DestinationPath 'my-mod.zip' -Force -ErrorAction Stop"
if errorlevel 1 (
  echo Something went wrong making the zip.
) else (
  echo Made my-mod.zip - put it in Groove's mods folder and press Reload in the Mods panel.
)
pause
