local M = {}

function M.setup()
    local mainMod = "SUPER"
    local terminal = "foot"
	local function term_cmd(cmd, app_id)
        local id_flag = app_id and (" --app-id " .. app_id) or ""
        local wait_key = "stty -echo -icanon min 1 time 0 2>/dev/null; " ..
                         "dd bs=1 count=1 >/dev/null 2>&1; " ..
                         "stty echo icanon 2>/dev/null"
        local inner = cmd .. "; " .. wait_key
        return hl.dsp.exec_cmd(
            terminal .. id_flag .. " -e /bin/sh -c " ..
            string.format("'%s'", inner:gsub("'", "'\\''"))
        )
    end
    local fileManager = "nautilus"
    local menu = "fuzzel"
    local surf = "chrome"
	local edit = "geany"

    -- Core apps & session
    hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
    local closeWindowBind = hl.bind(mainMod .. " + C", hl.dsp.window.close())
    -- closeWindowBind:set_enabled(false)

	-- ZFS pool health & dataset summary
    hl.bind(mainMod .. " + Z", term_cmd(
        "zpool status; echo '---'; zfs list -o name,used,avail,refer,mountpoint",
        "foot-zfs"
    ))
	-- System info / about (opens foot running fastfetch)
    hl.bind(mainMod .. " + A", term_cmd("fastfetch", "foot-about"))
	hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
    hl.bind(mainMod .. " + ALT + R", hl.dsp.reload_config())
    hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
    hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
	hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(menu))
    hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
    hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit")) -- dwindle only
    hl.bind(mainMod .. " + SHIFT + F", hl.dsp.exec_cmd(surf))
    hl.bind(mainMod .. " + SHIFT + G", hl.dsp.exec_cmd(edit))
    -- Cycle themes on the fly (writes .active_theme & triggers hyprctl reload)
    -- Cycle themes on the fly via apply-theme.sh
  -- Cycle themes on the fly via apply-theme.sh
    hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd(
        "sh -c 'cur=$(cat ~/.config/quickshell/active_theme 2>/dev/null || cat ~/.config/hypr/.active_theme 2>/dev/null); " ..
        "case \"$cur\" in " ..
        "  nord) next=tokyoNight ;; " ..
        "  tokyoNight|tokyonight) next=gruvbox ;; " ..
        "  gruvbox) next=miami ;; " ..
        "  *) next=nord ;; " ..
        "esac; " ..
        "mkdir -p ~/.config/hypr && printf \"%s\\n\" \"$next\" > ~/.config/hypr/.active_theme; " ..
        "$HOME/.config/quickshell/apply-theme.sh \"$next\"'"
    ))

    -- Move focus with mainMod + arrow keys
    hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
    hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
    hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
    hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

    -- Switch workspaces with mainMod + [0-9]
    -- Move active window to a workspace with mainMod + SHIFT + [0-9]
    for i = 1, 6 do
        local key = i % 6 -- 10 maps to key 0
        hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
        hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
    end

    -- Special workspace (scratchpad)
    hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
    hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

    -- FreeBSD audio (mixer), backlight, and media/OSD (F10-F12)
    hl.bind(mainMod .. " + F10", hl.dsp.exec_cmd(
        "sh -c 'mixer vol +5% >/dev/null; vol=$(mixer vol | awk -F: \"{print \\$2}\"); notify-send -h string:x-canonical-private-synchronous:osd \"Volume\" \"$vol\"'"
    ))
    hl.bind(mainMod .. " + SHIFT + F10", hl.dsp.exec_cmd(
        "sh -c 'mixer vol -5% >/dev/null; vol=$(mixer vol | awk -F: \"{print \\$2}\"); notify-send -h string:x-canonical-private-synchronous:osd \"Volume\" \"$vol\"'"
    ))
    hl.bind(mainMod .. " + F11", hl.dsp.exec_cmd(
        "sh -c 'backlight incr 5 >/dev/null; br=$(backlight | awk \"{print \\$1}\"); notify-send -h string:x-canonical-private-synchronous:osd \"Brightness\" \"${br}%\""
    ))
    hl.bind(mainMod .. " + SHIFT + F11", hl.dsp.exec_cmd(
        "sh -c 'backlight decr 5 >/dev/null; br=$(backlight | awk \"{print \\$1}\"); notify-send -h string:x-canonical-private-synchronous:osd \"Brightness\" \"${br}%\""
    ))
    hl.bind(mainMod .. " + F12", hl.dsp.exec_cmd(
        "sh -c 'playerctl play-pause; st=$(playerctl status 2>/dev/null || echo Idle); notify-send -h string:x-canonical-private-synchronous:osd \"Media\" \"$st\"'"
    ))

    -- Screenshots to file + clipboard (region & full screen)
    hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd(
        "sh -c 'dir=\"${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots\"; mkdir -p \"$dir\"; " ..
        "file=\"$dir/screen-$(date +%Y%m%d-%H%M%S).png\"; " ..
        "grim - | tee \"$file\" | wl-copy --type image/png && notify-send \"Screenshot\" \"Saved & copied full screen\"'"
    ))
    hl.bind(mainMod .. " + SHIFT + Print", hl.dsp.exec_cmd(
        "sh -c 'dir=\"${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots\"; mkdir -p \"$dir\"; " ..
        "file=\"$dir/region-$(date +%Y%m%d-%H%M%S).png\"; " ..
        "geom=$(slurp) || exit 0; " ..
        "grim -g \"$geom\" - | tee \"$file\" | wl-copy --type image/png && notify-send \"Screenshot\" \"Saved & copied region\"'"
    ))

    -- Scroll through existing workspaces with mainMod + scroll
    hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
    hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

    -- Move/resize windows with mainMod + LMB/RMB and dragging
    hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
    hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
end

return M
