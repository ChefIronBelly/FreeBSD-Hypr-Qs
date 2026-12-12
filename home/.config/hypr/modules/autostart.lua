-- ~/.config/hypr/modules/autostart.lua
local M = {}

function M.setup()
    hl.exec_cmd("dbus-update-activation-environment --all")
    hl.exec_cmd("qs + mako + hyprpaper + hypridle")
 --   hl.exec_cmd("foot --server")
end

return M
