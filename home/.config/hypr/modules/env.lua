local M = {}

function M.setup()
    local vars = {
        XDG_CURRENT_DESKTOP = "Hyprland",
        XDG_SESSION_TYPE = "wayland",
        XDG_SESSION_DESKTOP = "Hyprland",
        QT_QPA_PLATFORM = "wayland",
        MOZ_ENABLE_WAYLAND = "1",
        SDL_VIDEODRIVER = "wayland",
        _JAVA_AWT_WM_NONREPARENTING = "1",
    }

    for k, v in pairs(vars) do
        hl.env(k, v)
    end
end

-- Set cursor theme and size via environment variables
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")
return M
