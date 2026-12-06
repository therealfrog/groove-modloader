#!/bin/bash
# Groove Mod Loader uninstaller for Mac and Linux: Uninstall.command (Mac) or
# Uninstall-Linux.sh, or:  uninstall.sh [/path/to/Groove] [--remove-mods | --keep-mods]
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
. "$HERE/unix_common.sh"
PLATFORM=Linux; [ "$SYSTEM" = Darwin ] && PLATFORM=Mac
GAME=""; MODS=ask
for a in "$@"; do case "$a" in --remove-mods) MODS=yes;; --keep-mods) MODS=no;; *) GAME="$a";; esac; done

printf '\n  \033[36mGroove Mod Loader - uninstaller (%s)\033[0m\n\n' "$PLATFORM"
GAME=$(find_groove "$GAME" "remove the mod loader from") || exit 1
info "Groove: $GAME"
HOOK=$(hook_dir "$GAME")
{ [ -f "$GAME/project.godot" ] || [ "$SYSTEM" != Darwin ]; } && HOME_DIR="$GAME"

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

# 3. Its files in Groove's save folder (unpacked zips, the bike choice, the log).
while IFS= read -r ud; do
  rm -rf "$ud/mod_loader_zips" "$ud/mod_loader.cfg" "$ud/mod_loader.log" "$ud/mod_loader_boot_splash.png"
done < <(user_dirs)
ok "Loader settings and cache cleared"

# 4. The mods: kept unless asked, so a reinstall brings them back.
if [ -d "$HOME_DIR/mods" ]; then
  if [ $MODS = yes ] || { [ $MODS = ask ] && ask_yes_no 'Also delete the mods folder and every mod in it?' n; }; then
    rm -rf "$HOME_DIR/mods"
    ok "Mods folder deleted"
  else
    info "[--] Mods folder kept: $HOME_DIR/mods"
  fi
fi
[ "$HOME_DIR" != "$GAME" ] && rmdir "$HOME_DIR" 2>/dev/null || true
echo
printf '  \033[36mDone. Groove is back to normal.\033[0m\n\n'
