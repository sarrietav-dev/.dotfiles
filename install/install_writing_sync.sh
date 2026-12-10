#!/usr/bin/env bash
# Idempotent standalone installer; also discovered by install/install.sh.
set -euo pipefail
set +x
umask 077

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE="$DOTFILES_DIR/writing-sync"
STATE="$HOME/.local/state/writing-sync"
HELPER="$PACKAGE/.local/lib/writing-sync/config.py"

for dependency in rclone python3 flock; do
  if ! command -v "$dependency" >/dev/null; then
    case "$dependency" in
      rclone) package=rclone ;;
      python3) package=python ;;
      flock) package=util-linux ;;
    esac
    omarchy pkg add "$package"
  fi
done
if ! command -v op >/dev/null; then
  omarchy pkg aur add 1password-cli
fi
systemctl --user show-environment >/dev/null
mkdir -p "$STATE"
exec 9>"$STATE/setup.lock"
flock -n 9 || { printf 'Writing sync setup is already running.\n' >&2; exit 1; }

timer_was_active=false
systemctl --user is-active --quiet writing-sync.timer && timer_was_active=true
restore_timer() {
  local result=$?
  if [[ "$result" != 0 && "$timer_was_active" == true ]]; then
    if python3 "$HELPER" validate >/dev/null 2>&1; then
      systemctl --user daemon-reload
      systemctl --user start writing-sync.timer
    else
      printf 'Setup incomplete; the timer is stopped. Fix the reported issue and rerun this script.\n' >&2
    fi
  fi
  return "$result"
}
trap restore_timer EXIT
for unit in writing-sync.timer writing-sync.service; do
  if [[ "$(systemctl --user show "$unit" -p LoadState --value)" != not-found ]]; then
    systemctl --user stop "$unit"
  fi
done
exec 8>"$STATE/run.lock"
flock -n 8 || { printf 'A manual Writing sync is running; rerun setup when it finishes.\n' >&2; exit 1; }

# Link only this package's known files. Preserve replaced standalone files.
paths=(
  .local/bin/writing-sync
  .local/bin/writing-sync-authorize
  .local/lib/writing-sync/config.py
  .config/writing-sync/filters.txt
  .config/systemd/user/writing-sync.service
  .config/systemd/user/writing-sync.timer
)
backup="$STATE/setup-backups/$(date -u +%Y%m%dT%H%M%S)-$$"
for path in "${paths[@]}"; do
  source="$PACKAGE/$path"
  target="$HOME/$path"
  mkdir -p "$(dirname "$target")"
  if [[ -L "$target" && "$(readlink "$target")" == "$source" ]]; then
    continue
  fi
  if [[ -e "$target" || -L "$target" ]]; then
    mkdir -p "$backup/$(dirname "$path")"
    mv "$target" "$backup/$path"
  fi
  ln -s "$source" "$target"
done
status="$(python3 "$HELPER" configure)"
if [[ "$status" == authorize ]]; then
  printf 'Authorize Google Drive in the browser. OAuth credentials were loaded from 1Password.\n'
  rclone config reconnect writing-drive: --config "$HOME/.config/rclone/rclone.conf"
else
  printf 'Existing Google authorization preserved.\n'
fi
python3 "$HELPER" validate
rclone lsd writing-drive: --config "$HOME/.config/rclone/rclone.conf" >/dev/null
mkdir -p "$HOME/Documents/Writing"
flock -u 8
exec 8>&-

if [[ -f "$STATE/initialized" ]]; then
  printf 'Existing sync baseline preserved; running an incremental sync.\n'
  "$HOME/.local/bin/writing-sync" run
  python3 "$HELPER" record
else
  printf 'Previewing and initializing the first merge (newer wins; overwritten versions are backed up).\n'
  "$HOME/.local/bin/writing-sync" preview
  "$HOME/.local/bin/writing-sync" initialize
fi
systemd-analyze --user verify "$HOME/.config/systemd/user/writing-sync.service" \
  "$HOME/.config/systemd/user/writing-sync.timer"
systemctl --user daemon-reload
systemctl --user enable --now writing-sync.timer
printf 'Writing sync installed: ~/Documents/Writing <-> Google Drive (Areas/Writing), every 15 minutes.\n'
systemctl --user list-timers writing-sync.timer --no-pager
