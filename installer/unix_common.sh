# Shared by install.sh and uninstall.sh (Mac and Linux): finding Groove, and the windows.
MARK_START='; >>> Groove Mod Loader (Uninstall removes this block)'
MARK_END='; <<< Groove Mod Loader'
SYSTEM="${GROOVE_OS:-$(uname -s)}"      # Darwin (Mac) or Linux
TITLE="Groove Mod Loader"
if [ "$SYSTEM" = Darwin ]; then
  # Mac: the loader and mods live outside the app, so Groove's own updates
  # (which replace the whole app) never delete them. Only override.cfg goes inside.
  HOME_DIR="${GROOVE_MODLOADER_HOME:-$HOME/Library/Application Support/GrooveModLoader}"
  UNINSTALL_NAME="Uninstall.command"
else
  HOME_DIR=""                          # Linux: everything in the game's folder, set by find_groove
  UNINSTALL_NAME="Uninstall-Linux.sh"
fi

# The windows: Mac's own dialogs, or zenity / kdialog on Linux. Without any of
# them (or with GROOVE_UI=text) everything is asked in the terminal instead.
UI=text
if [ "${GROOVE_UI:-}" != text ]; then
  if [ "$SYSTEM" = Darwin ]; then
    command -v osascript >/dev/null && UI=mac
  elif [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    if command -v zenity >/dev/null; then UI=zenity; elif command -v kdialog >/dev/null; then UI=kdialog; fi
  fi
fi
MAC_DIALOG="$HERE/mac/dialog.applescript"
MAC_ICON="$HERE/mac/icon.icns"; [ -f "$MAC_ICON" ] || MAC_ICON=""

ok()   { printf '  \033[32m[ok]\033[0m %s\n' "$1"; }
info() { printf '  %s\n' "$1"; }
fail() {
  printf '\n  \033[31m%s\033[0m\n\n' "$1" >&2
  case $UI in
    mac) osascript "$MAC_DIALOG" message "$TITLE" "$1" "" "Close" >/dev/null 2>&1;;
    zenity) zenity --error --title="$TITLE" --width=420 --text="$1" 2>/dev/null;;
    kdialog) kdialog --title "$TITLE" --error "$1" 2>/dev/null;;
  esac
  exit 1
}

ask_yes_no() {   # question, default y|n (terminal)
  local hint='[y/N]'; [ "$2" = y ] && hint='[Y/n]'
  local a; read -r -p "  $1 $hint " a || a=''
  [ -z "$a" ] && a="$2"
  case "$a" in [Yy]*) return 0;; *) return 1;; esac
}

# A question with two buttons: text, yes label, no label, default y|n. True for yes.
ui_confirm() {
  case $UI in
    mac) [ "$(osascript "$MAC_DIALOG" confirm "$TITLE" "$1" "$MAC_ICON" "$2" "$3" 2>/dev/null)" = yes ];;
    zenity) zenity --question --title="$TITLE" --width=440 --text="$1" --ok-label="$2" --cancel-label="$3" 2>/dev/null;;
    kdialog) kdialog --title "$TITLE" --yes-label "$2" --no-label "$3" --yesno "$1" 2>/dev/null;;
    *) ask_yes_no "$(printf '%s' "$1" | tr '\n' ' ') ($2?)" "${4:-y}";;
  esac
}

# A message with one button: text, button label.
ui_message() {
  case $UI in
    mac) osascript "$MAC_DIALOG" message "$TITLE" "$1" "$MAC_ICON" "$2" >/dev/null 2>&1 || true;;
    zenity) zenity --info --title="$TITLE" --width=440 --text="$1" --ok-label="$2" 2>/dev/null || true;;
    kdialog) kdialog --title "$TITLE" --msgbox "$1" 2>/dev/null || true;;
  esac
}

# Pick one of several: prompt, then the items. The chosen item on stdout.
ui_choose() {
  local prompt="$1"; shift
  case $UI in
    mac) osascript "$MAC_DIALOG" choose "$TITLE" "$prompt" "" "$@" 2>/dev/null;;
    zenity) zenity --list --title="$TITLE" --text="$prompt" --column="Groove" --width=620 --height=320 "$@" 2>/dev/null;;
    kdialog)
      local args=() i
      for i in "$@"; do args+=("$i" "$i"); done
      kdialog --title "$TITLE" --menu "$prompt" "${args[@]}" 2>/dev/null;;
    *)
      [ -t 0 ] || { echo "$1"; return; }
      local n=1 i a
      printf '  %s\n' "$prompt" >&2
      for i in "$@"; do printf '    %d. %s\n' "$n" "$i" >&2; n=$((n + 1)); done
      read -r -p "  Number [1]: " a >&2 || a=1
      [ -z "$a" ] && a=1
      case "$a" in *[!0-9]*) a=1;; esac
      [ "$a" -ge 1 ] && [ "$a" -le $# ] || a=1
      eval "echo \"\${$a}\"";;
  esac
}

# Groove.app (Mac), a folder with a Groove Linux build, or a Groove project folder (run from source).
is_groove() {
  local p="${1%/}"
  [ -d "$p" ] || return 1
  if [ -f "$p/project.godot" ]; then grep -q 'config/name="Groove"' "$p/project.godot"; return; fi
  if [ "$SYSTEM" = Darwin ]; then
    case "$p" in *.app) [ -d "$p/Contents/MacOS" ] && ls "$p/Contents/MacOS" 2>/dev/null | grep -qi groove; return;; esac
    return 1
  fi
  # Linux export: Groove.x86_64 (or .arm64, .x86_32, ...) with Groove.pck beside it, or the pck inside it.
  local f
  for f in "$p"/Groove*; do
    [ -f "$f" ] || continue
    case "$f" in *.x86_64|*.x86_32|*.arm64|*.arm32|*.rv64) return 0;; esac
  done
  return 1
}

# Where override.cfg goes: beside the game program (Godot reads it there), or
# the project folder when Groove runs from source.
hook_dir() {
  local p="${1%/}"
  if [ -f "$p/project.godot" ] || [ "$SYSTEM" != Darwin ]; then echo "$p"; else echo "$p/Contents/MacOS"; fi
}

# The mod loader version already in this Groove, or nothing.
loader_in() {
  local p="${1%/}" home="$HOME_DIR"
  { [ -f "$p/project.godot" ] || [ "$SYSTEM" != Darwin ]; } && home="$p"
  [ -f "$(hook_dir "$p")/override.cfg" ] && grep -q 'GrooveModLoader=' "$(hook_dir "$p")/override.cfg" || return 0
  [ -f "$home/modloader/mod_loader.gd" ] && sed -n 's/^const VERSION := "\(.*\)"/\1/p' "$home/modloader/mod_loader.gd"
  return 0
}

# Every Groove we can find without asking, one path per line, best guess first.
scan_groove() {
  {
    dirname "$ROOT"                       # unzipped inside the game's folder?
    if [ "$SYSTEM" = Darwin ]; then
      echo "/Applications/Groove.app"
      echo "$HOME/Applications/Groove.app"
      command -v mdfind >/dev/null && mdfind "kMDItemFSName == 'Groove.app'" 2>/dev/null
      find "$HOME/Downloads" "$HOME/Desktop" "$HOME/Documents" -maxdepth 3 -name 'Groove.app' -prune 2>/dev/null
    else
      find "$HOME/Games" "$HOME/Downloads" "$HOME/Desktop" "$HOME/Documents" "$HOME/Applications" "$HOME/.local/share" "$HOME/opt" /opt \
        -maxdepth 4 -type f \( -name 'Groove*.x86_64' -o -name 'Groove*.arm64' -o -name 'Groove*.x86_32' \) 2>/dev/null | while IFS= read -r f; do dirname "$f"; done
    fi
  } | awk '!seen[$0]++' | while IFS= read -r p; do
    case "$p" in */.Trash/*|*/Trash/*) continue;; esac
    is_groove "$p" && echo "${p%/}"
  done
  return 0
}

pick_folder() {   # prompt -> chosen path on stdout
  case $UI in
    mac) osascript "$MAC_DIALOG" pick "$TITLE" "$1" "" 2>/dev/null;;
    zenity) zenity --file-selection --directory --title="$1" 2>/dev/null;;
    kdialog) kdialog --getexistingdirectory "$HOME" --title "$1" 2>/dev/null;;
    *)
      [ -t 0 ] || return 1
      local a; read -r -p "  $1: " a >&2 && echo "${a/#\~/$HOME}";;
  esac
}

find_groove() {
  local given="$1" purpose="$2"
  if [ -n "$given" ]; then
    is_groove "$given" || fail "That is not Groove (no Groove app, Groove.x86_64 or Groove project): $given"
    echo "${given%/}"; return
  fi
  local found=() p
  while IFS= read -r p; do found+=("$p"); done < <(scan_groove)
  local other="Somewhere else..."
  local pick=""
  if [ ${#found[@]} -eq 1 ]; then
    echo "${found[0]}"; return
  elif [ ${#found[@]} -gt 1 ]; then
    pick=$(ui_choose "Groove was found ${#found[@]} times. Pick the one to $purpose:" "${found[@]}" "$other") || true
    [ -n "$pick" ] || fail "Cancelled: no Groove was picked."
    if [ "$pick" != "$other" ]; then echo "$pick"; return; fi
  fi
  local what="Groove's folder (the one with Groove.x86_64)"
  [ "$SYSTEM" = Darwin ] && what="Groove"
  pick=$(pick_folder "Pick $what to $purpose") || fail "Groove was not found. Run again with its path: $0 /path/to/Groove"
  [ -n "$pick" ] || fail "Cancelled: Groove was not picked."
  is_groove "$pick" || fail "That is not Groove: $pick"
  echo "${pick%/}"
}

# Mac only: the app was changed, so its signature no longer matches; sign it
# again the way Groove's own builds are signed (ad hoc), keeping its permissions.
resign() {
  local app="$1"
  [ "$SYSTEM" = Darwin ] || return 0
  case "$app" in *.app) ;; *) return 0;; esac
  command -v codesign >/dev/null || { info "[--] codesign not found; skipped re-signing"; return 0; }
  if codesign --force --sign - --preserve-metadata=entitlements,requirements,flags,runtime "$app" 2>/dev/null; then
    ok "Groove.app signed again (ad hoc, like Groove's own builds)"
  else
    info "[!!] Could not re-sign Groove.app. If macOS will not open it, run: codesign --force --sign - \"$app\""
  fi
}

# Groove's save folders, where the loader keeps its cache, choice and log.
user_dirs() {
  if [ "$SYSTEM" = Darwin ]; then
    echo "$HOME/Library/Application Support/Groove"
    echo "$HOME/Library/Application Support/Godot/app_userdata/Groove"
  else
    local d="${XDG_DATA_HOME:-$HOME/.local/share}"
    echo "$d/Groove"
    echo "$d/godot/app_userdata/Groove"
  fi
}

# The first "name": "text" in the JSON on stdin.
json_text() { tr '\n' ' ' | sed -n 's/^/ /;s/"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)"/\
\1\
/;p' | sed -n 2p; }

is_newer() {   # is version $1 newer than $2?
  awk -v a="$1" -v b="$2" 'BEGIN { n = split(a, x, "."); m = split(b, y, "."); if (m > n) n = m
    for (i = 1; i <= n; i++) if (x[i] + 0 != y[i] + 0) exit !(x[i] + 0 > y[i] + 0); exit 1 }'
}

# override.cfg without our block.
strip_block() {
  awk -v s="$MARK_START" -v e="$MARK_END" '$0==s{skip=1;next} $0==e{skip=0;next} !skip' "$1"
}

# The splash-picture lines of our block (kept across an update), or nothing.
splash_lines() {
  awk -v s="$MARK_START" '$0==s{on=1;next} /^\[autoload\]/{on=0} on' "$1" | grep -q 'boot_splash/image' || return 0
  awk -v s="$MARK_START" '$0==s{on=1;next} /^\[autoload\]/{on=0} on' "$1"
}
