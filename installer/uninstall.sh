#!/bin/bash
# Groove Mod Loader uninstaller for Mac and Linux: Uninstall.command (Mac) or
# Uninstall-Linux.sh, or:  uninstall.sh [/path/to/Groove] [--remove-mods | --keep-mods]
# It asks in windows (the Mac's own, or zenity / kdialog on Linux) and falls
# back to the terminal. With --remove-mods or --keep-mods it asks nothing.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
. "$HERE/unix_common.sh"
PLATFORM=Linux; [ "$SYSTEM" = Darwin ] && PLATFORM=Mac
GAME=""; MODS=ask
for a in "$@"; do case "$a" in --remove-mods) MODS=yes;; --keep-mods) MODS=no;; *) GAME="$a";; esac; done
[ $MODS != ask ] && UI=text

printf '\n  \033[36mGroove Mod Loader - uninstaller (%s)\033[0m\n\n' "$PLATFORM"
GAME=$(find_groove "$GAME" "remove the mod loader from") || exit 1
info "Groove: $GAME"
HOOK=$(hook_dir "$GAME")
{ [ -f "$GAME/project.godot" ] || [ "$SYSTEM" != Darwin ]; } && HOME_DIR="$GAME"

if [ $MODS = ask ]; then
  ui_confirm "Remove the Groove Mod Loader from this game?

$GAME

The game goes back to exactly how it was." "Remove" "Cancel" y || { info "Cancelled. Nothing was changed."; exit 0; }
  if [ -d "$HOME_DIR/mods" ]; then
    if ui_confirm "Also delete the mods folder and every mod in it?

Keeping it means a reinstall brings your mods back." "Delete my mods" "Keep my mods" n; then MODS=yes; else MODS=no; fi
  fi
fi

# 1. Unhook.
CFG="$HOOK/override.cfg"
if [ -f "$CFG" ]; then
  TEXT=$(strip_block "$CFG")
  if [ -n "$(echo "$TEXT" | tr -d '[:space:]')" ]; then printf '%s\n' "$TEXT" > "$CFG"; else rm -f "$CFG"; fi
  rm -f "$CFG.before-modloader"
  resign "$GAME"
fi
ok "Unhooked from the game (override.cfg)"

# 2. The loader's scripts.
rm -rf "$HOME_DIR/modloader"
ok "Loader removed"

# 3. Its files in Groove's save folder (unpacked zips, the choices, the log, the opening picture).
while IFS= read -r ud; do
  rm -rf "$ud/mod_loader_zips" "$ud/mod_loader.cfg" "$ud/mod_loader.log" "$ud/mod_loader_boot_splash.png"
done < <(user_dirs)
ok "Loader settings and cache cleared"

# 4. The mods: kept unless asked, so a reinstall brings them back.
KEPT=""
if [ -d "$HOME_DIR/mods" ]; then
  if [ $MODS = yes ]; then
    rm -rf "$HOME_DIR/mods"
    ok "Mods folder deleted"
  else
    info "[--] Mods folder kept: $HOME_DIR/mods"
    KEPT="

Your mods are kept in
$HOME_DIR/mods"
  fi
fi
[ "$HOME_DIR" != "$GAME" ] && rmdir "$HOME_DIR" 2>/dev/null || true
echo
printf '  \033[36mDone. Groove is back to normal.\033[0m\n\n'
[ "$UI" != text ] && ui_message "Removed. Groove is back to normal.$KEPT" "Finish"
true
