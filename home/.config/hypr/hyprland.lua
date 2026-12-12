local home = os.getenv("HOME")
local hypr_dir = home .. "/.config/hypr"
package.path = hypr_dir .. "/?.lua;" .. package.path

local theme_mod = require("theme")
local t = theme_mod.load()

-- Load modular Hyprland configuration
require("modules.monitors").setup()
require("modules.env").setup()
require("modules.autostart").setup()
require("modules.looknfeel").setup(t)
require("modules.input").setup()
require("modules.bindings").setup()
require("modules.rules").setup()

--hl.on("hyprland.start", function () 
--   hl.exec_cmd(terminal)
--   hl.exec_cmd("nm-applet")
--  hl.exec_cmd("qs & mako & hyprpaper & hypridle")
--end)

-- Sync Foot theme.ini
os.execute("mkdir -p " .. home .. "/.config/foot")
local foot = assert(io.open(home .. "/.config/foot/theme.ini", "w"))
foot:write(string.format(
    "[colors-dark]\nbackground=%s\nforeground=%s\nregular0=%s\nregular1=%s\nregular4=%s\nregular5=%s\nregular6=%s\nregular7=%s\n",
    t.bg, t.fg, t.surface, t.urgent, t.blue, t.accent_alt, t.accent, t.fg_muted
))
foot:close()

-- Sync Quickshell theme.json
--os.execute("mkdir -p " .. home .. "/.config/quickshell")
--local qs = assert(io.open(home .. "/.config/quickshell/theme.json", "w"))
--qs:write(string.format(
--    '{"name":"%s","bg":"#%s","surface":"#%s","overlay":"#%s","fg":"#%s","fgMuted":"#%s","accent":"#%s","accentAlt":"#%s","blue":"#%s","urgent":"#%s"}\n',
--    t.name, t.bg, t.surface, t.overlay, t.fg, t.fg_muted, t.accent, t.accent_alt, t.blue, t.urgent
--))
--qs:close()

-- Live-reload running Foot instances without restarting shells
os.execute("pkill -USR1 foot >/dev/null 2>&1")
