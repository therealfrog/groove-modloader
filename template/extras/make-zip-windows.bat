@echo off
rem Turns the my-mod folder into my-mod.zip, ready for Groove's mods folder.
cd /d "%~dp0.."
if not exist "my-mod\settings.json" (
  echo Could not find my-mod\settings.json next to the extras folder.
  pause
  exit /b 1
)
powershell -NoProfile -Command "Compress-Archive -Path 'my-mod\*' -DestinationPath 'my-mod.zip' -Force"
if errorlevel 1 (
  echo Something went wrong making the zip.
) else (
  echo Made my-mod.zip - put it in Groove's mods folder and press Reload in the Mods panel.
)
pause
