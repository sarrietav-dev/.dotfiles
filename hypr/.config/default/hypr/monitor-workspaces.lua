-- Local override, loaded before $OMARCHY_PATH because Hyprland's bootstrap
-- puts ~/.config first on package.path.
--
-- Keeps Hyprland's synthetic FALLBACK output out of Omarchy's per-monitor
-- workspace blocks. When the only monitor drops its link on sleep, Hyprland
-- creates FALLBACK; without this filter Omarchy gives it block 1 (11-20),
-- merges every workspace into it, and brings them back one slot to the right
-- once the monitor returns (upstream issues #16328 and #18274).
--
-- The packaged file is loaded with one condition edited, so Omarchy updates
-- to monitor-workspaces.lua still apply. If upstream changes that line or
-- adds the filter itself, the edit stops matching and the file runs as
-- shipped. Delete this file once upstream handles FALLBACK.

local path = (os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/monitor-workspaces.lua"
local file = assert(io.open(path, "r"))
local source = file:read("a")
file:close()

local pattern = "(not monitor%.is_mirror%s+and%s+monitor%.name%s+~=%s+gone)%s+then"
local edited = source:gsub(pattern, '%1 and monitor.name ~= "FALLBACK" then', 1)

return assert(load(edited, "@" .. path))()
