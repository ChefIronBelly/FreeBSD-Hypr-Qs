-- ~/.config/hypr/modules/autostart.lua
local M = {}

local function spawn_once(comm_pattern, cmd, log_name)
    hl.exec_cmd(string.format(
        "sh -c 'ps -ax -o comm= | grep -Eqx \"%s\" || exec %s >>/tmp/%s.log 2>&1'",
        comm_pattern, cmd, log_name
    ))
end

function M.setup()
    hl.timer(function()
        hl.exec_cmd("sh -c '[ -n \"$DBUS_SESSION_BUS_ADDRESS\" ] && dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null || true'")
        spawn_once("foot", "foot --server", "foot")
        spawn_once("mako", "mako", "mako")
        spawn_once("hyprpaper", "hyprpaper", "hyprpaper")
        spawn_once("hypridle", "hypridle", "hypridle")
        spawn_once("qs|quickshell", "env QT_SCALE_FACTOR=1.1 qs", "qs")
    end, { timeout = 500, type = "oneshot" })
end

return M
