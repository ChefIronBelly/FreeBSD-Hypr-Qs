-- ~/.config/hypr/modules/autostart.lua
local M = {}

local scheduled = false

local function spawn_once(proc_name, cmd)
    hl.exec_cmd(string.format(
        "sh -c 'pgrep -x %s >/dev/null 2>&1 || exec %s >>/tmp/%s.log 2>&1'",
        proc_name, cmd, proc_name
    ))
end

function M.setup()
    if scheduled then
        return
    end
    scheduled = true

    hl.timer(function()
        hl.exec_cmd("sh -c '[ -n \"$DBUS_SESSION_BUS_ADDRESS\" ] && dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null || true'")
        spawn_once("foot", "foot --server")
        spawn_once("mako", "mako")
        spawn_once("hyprpaper", "hyprpaper")
        spawn_once("hypridle", "hypridle")
        hl.exec_cmd("sh -c 'sleep 1; pgrep -x qs >/dev/null 2>&1 || exec qs >>/tmp/qs.log 2>&1'")
    end, { timeout = 500, type = "oneshot" })
end

return M
