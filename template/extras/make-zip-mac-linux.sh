#!/bin/sh
# Turns the my-mod folder into my-mod.zip, ready for Groove's mods folder.
cd "$(dirname "$0")/.." || exit 1
[ -f my-mod/settings.json ] || { echo "Could not find my-mod/settings.json next to the extras folder."; exit 1; }
rm -f my-mod.zip
(cd my-mod && zip -qr ../my-mod.zip . -x '.*' -x '__MACOSX/*') || { echo "Something went wrong making the zip."; exit 1; }
echo "Made my-mod.zip - put it in Groove's mods folder and press Reload in the Mods panel."
