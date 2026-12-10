-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Personal overrides from the old bindings.conf.
-- The Omarchy defaults already cover Terminal, Browser, File manager, Tmux,
-- Editor, Music, Music TUI, Docker, Obsidian, Passwords, ChatGPT, Email,
-- YouTube, Google Messages, X, and X Post.

-- Replace default bindings that we don't want (Omawrite, Agent, Hey Calendar, Hey Email).
hl.unbind("SUPER + SHIFT + C")
hl.unbind("SUPER + SHIFT + CTRL + C")
hl.unbind("SUPER + CTRL + ALT + D")
hl.unbind("SUPER + SHIFT + ALT + A")
hl.unbind("SUPER + SHIFT + G")
hl.unbind("SUPER + SHIFT + E")
hl.unbind("SUPER + SHIFT + ALT + E")

-- Music apps. Omarchy's default binds SUPER + SHIFT + M to Spotify, so unbind
-- it first, then give the key to spotifast and move Spotify to a free combo.
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + SHIFT + M", "Spotifast", { launch = "spotifast", focus = "spotifast" })
o.bind("SUPER + CTRL + SHIFT + M", "Music (Spotify)", { omarchy = "spotify" })

-- Extra application bindings.
o.bind("SUPER + SHIFT + CTRL + B", "Browser (Work)", "uwsm-app -- google-chrome-stable --new-window")
-- SUPER + SHIFT + T (Activity) is already bound by Omarchy's defaults; binding
-- it again made every press launch two btop windows.
-- `focus = true` makes Omarchy focus the first window whose class or title
-- contains the word "WhatsApp", so a browser tab or a document titled
-- "WhatsApp ..." steals the key and the app never opens. Match the web app
-- window class instead (brave-web.whatsapp.com__-Default, chrome-... etc.).
o.bind("SUPER + SHIFT + G", "WhatsApp",
  "omarchy-launch-or-focus-webapp 'web.whatsapp.com__' 'https://web.whatsapp.com/'")
o.bind("SUPER + SHIFT + CTRL + SLASH", "Passwords (quick access)", "uwsm-app -- 1password --quick-access")
o.bind("SUPER + SHIFT + ALT + A", "Gemini", { webapp = "https://gemini.google.com" })
o.bind("SUPER + SHIFT + CTRL + T", "Google Tasks",
  { webapp = "https://tasks.google.com/mobile/list/~default", focus = true })
o.bind("SUPER + SHIFT + C", "Google Calendar", { webapp = "https://calendar.google.com" })
o.bind("SUPER + SHIFT + CTRL + C", "Omarchy calendar", "omarchy-shell shell toggle omarchy.clock")
o.bind("SUPER + SHIFT + E", "Gmail", { webapp = "https://mail.google.com", focus = true })
o.bind("SUPER + SHIFT + R", "Omaread", { launch = "omaread" })
o.bind("SUPER + SHIFT + ALT + E", "Gmail compose",
  { webapp = "https://mail.google.com/mail/u/0/#inbox?compose=new" })

-- ChatGPT: the desktop app (openai-codex-desktop) instead of the web app that
-- Omarchy binds by default. Focus the running window (class "chatgpt") or
-- launch it when it is not open.
o.rebind("SUPER + SHIFT + A", "ChatGPT", { launch = "chatgpt", focus = "^chatgpt$" })

-- Voice assistant (optional). Install it with
-- install/optional/install_omassistant.sh, then add:
--   o.bind("F10", "Voice assistant",
--     "~/.config/omarchy/plugins/sarrietav-dev.omassistant/bin/omassistant-toggle")

-- Dictation uses Omarchy 4.5's stock Alt + Space and Right Alt bindings.

-- flea --default: begin. Written by `flea --default`; `flea --default off` removes the block whole.
hl.unbind("SUPER + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager", { launch = 'flea --gui' })
hl.unbind("SUPER + ALT + SHIFT + F")
o.bind("SUPER + ALT + SHIFT + F", "File manager (cwd)", { launch = 'flea --gui "$(omarchy-cmd-terminal-cwd)"' })
-- flea --default: end.

-- flea --picker: begin. Written by `flea --picker`; `flea --picker off` removes the block whole.
o.window("com.thisisgm.flea.picker", { tag = "+floating-window" })
-- flea --picker: end.

-- Personal notification shortcuts (SUPER+CTRL+N remains Night Light).
o.bind("SUPER + N", "Notification history", "omarchy-shell notifications showHistory")
o.bind("SUPER + ALT + N", "Toggle notification Focus", "omarchy-shell notifications toggleDnd")
