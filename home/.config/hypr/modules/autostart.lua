-- ~/.config/hypr/modules/autostart.lua
local M = {}

hl.on("hyprland.start", function () 
--   hl.exec_cmd(terminal)
--   hl.exec_cmd("nm-applet")
   hl.exec_cmd("qs + mako + hyprpaper + hypridle")
 end)

return M
