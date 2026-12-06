#!/bin/bash
# Groove Mod Loader installer for Mac and Linux: Install.command (Mac) or
# Install-Linux.sh, or:  install.sh [/path/to/Groove] [--yes]
# It asks in windows (the Mac's own, or zenity / kdialog on Linux) and falls
# back to the terminal. --yes asks nothing; GROOVE_UI=text keeps to the terminal.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
. "$HERE/unix_common.sh"
PLATFORM=Linux; [ "$SYSTEM" = Darwin ] && PLATFORM=Mac
GAME=""; YES=0
for a in "$@"; do case "$a" in --yes|-y) YES=1;; *) GAME="$a";; esac; done
[ $YES = 1 ] && UI=text
VERSION=$(sed -n 's/^const VERSION := "\(.*\)"/\1/p' "$ROOT/modloader/mod_loader.gd")

printf '\n  \033[36mGroove Mod Loader %s - installer (%s)\033[0m\n' "$VERSION" "$PLATFORM"
info "Adds a Mods button to Groove. $UNINSTALL_NAME removes it all."
echo
[ $YES = 0 ] && [ -z "$GAME" ] && info "Looking for Groove on this computer..."
GAME=$(find_groove "$GAME" "install the mod loader in") || exit 1
info "Groove: $GAME"
HOOK=$(hook_dir "$GAME")
# Linux, or run from source: everything in the game's own folder.
{ [ -f "$GAME/project.godot" ] || [ "$SYSTEM" != Darwin ]; } && HOME_DIR="$GAME"

# What is about to happen, and the two questions.
HAVE=$(loader_in "$GAME")
VERB="Install"; [ -n "$HAVE" ] && VERB="Update"; [ "$HAVE" = "$VERSION" ] && VERB="Reinstall"
EXAMPLES=1
if [ $YES = 0 ]; then
  NOW="No mod loader is in it yet."; [ -n "$HAVE" ] && NOW="It has mod loader $HAVE."
  ui_confirm "Groove Mod Loader $VERSION

Found Groove:
$GAME
$NOW

$VERB the mod loader? It changes no game file, and $UNINSTALL_NAME removes it all." "$VERB" "Cancel" y || { info "Cancelled. Nothing was changed."; exit 0; }
  ui_confirm "Add the two example mods?

Horse: ride a horse instead of the bike.
Night Ride: splash screens for when the game opens and loads." "Add them" "No thanks" y || EXAMPLES=0
fi

# 1. The loader's scripts.
mkdir -p "$HOME_DIR/modloader" || fail "Could not write to $HOME_DIR (is Groove in a folder you can change?)"
cp "$ROOT/modloader/"*.gd "$HOME_DIR/modloader/"
: > "$HOME_DIR/modloader/.gdignore"
printf 'Groove Mod Loader %s, installed %s.\nRun %s to remove it.\n' "$VERSION" "$(date '+%Y-%m-%d %H:%M')" "$UNINSTALL_NAME" > "$HOME_DIR/modloader/INSTALLED.txt"
ok "Loader copied to $HOME_DIR/modloader"

# 2. The mods folder.
mkdir -p "$HOME_DIR/mods"
: > "$HOME_DIR/mods/.gdignore"
ok "Mods folder ready: $HOME_DIR/mods"

# 3. override.cfg: tells Godot to start the loader with the game, and to open
#    on the game's own dark blue (or the chosen splash picture) instead of the Godot logo.
CFG="$HOOK/override.cfg"
TEXT=""
APP='[application]
boot_splash/show_image=false
boot_splash/bg_color=Color(0, 0.047, 0.094, 1)'
if [ -f "$CFG" ]; then
  KEEP=$(splash_lines "$CFG")              # an update keeps the splash picture the player chose
  [ -n "$KEEP" ] && APP="$KEEP"
  TEXT=$(strip_block "$CFG")
  [ -n "$(echo "$TEXT" | tr -d '[:space:]')" ] && [ ! -f "$CFG.before-modloader" ] && cp "$CFG" "$CFG.before-modloader"
fi
{
  if [ -n "$(echo "$TEXT" | tr -d '[:space:]')" ]; then printf '%s\n\n' "$TEXT"; fi
  printf '%s\n%s\n\n[autoload]\nGrooveModLoader="*%s/modloader/mod_loader.gd"\n%s\n' "$MARK_START" "$APP" "$HOME_DIR" "$MARK_END"
} > "$CFG.tmp" || fail "Could not write $CFG (is Groove in a folder you can change?)"
mv "$CFG.tmp" "$CFG"
ok "Hooked into the game (override.cfg)"
resign "$GAME"

# 4. The example mods, each as one .zip (an update brings their new versions).
if [ $EXAMPLES = 1 ]; then
  for ex in "$ROOT/examples"/*/; do
    [ -f "$ex/settings.json" ] || continue
    name=$(basename "$ex")
    target="$HOME_DIR/mods/$name.zip"
    rm -f "$target"
    (cd "$ex" && zip -qr -X "$target" . -x '.DS_Store') || fail "Could not make $target (is 'zip' installed?)"
    ok "Mod added: mods/$name.zip"
  done
fi
echo
printf '  \033[36mDone! Start Groove and press the MODS button on the home screen.\033[0m\n'
info "More mods: drop each mod's .zip into $HOME_DIR/mods"
[ "$SYSTEM" = Darwin ] && info "(Groove's own updates replace the app: after one, run Install.command again. Your mods stay.)"

if [ $YES = 0 ] && [ "$UI" != text ]; then
  AFTER=""
  [ "$SYSTEM" = Darwin ] && AFTER="

After Groove updates itself, run Install.command again. Your mods stay."
  DONE="All done! Mod loader $VERSION is in your game.

Start Groove and press MODS on the home screen.
More mods: drop each mod's .zip into
$HOME_DIR/mods$AFTER"
  if [ "$SYSTEM" = Darwin ] && [ -d "$GAME/Contents" ]; then
    ui_confirm "$DONE" "Open Groove" "Finish" && open "$GAME"
  else
    ui_message "$DONE" "Finish"
  fi
fi
true
