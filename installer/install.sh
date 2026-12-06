#!/bin/bash
# Groove Mod Loader installer for Mac and Linux: Install.command (Mac) or
# Install-Linux.sh, or:  install.sh [/path/to/Groove] [--yes]
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
. "$HERE/unix_common.sh"
PLATFORM=Linux; [ "$SYSTEM" = Darwin ] && PLATFORM=Mac
GAME=""; YES=0
for a in "$@"; do case "$a" in --yes|-y) YES=1;; *) GAME="$a";; esac; done
VERSION=$(sed -n 's/^const VERSION := "\(.*\)"/\1/p' "$ROOT/modloader/mod_loader.gd")

printf '\n  \033[36mGroove Mod Loader %s - installer (%s)\033[0m\n' "$VERSION" "$PLATFORM"
info "Adds a Mods button to Groove. $UNINSTALL_NAME removes it all."
echo
GAME=$(find_groove "$GAME" "install the mod loader") || exit 1
info "Groove: $GAME"
HOOK=$(hook_dir "$GAME")
# Linux, or run from source: everything in the game's own folder.
{ [ -f "$GAME/project.godot" ] || [ "$SYSTEM" != Darwin ]; } && HOME_DIR="$GAME"

# 1. The loader's scripts.
mkdir -p "$HOME_DIR/modloader"
cp "$ROOT/modloader/"*.gd "$HOME_DIR/modloader/"
: > "$HOME_DIR/modloader/.gdignore"
printf 'Groove Mod Loader %s, installed %s.\nRun %s to remove it.\n' "$VERSION" "$(date '+%Y-%m-%d %H:%M')" "$UNINSTALL_NAME" > "$HOME_DIR/modloader/INSTALLED.txt"
ok "Loader copied to $HOME_DIR/modloader"

# 2. The mods folder.
mkdir -p "$HOME_DIR/mods"
: > "$HOME_DIR/mods/.gdignore"
ok "Mods folder ready: $HOME_DIR/mods"

# 3. override.cfg: tells Godot to start the loader with the game, and to open
#    on the game's own dark blue instead of the Godot logo.
CFG="$HOOK/override.cfg"
TEXT=""
if [ -f "$CFG" ]; then
  TEXT=$(strip_block "$CFG")
  [ -n "$(echo "$TEXT" | tr -d '[:space:]')" ] && [ ! -f "$CFG.before-modloader" ] && cp "$CFG" "$CFG.before-modloader"
fi
{
  if [ -n "$(echo "$TEXT" | tr -d '[:space:]')" ]; then printf '%s\n\n' "$TEXT"; fi
  printf '%s\n[application]\nboot_splash/show_image=false\nboot_splash/bg_color=Color(0, 0.047, 0.094, 1)\n\n[autoload]\nGrooveModLoader="*%s/modloader/mod_loader.gd"\n%s\n' "$MARK_START" "$HOME_DIR" "$MARK_END"
} > "$CFG.tmp" || fail "Could not write $CFG (is Groove in a folder you can change?)"
mv "$CFG.tmp" "$CFG"
ok "Hooked into the game (override.cfg)"
resign "$GAME"

# 4. The example mods, each as one .zip.
for ex in "$ROOT/examples"/*/; do
  [ -f "$ex/settings.json" ] || continue
  name=$(basename "$ex")
  target="$HOME_DIR/mods/$name.zip"
  if [ -f "$target" ]; then info "[--] $name is already in the mods folder"; continue; fi
  if [ $YES = 1 ] || ask_yes_no "Install the example mod '$name'?" y; then
    (cd "$ex" && zip -qr -X "$target" . -x '.DS_Store')
    ok "Mod added: mods/$name.zip"
  fi
done
echo
printf '  \033[36mDone! Start Groove and press the MODS button on the home screen.\033[0m\n'
info "More mods: drop each mod's .zip into $HOME_DIR/mods"
[ "$SYSTEM" = Darwin ] && info "(Groove's own updates replace the app: after one, run Install.command again. Your mods stay.)"
true
