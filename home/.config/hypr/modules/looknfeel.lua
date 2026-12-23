local M = {}

local function hex_color(hex, alpha_hex)
    if type(hex) ~= "string" then
        return "0xFF88C0D0"
    end
    local clean = hex:gsub("^#", ""):gsub("^0x", "")
    local a = alpha_hex or "FF"
    return "0x" .. a .. clean
end

function M.setup(t)
    t = t or {}
    local ok, theme = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/theme_colors.lua")
    theme = (ok and type(theme) == "table") and theme or {}

    local accent = theme.accent or t.accent or "88C0D0"
    local accent_alt = t.accent_alt or theme.accent_alt or "81A1C1"
    local overlay = t.overlay or theme.overlay or "4C566A"
    local bg = t.bg or theme.bg or "2E3440"

    hl.config({
        general = {
            gaps_in = 5,
            gaps_out = 10,
            border_size = 2,
            ["col.active_border"] = hex_color(accent),
            ["col.inactive_border"] = hex_color(overlay),
            resize_on_border = true,
            layout = "dwindle",
        },
        decoration = {
            rounding = 8,
            blur = {
                enabled = true,
                size = 8,
                passes = 3,
                popups = true,
                vibrancy = 0.2,
                vibrancy_darkness = 0.2,
            },
            shadow = {
                enabled = true,
                range = 12,
                render_power = 3,
                color = hex_color(bg, "EE"),
            },
        },
        animations = {
            enabled = true,
            bezier = {
                { "snappy", 0.25, 0.9, 0.3, 1.0 },
            },
            animation = {
                { "windows", 1, 3, "snappy", "popin 85%" },
                { "workspaces", 1, 3, "snappy", "slide" },
                { "layers", 1, 2, "snappy", "fade" },
            },
        },
        dwindle = {
            preserve_split = true,
        },
        misc = {
            disable_hyprland_logo = true,
            disable_autoreload = false,
        },
    })
end

return M
