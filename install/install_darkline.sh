#!/usr/bin/env bash
# Darkline PDF reader + CLI (https://anoma.ly/darkline).
#
# Installs straight from the signed release tarball instead of running the
# upstream install script, writes the install receipt the in-app updater reads
# ($XDG_DATA_HOME/anomaly.darkline/install.json), and makes Darkline the default
# PDF handler. Once installed, the app updates itself, so re-running this
# script only re-applies the default handler.
set -euo pipefail

BIN="${XDG_BIN_HOME:-$HOME/.local/bin}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS="$DATA/applications"
ICONS="$DATA/icons"
RECEIPT="$DATA/anomaly.darkline/install.json"
DESKTOP="anomaly.darkline.desktop"
SERVICE="https://anoma.ly/release/darkline/cli/stable.json"
PUBLISHER_ED25519="MCowBQYDK2VwAyEAmpUV0EfUHr0MfRWP2jcQznYHtNvpBcGA5i7Mj9r4Qa8="

FORCE=false
[[ "${1:-}" == "--force" ]] && FORCE=true

say() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
die() { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }

for dep in curl jq openssl sha256sum tar; do
  command -v "$dep" >/dev/null || die "missing dependency: $dep"
done

make_default() {
  if command -v xdg-mime >/dev/null; then
    xdg-mime default "$DESKTOP" application/pdf
    xdg-mime default "$DESKTOP" application/x-pdf 2>/dev/null || true
  fi
}

already_installed() {
  [[ -x "$BIN/darkline" && -x "$BIN/darkline-desktop" && -f "$RECEIPT" ]] || return 1
  [[ "$(jq -r .channel "$RECEIPT" 2>/dev/null)" == stable ]] || return 1
  [[ "$(cd "$BIN" && pwd -P)" == "$(jq -r .root "$RECEIPT" 2>/dev/null)" ]]
}

if ! $FORCE && already_installed; then
  say "Darkline is installed; its own updater keeps it current"
  make_default
  exit 0
fi

if [[ ! -f "$RECEIPT" ]] && command -v pacman >/dev/null; then
  for pkg in darkline-bin darkline; do
    if pacman -Q "$pkg" &>/dev/null; then
      die "$pkg is installed from a package; remove it first so its updater doesn't fight pacman"
    fi
  done
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

curl -fsSL -o "$work/manifest.json" "$SERVICE"
version=$(jq -r '.release.version' "$work/manifest.json")
tarball_url=$(jq -r '.release.targets["linux-x64"].url' "$work/manifest.json")
tarball_sha=$(jq -r '.release.targets["linux-x64"].sha256' "$work/manifest.json")
sums_url=$(jq -r '.release.targets.sha256sums.url' "$work/manifest.json")
sig_url=$(jq -r '.release.targets["sha256sums-sig"].url' "$work/manifest.json")
tarball_name="${tarball_url##*/}"
[[ -n "$version" && -n "$tarball_url" && "$tarball_url" != null ]] || die "cannot read $SERVICE"

say "Installing Darkline $version (stable)"
curl -fsSL -o "$work/SHA256SUMS" "https://anoma.ly$sums_url"
curl -fsSL -o "$work/SHA256SUMS.sig" "https://anoma.ly$sig_url"
printf -- '-----BEGIN PUBLIC KEY-----\n%s\n-----END PUBLIC KEY-----\n' "$PUBLISHER_ED25519" >"$work/release.pub"
openssl pkeyutl -verify -pubin -inkey "$work/release.pub" -rawin -in "$work/SHA256SUMS" -sigfile "$work/SHA256SUMS.sig" >/dev/null 2>&1 ||
  die "SHA256SUMS does not carry the release key's signature; refusing to install"

curl -fsSL -o "$work/$tarball_name" "https://anoma.ly$tarball_url"
actual=$(sha256sum "$work/$tarball_name" | cut -d ' ' -f 1)
[[ "$actual" == "$tarball_sha" ]] || die "checksum mismatch for $tarball_name (expected $tarball_sha, got $actual)"
awk -v f="$tarball_name" -v h="$tarball_sha" '$1 == h && $2 == f { ok = 1 } END { exit !ok }' "$work/SHA256SUMS" ||
  die "SHA256SUMS does not list $tarball_name with the manifest's checksum"

mkdir "$work/unpacked"
tar -xzf "$work/$tarball_name" -C "$work/unpacked"

mkdir -p "$BIN" "$APPS"
for file in darkline darkline-desktop; do
  [[ -f "$work/unpacked/$file" ]] || die "$tarball_name has no $file"
  install -m 755 "$work/unpacked/$file" "$BIN/$file"
done

while IFS= read -r file; do
  install -Dm644 "$work/unpacked/$file" "$ICONS/${file#icons/}"
done < <(cd "$work/unpacked" && find icons -type f)
if [[ -f "$work/unpacked/$DESKTOP" ]]; then
  {
    sed "s|^Exec=[^ ]*|Exec=$BIN/darkline-desktop|" "$work/unpacked/$DESKTOP"
    echo "X-Reader-Installer=install.sh"
  } >"$work/$DESKTOP"
  chmod 644 "$work/$DESKTOP"
  mv -f "$work/$DESKTOP" "$APPS/$DESKTOP"
fi

# Receipt for Darkline's updater: only an install with this receipt in the
# folder the binaries run from replaces itself in place. A hand-copied binary
# would only link to the download page.
root="$(cd "$BIN" && pwd -P | sed 's/[\\"]/\\&/g')"
mkdir -p "$(dirname "$RECEIPT")"
printf '{"app":"darkline","artifact":"desktop","channel":"stable","method":"direct","root":"%s"}\n' "$root" >"$RECEIPT.next"
mv -f "$RECEIPT.next" "$RECEIPT"

command -v update-desktop-database >/dev/null && update-desktop-database "$APPS" 2>/dev/null || true
command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -q -t -f "$ICONS/hicolor" 2>/dev/null || true
[[ -d "$ICONS/hicolor" ]] && touch "$ICONS/hicolor" 2>/dev/null || true

make_default
say "Installed $("$BIN/darkline" --version) to $BIN and set as the default PDF handler"
