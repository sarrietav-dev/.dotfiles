#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# NOTE: flea is not stowed in full: its UI state ($XDG_STATE_HOME/flea/ui.json)
# is machine runtime state, and flea refuses to write through a symlink.
# NOTE: ai/.codex is intentionally untracked (local Codex state); do not stow it.
CONFIG_DIRS=(agents bash claude fonts foot git ghostty herdr hypr kitty nvim omarchy opencode zellij scripts systemd tts)

SKIP_PACKAGES=false
for arg in "$@"; do
  [[ "$arg" == "--skip-packages" ]] && SKIP_PACKAGES=true
done

if ! command -v stow &>/dev/null; then
  echo "Installing stow..."
  sudo pacman -S --noconfirm stow
fi

echo "Stowing config directories..."
for dir in "${CONFIG_DIRS[@]}"; do
  if [[ -d "$DOTFILES_DIR/$dir" ]]; then
    echo "  stow: $dir"
    # Remove conflicting non-symlink files so dotfiles take priority
    stow --simulate --restow --dir="$DOTFILES_DIR" --target="$HOME" "$dir" 2>&1 \
      | grep -oP "(?<=existing target )\S+(?= since neither)" \
      | while IFS= read -r conflict; do
          echo "    removing conflict: $HOME/$conflict"
          rm -rf "$HOME/$conflict"
        done || true
    stow --restow --dir="$DOTFILES_DIR" --target="$HOME" "$dir" \
      || { echo "ERROR: stow failed for '$dir'."; exit 1; }
  else
    echo "  WARN: '$dir' not found, skipping."
  fi
done

if [[ "$SKIP_PACKAGES" == true ]]; then
  echo "Skipping package installation (--skip-packages)"
else
  echo "Running package installations..."
  omarchy-sudo-passwordless 30
  trap 'omarchy-sudo-passwordless 30' EXIT
  (cd "$DOTFILES_DIR/install" && bash install.sh)
  omarchy-sudo-passwordless 30
  trap - EXIT
fi

echo "Done."
