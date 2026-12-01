---
name: media-playback-loop
description: >
  Diagnose and fix media that keeps pausing and resuming by itself: music or video
  that flips between play and pause every few seconds, audio that keeps cutting out,
  a headset whose buttons appear to fire on their own, two players fighting each
  other, or media keys being spammed. Works on Linux desktops with MPRIS players
  (Brave/Chromium, Spotify, mpv, VLC) and Wayland compositors such as
  Hyprland/Omarchy. Use this whenever the user asks why Spotify, a browser tab
  (YouTube, Udemy), or any player is "pausing and playing repeatedly", "pauses
  itself", "keeps stopping and starting", "cuts out every few seconds", or when
  playback only misbehaves with Bluetooth headphones.
---

# Media playback loop triage

Restarting the player, clearing caches, or reinstalling the browser rarely fixes this.
A play/pause loop almost always has one external caller toggling the player on a
schedule, so find the caller, then cut that specific path. Measure before and after
every change instead of assuming a fix worked.

Symptom shapes and where to look first:

- Regular, near-metronomic flip every 1 to 3 seconds: a device or daemon is sending
  media keys or MPRIS Play/Pause on a timer. Bluetooth headsets (AVRCP) are the usual
  source on Linux.
- Flips that track input activity: a stuck or repeating key, a keyboard remapper, or
  a hotkey daemon.
- Two players alternating: one keybinding reaching two MPRIS clients, or a proxy
  (`playerctld`, `mpris-proxy`) forwarding the same event twice.

## 1. Confirm the loop and which player it affects

`playerctl` is not installed on this machine, so use `busctl`:

```bash
busctl --user list --no-legend | awk '$1 ~ /^org\.mpris\.MediaPlayer2\./ {print $1}'
~/.claude/skills/media-playback-loop/scripts/watch-mpris.sh 15
```

The script prints each player and every PlaybackStatus transition for the sample
window. A clean 2 second cycle (for example `Playing` for 2 s, `Paused` for 2 s) means
a timer or a retrying device, not a codec hiccup. Note which players move; the one
that moves is the target the caller is hitting.

If no player is on the bus, the app is not publishing MPRIS, and the loop is internal
to that app. Stop here and inspect the app instead.

## 2. Find who sends Play/Pause

Watch method calls on the session bus and filter for transport methods:

```bash
timeout 20 dbus-monitor --session "type='method_call'" 2>/dev/null \
  | grep -A2 -E "member=(Play|Pause|PlayPause|Stop|Next|Previous)"
```

Each hit shows a `sender` and a `destination`. Resolve the sender to a process:

```bash
busctl --user status :1.95
```

That prints PID, `Comm`, and the full command line. In Omarchy the desktop shell
(`quickshell -p /usr/share/omarchy/shell`) is a frequent caller: it owns the
`media.*` IPC that the default Hyprland keybindings use.

## 3. If the shell is the caller, hunt the key source

The shell only toggles when something sends it a media key or an IPC call. On
Hyprland, `/usr/share/omarchy/default/hypr/bindings/media.lua` maps `XF86AudioPlay`
and `XF86AudioPause` to the shell's `media.playPause`. That includes media keys
injected by Bluetooth devices, which Hyprland exposes as virtual keyboards:

```bash
hyprctl devices -j | python3 -c '
import json,sys
for k in json.load(sys.stdin)["keyboards"]:
    print(k.get("name"))
'
```

Names containing `(avrcp)` are headset media controls. BlueZ turns AVRCP commands
from the headset into key events through `/dev/uinput`, and Hyprland treats them like
a keyboard. Check who owns that path:

```bash
sudo lsof /dev/uinput
```

Then capture the raw events to see the cadence and the keycode. Find the event device
in `/proc/bus/input/devices` (look for the `(AVRCP)` device and its `eventN`
handler), and run:

```bash
sudo python3 ~/.claude/skills/media-playback-loop/scripts/capture-keys.py /dev/input/event14 12
```

Keycode 201 is `KEY_PLAYPAUSE`, 164 is `KEY_PLAYPAUSE` on some maps too, 163 and 165
are previous/next. Events repeating every ~2 s with no button press prove the device
is emitting on its own. That is the loop: each event toggles the player, pausing
stops the Bluetooth audio stream, the headset asks for playback again, and the cycle
restarts.

## 4. Cut the path, then verify

Disable the one offending virtual device at runtime instead of disabling media keys
for every keyboard:

```bash
hyprctl eval 'hl.device({ name = "jbl-tune-770nc-(avrcp)", enabled = false })'
```

Use the exact name from `hyprctl devices`. Then rerun step 1 and confirm the status
stays `Playing` for the whole sample. Also confirm audio still reaches the headset
(`pactl get-default-sink`, `pactl list sink-inputs`).

Persist the rule only if the user wants it, and say what it costs. In Omarchy the
user layer is `~/.dotfiles/hypr/.config/hypr/input.lua` (symlinked to
`~/.config/hypr/input.lua`):

```lua
-- JBL Tune 770NC AVRCP spams KEY_PLAYPAUSE every 2s and toggles media.
hl.device({ name = "jbl-tune-770nc-(avrcp)", enabled = false })
```

Trade-off: the headset's own play/pause button stops controlling the laptop. On a
classic (non-Lua) Hyprland config the equivalent is a `device { name = ...; enabled =
false }` block, which needs a config reload instead of `hyprctl eval`.

## 5. When the caller is something else

- Another app calling MPRIS: check its config for a "pause media" integration
  (dictation tools, lock screens, notification silencers, idle daemons). Test it by
  quitting that app and resampling.
- A proxy forwarding twice: run only one of `playerctld` and the shell's media
  service, or scope the keybinding to a single player.
- Bluetooth links that keep failing (`Failure in Bluetooth audio transport` in
  `journalctl --user -b`): the transport dies, the headset retries, and the retry
  looks like a control command. Switching the card profile from `a2dp-sink-sbc_xq`
  to `a2dp-sink` (AAC) or plain SBC often stabilizes it. Check with
  `pactl list cards` for the `Active Profile`.
- Multipoint headsets connected to a phone as well: the phone's state can make the
  headset send commands. Ask the user to disconnect the second device as a test.

## Guardrails

- Do not restart or kill the user's player as a first move; it destroys the state you
  need and does not address the caller.
- Do not disable all media keybindings or the physical keyboard. Disable only the
  virtual device that is spamming.
- Re-measure after each change and report the before/after sample, so the user can
  see the loop is gone rather than trust a config edit.
- Never disable the input device without telling the user which button stops working.
