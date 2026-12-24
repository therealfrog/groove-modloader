#!/bin/sh
# Turns this folder into my-mod.zip, ready for Groove's mods folder.
cd "$(dirname "$0")" || exit 1
[ -f settings.json ] || { echo "Could not find settings.json. Keep this file in the same folder as settings.json."; exit 1; }
rm -f my-mod.zip
set --
for f in settings.json load.txt CREDITS.txt bike person splashscreens; do
  [ -e "$f" ] && set -- "$@" "$f"
done
zip -qr my-mod.zip "$@" -x '*/.*' || { echo "Something went wrong making the zip."; exit 1; }
echo "Made my-mod.zip - put it in Groove's mods folder and press Reload in the Mods panel."
