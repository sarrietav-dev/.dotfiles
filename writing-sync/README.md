# Writing sync

Keeps the Obsidian writing vault in `~/Documents/Writing` synchronized with the
Google Drive folder `Areas/Writing` (PARA). This replaces the Git/GitHub backup
that the vault used before.

Install or repair the complete setup:

```bash
bash ~/.dotfiles/install/install_writing_sync.sh
```

The normal dotfiles package installer also discovers this script. On Omarchy it
installs missing dependencies, links this package into your home directory, loads
the Google OAuth client from 1Password, authorizes Drive if needed, initializes
the first merge, and enables a systemd user timer.

## 1Password and authorization

The default item is **Google Personal Desktop Client**, ID
`cbzpnxwlattw4kvp6mslnnincy`, with fields named `client_id` and `client_secret`.
Unlock 1Password and enable its CLI integration before running setup, or sign in
with `op signin`. To select a different item or specify a vault:

```bash
WRITING_SYNC_OP_ITEM="Google Personal Desktop Client" \
WRITING_SYNC_OP_VAULT="Personal" \
bash ~/.dotfiles/install/install_writing_sync.sh
```

Secrets are fetched with `op item get` and kept out of output and process
arguments. They and the OAuth token live only in
`~/.config/rclone/rclone.conf` (mode `0600`), never in this repository.
If another Drive remote already uses the same OAuth client (for example
`books-drive`), its refresh token is reused so setup does not ask for the browser
again. Background sync uses that configuration and does not need 1Password
unlocked. A fresh machine without a reusable token requires browser
authorization.

## Behavior and repeat runs

- Local folder: `~/Documents/Writing`.
- Exact Drive folder ID: `1z7nI2WT84dAtfuKoNkZueZHK15gUsj4c` (`Areas/Writing`).
- Sync after login, then 15 minutes after each completed run while awake/online.
- On the first run, preview and merge both collections. The newer version wins
  same-path conflicts; overwritten files are backed up.
- Subsequent setup runs preserve the authorization and baseline and use normal
  incremental bisync. They never automatically resync an existing baseline.
- Both versions of ongoing conflicts are retained with numbered conflict names.
- Deletions propagate in both directions. Local backups are in
  `~/.local/share/writing-sync-backups/`; Drive backups are in the excluded
  `.writing-sync-backups/` folder inside `Areas/Writing`. Backups are not
  automatically pruned.
- Sync state is in `~/.local/state/writing-sync/`, outside the repository.
  Preserve it on the same machine; missing initialized snapshots stop setup
  rather than resurrecting deleted files. A fresh machine gets a new baseline.
- Setup rejects an existing remote with a different target. Changes to the OAuth
  client require reauthorization but preserve the sync baseline.

## What is not synced

The exclude file is `.config/writing-sync/filters.txt`:

- `.git/` stays local, so the vault's 179-commit history remains on this machine
  and is never pushed by this package. The GitHub remote is still configured in
  the repo; nothing in the dotfiles pushes to it.
- `.obsidian/workspace*` is per-device UI state.
- `.obsidian/themes/Omarchy/theme.css` is generated locally.
- `.trash/`, `.DS_Store`, and the remote backup folder are skipped.

## Android

Obsidian on Android cannot open a Google Drive folder directly, and the Google
Drive app does not mirror folders. Use a folder-pair app against the same
`Areas/Writing` folder. This path talks to Drive directly, so the desktop does
not need to be running:

1. Install Obsidian and **Autosync for Google Drive** (MetaCtrl, package
   `com.ttxapps.drivesync`).
2. Sign Autosync into the same Google account and create a **two-way** folder
   pair: local `Documents/Writing` and remote `Areas/Writing`.
3. Enable syncing of hidden files so `.obsidian` comes along. In the folder
   pair's exclusion patterns, enter `/.obsidian/workspace*`, `/.trash`, and
   `/.git` (one per line). Patterns without a leading slash match anywhere.
4. Run the first sync to an empty local folder, then open `Documents/Writing` as
   a vault in Obsidian. Obsidian's own guidance is to keep Android vaults under
   `Documents/`.
5. Exclude Autosync from Android battery optimization.

Edit a note on one device at a time and sync before switching. Both rclone and
Autosync keep conflicting versions as separate files instead of overwriting, but
the two tools run on independent schedules (rclone every 15 minutes, Autosync at
its own interval), so simultaneous edits create cleanup work.

Do not also install Google Drive for desktop on the machine running rclone. Do
not use Remotely Save's Google Drive mode for this vault: it requests the
`drive.file` scope and can only see folders it created itself, so it cannot
attach to `Areas/Writing`.

### Open source alternatives

Autosync for Google Drive is proprietary, as is FolderSync. Open source options:

- **Syncthing-Fork** (MPL-2.0, `com.github.catfriend1.syncthingfork`) syncs
  `Documents/Writing` directly between the phone and the desktop. Google Drive
  stays the desktop backup through rclone, so the phone does not talk to Drive.
  Both devices must be reachable for a sync to happen, which rules it out when
  the desktop is usually off. Use `.stignore` to skip `.git` and
  `.obsidian/workspace*`.
- **Termux + rclone bisync** is the only open source option that talks to Google
  Drive without a desktop. It uses the same `writing-drive` remote and filters
  as the desktop. Bisync keeps its baseline per machine and does not coordinate
  across devices, so never let the phone and desktop runs overlap. Android also
  kills background processes aggressively, so this needs Termux:Boot, cronie,
  and a battery optimization exemption.
- **Round Sync** (GPLv3) is an open source rclone GUI, but its "Bidirectional"
  option is not wired to `rclone bisync` in the released version (the backend
  returns `null` for that direction, upstream issue #17), so it only does
  one-way sync today.

## Commands

```bash
~/.local/bin/writing-sync preview                  # Dry-run upcoming changes
systemctl --user start writing-sync.service        # Sync now
systemctl --user list-timers writing-sync.timer    # Next scheduled sync
journalctl --user -u writing-sync.service -n 50    # Logs
systemctl --user disable --now writing-sync.timer  # Pause
```

After revoked/expired authorization, use `~/.local/bin/writing-sync-authorize`.
If existing credentials are unchanged it preserves the token; to explicitly
reauthorize the account run:

```bash
rclone config reconnect writing-drive: --config ~/.config/rclone/rclone.conf
```
