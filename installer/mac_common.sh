# Shared by install.sh and uninstall.sh (macOS): finding Groove.
MARK_START='; >>> Groove Mod Loader (Uninstall.command removes this block)'
MARK_END='; <<< Groove Mod Loader'
# The loader and the mods live outside the app, so Groove's own updates (which
# replace the whole app) never delete them. Only override.cfg goes inside.
HOME_DIR="${GROOVE_MODLOADER_HOME:-$HOME/Library/Application Support/GrooveModLoader}"

ok()   { printf '  \033[32m[ok]\033[0m %s\n' "$1"; }
info() { printf '  %s\n' "$1"; }
fail() { printf '\n  \033[31m%s\033[0m\n\n' "$1" >&2; exit 1; }

# Groove.app, or a Groove project folder (run from source).
is_groove() {
  local p="${1%/}"
  if [ -f "$p/project.godot" ]; then grep -q 'config/name="Groove"' "$p/project.godot"; return; fi
  case "$p" in *.app) [ -d "$p/Contents/MacOS" ] && ls "$p/Contents/MacOS" 2>/dev/null | grep -qi groove; return;; esac
  return 1
}

# Where override.cfg goes: beside the game program inside the app (Godot reads
# it there), or the project folder when Groove runs from source.
hook_dir() {
  local p="${1%/}"
  if [ -f "$p/project.godot" ]; then echo "$p"; else echo "$p/Contents/MacOS"; fi
}

find_groove() {
  local given="$1" purpose="$2"
  if [ -n "$given" ]; then
    is_groove "$given" || fail "That is not Groove (no Groove.app or Groove project): $given"
    echo "${given%/}"; return
  fi
  for p in "/Applications/Groove.app" "$HOME/Applications/Groove.app"; do
    if is_groove "$p"; then echo "$p"; return; fi
  done
  command -v osascript >/dev/null || fail "Groove.app was not found. Run again with its path: $0 /path/to/Groove.app"
  local pick
  pick=$(osascript -e "POSIX path of (choose file of type {\"com.apple.application-bundle\"} with prompt \"Pick Groove to $purpose\" default location (path to applications folder))" 2>/dev/null) || fail "Cancelled: Groove was not picked."
  is_groove "$pick" || fail "That is not Groove: $pick"
  echo "${pick%/}"
}

ask_yes_no() {   # question, default y|n
  local hint='[y/N]'; [ "$2" = y ] && hint='[Y/n]'
  local a; read -r -p "  $1 $hint " a || a=''
  [ -z "$a" ] && a="$2"
  case "$a" in [Yy]*) return 0;; *) return 1;; esac
}

# The app was changed, so its signature no longer matches: sign it again the
# way Groove's own builds are signed (ad hoc), keeping its permissions.
resign() {
  local app="$1"
  case "$app" in *.app) ;; *) return;; esac
  command -v codesign >/dev/null || { info "[--] codesign not found; skipped re-signing"; return; }
  if codesign --force --sign - --preserve-metadata=entitlements,requirements,flags,runtime "$app" 2>/dev/null; then
    ok "Groove.app signed again (ad hoc, like Groove's own builds)"
  else
    info "[!!] Could not re-sign Groove.app. If macOS will not open it, run: codesign --force --sign - \"$app\""
  fi
}

# override.cfg without our block.
strip_block() {
  awk -v s="$MARK_START" -v e="$MARK_END" '$0==s{skip=1;next} $0==e{skip=0;next} !skip' "$1"
}
