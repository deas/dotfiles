-- Extra autostart processes.
-- Omarchy's own startup commands live in default/hypr/autostart.lua.

-- herdr and the browser start as one tabbed group on workspace 1. herdr opens
-- as a group; the browser is added once both exist, in either order.
--
-- Startup triggers config reloads, and a reload wipes all Lua state
-- (subscriptions, timers, locals) while hyprland.start fires only once. So
-- "still to group" is a file in this session's runtime dir, and the watcher
-- is re-armed on every config load while it exists.
local pending = ("%s/hypr/%s/autostart-group"):format(os.getenv("XDG_RUNTIME_DIR"), os.getenv("HYPRLAND_INSTANCE_SIGNATURE"))

local function is_pending()
	local f = io.open(pending)
	return f and f:close()
end

local function group_them()
	local herdr = hl.get_window("class:herdr-app")
	local browser = hl.get_window("class:brave-browser")
	if is_pending() and herdr and herdr.group and browser then
		if not browser.group then
			herdr.group:add(browser)
		end
		os.remove(pending)
	end
end

local function watch()
	local later = function()
		hl.timer(group_them, { type = "oneshot", timeout = 500 })
	end
	hl.on("window.open", later)
	later() -- catch a window that opened while the watcher was gone
end

hl.on("hyprland.start", function()
	io.open(pending, "w"):close()
	watch()
	hl.exec_cmd("uwsm-app -- herdr-app", { workspace = "1 silent", group = "set" })
	hl.exec_cmd("omarchy-launch-browser", { workspace = "1 silent" })
end)

if is_pending() then
	watch()
end

-- Network indicator in the tray.
o.launch_on_start("nm-applet --indicator")
