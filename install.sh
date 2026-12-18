#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Install Sticky Gnotes for the current user (no root needed).
# Usage: ./install.sh [--autostart] [--no-shortcut]
#          install or update; --autostart reopens notes at login,
#          --no-shortcut skips the global Ctrl+Alt+N new-note shortcut
#        ./install.sh --uninstall
#          remove the app, its autostart entry and shortcut
#          (notes in ~/.local/share/clocheos-sticky-notes stay)
# Autostart and the shortcut can be changed later in the app's Preferences.
# Notes in GNOME's Activities search also need, once, as root:
#   sudo ./install-search-provider.sh
set -euo pipefail

AUTOSTART_OPT=0
SHORTCUT_OPT=1
UNINSTALL=0
for arg in "$@"; do
  case "$arg" in
    --autostart) AUTOSTART_OPT=1 ;;
    --no-shortcut) SHORTCUT_OPT=0 ;;
    --uninstall) UNINSTALL=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

APP_ID=io.github.phlthydelphya.StickyNotes
SRC=$(cd "$(dirname "$0")" && pwd)
NAME=clocheos-sticky-notes
LIB="$HOME/.local/lib/$NAME"
BIN="$HOME/.local/bin/$NAME"
# Where installs before 1.0.2 put the app, under the command's old name.
OLD_LIB="$HOME/.local/lib/dusk-sticky-notes"
OLD_BIN="$HOME/.local/bin/dusk-sticky-notes"
DESKTOP="$HOME/.local/share/applications/$APP_ID.desktop"
ICON="$HOME/.local/share/icons/hicolor/scalable/apps/$APP_ID.svg"
SYMBOLIC_ICON="$HOME/.local/share/icons/hicolor/symbolic/apps/$APP_ID-symbolic.svg"
AUTOSTART="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/$APP_ID.desktop"
# Lets GNOME Shell start the app for a search, or for a reminder's buttons.
DBUS_SERVICE="${XDG_DATA_HOME:-$HOME/.local/share}/dbus-1/services/$APP_ID.service"
# Files an install from before 1.0.1 left under the old app ID.
OLD_APP_ID=org.duskos.StickyNotes
OLD_FILES=(
  "$HOME/.local/share/applications/$OLD_APP_ID.desktop"
  "$HOME/.local/share/icons/hicolor/scalable/apps/$OLD_APP_ID.svg"
  "$HOME/.local/share/icons/hicolor/symbolic/apps/$OLD_APP_ID-symbolic.svg"
  "${XDG_DATA_HOME:-$HOME/.local/share}/dbus-1/services/$OLD_APP_ID.service"
)

# Same code the Preferences switches use (stickynotes/integration.py).
integrate() {  # integrate <lib-dir> <python statements using `i`> [arg -> sys.argv[3]]
  python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); from stickynotes import integration as i; exec(sys.argv[2])' "$@"
}

if (( UNINSTALL )); then
  for dir in "$LIB" "$OLD_LIB"; do
    if [[ -d "$dir/stickynotes" ]]; then
      integrate "$dir" 'i.set_autostart(False); i.set_shortcut(False)' || true
      break
    fi
  done
  rm -rf -- "$LIB" "$OLD_LIB"
  rm -f -- "$BIN" "$OLD_BIN" "$DESKTOP" "$ICON" "$SYMBOLIC_ICON" "$AUTOSTART" "$DBUS_SERVICE" "${OLD_FILES[@]}"
  NOTES="${XDG_DATA_HOME:-$HOME/.local/share}/$NAME"
  OLD_NOTES="${XDG_DATA_HOME:-$HOME/.local/share}/dusk-sticky-notes"
  if [[ ! -e "$NOTES" && -d "$OLD_NOTES" ]]; then NOTES=$OLD_NOTES; fi
  echo "Removed. Notes kept in $NOTES"
  exit 0
fi

mkdir -p "$LIB" "$(dirname "$BIN")" "$(dirname "$DESKTOP")" "$(dirname "$ICON")"
STAGE="$LIB/.stage-$$"
BACKUP="$LIB/.backup-$$"
SWITCHED=0
HAD_TREE=0
HAD_LAUNCHER=0
# An earlier install, under either name: keep its shortcut and login choices.
UPGRADE=0
if [[ -e "$LIB/stickynotes" || -e "$OLD_LIB/stickynotes" ]]; then UPGRADE=1; fi
rollback() {
  status=$?
  trap - EXIT HUP INT TERM
  if (( status != 0 && SWITCHED )); then
    if [[ -e "$BACKUP/stickynotes" ]]; then
      rm -rf -- "$LIB/stickynotes"
      mv -- "$BACKUP/stickynotes" "$LIB/stickynotes"
    elif (( ! HAD_TREE )); then
      rm -rf -- "$LIB/stickynotes"
    fi
    if [[ -e "$BACKUP/$NAME" ]]; then
      rm -f -- "$LIB/$NAME"
      mv -- "$BACKUP/$NAME" "$LIB/$NAME"
    elif (( ! HAD_LAUNCHER )); then
      rm -f -- "$LIB/$NAME"
    fi
  fi
  rm -rf -- "$STAGE" "$BACKUP"
  exit "$status"
}
trap rollback EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -- "$STAGE" "$BACKUP"
cp -r "$SRC/stickynotes" "$STAGE/"
install -m 755 "$SRC/$NAME" "$STAGE/$NAME"
PYTHONDONTWRITEBYTECODE=1 python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); import stickynotes.app' "$STAGE"
find "$STAGE/stickynotes" -name '__pycache__' -prune -exec rm -rf {} +
# Record original presence before moving anything so signal/error rollback
# can restore whichever moves completed.
if [[ -e "$LIB/stickynotes" ]]; then HAD_TREE=1; fi
if [[ -e "$LIB/$NAME" ]]; then HAD_LAUNCHER=1; fi
SWITCHED=1
if (( HAD_TREE )); then mv -- "$LIB/stickynotes" "$BACKUP/stickynotes"; fi
if (( HAD_LAUNCHER )); then mv -- "$LIB/$NAME" "$BACKUP/$NAME"; fi
mv -- "$STAGE/stickynotes" "$LIB/stickynotes"
mv -- "$STAGE/$NAME" "$LIB/$NAME"
ln -sf "$LIB/$NAME" "$BIN"
install -m 644 "$SRC/data/$APP_ID.desktop" "$DESKTOP"
install -m 644 "$SRC/data/$APP_ID.svg" "$ICON"
install -D -m 644 "$SRC/data/$APP_ID-symbolic.svg" "$SYMBOLIC_ICON"
mkdir -p "$(dirname "$DBUS_SERVICE")"
printf '[D-BUS Service]\nName=%s\nExec="%s" --gapplication-service\n' "$APP_ID" "$BIN" > "$DBUS_SERVICE"
rm -f -- "${OLD_FILES[@]}"
update-desktop-database -q "$(dirname "$DESKTOP")" 2>/dev/null || true
gtk-update-icon-cache -q -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
if (( AUTOSTART_OPT )); then
  if integrate "$LIB" "i.set_autostart(True, sys.argv[3])" "$BIN"; then
    echo "Autostart enabled: $AUTOSTART"
  else
    echo "warning: could not enable autostart; turn it on in Preferences" >&2
  fi
fi
# The new version is in place from here: a desktop-settings failure below must
# warn, not make the EXIT trap roll back a working install.
# Fresh install: turn the shortcut on unless --no-shortcut. Upgrade: keep the
# choice made in Preferences and only refresh the command of an enabled one.
if (( UPGRADE )); then
  integrate "$LIB" "i.shortcut_enabled() and i.set_shortcut(True, sys.argv[3]); i.autostart_enabled() and i.set_autostart(True, sys.argv[3])" "$BIN" \
    || echo "warning: could not refresh the shortcut or autostart entry" >&2
elif (( SHORTCUT_OPT )); then
  if integrate "$LIB" "sys.exit(0 if i.set_shortcut(True, sys.argv[3]) else 1)" "$BIN"; then
    echo "Shortcut: Ctrl+Alt+N creates a new note"
  else
    echo "Shortcut skipped: GNOME media-keys settings not available" >&2
  fi
fi
# An install from before 1.0.2: the refresh above moved its shortcut and login
# entry to the new command, so its copy can go. Notes move when the app starts.
rm -rf -- "$OLD_LIB"
rm -f -- "$OLD_BIN"
echo "Installed. Run: $NAME"
if [[ ! -e /usr/local/share/gnome-shell/search-providers/$APP_ID.search-provider.ini ]]; then
  echo "For notes in the Activities search, run once: sudo $SRC/install-search-provider.sh"
fi
