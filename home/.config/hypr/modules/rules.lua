local M = {}

function M.setup()
    -- Focus-based border sizing
    hl.window_rule({
        name = "border-unfocused",
        match = {
            focus = false,
        },
        border_size = 1,
    })

    hl.window_rule({
        name = "border-focused",
        match = {
            focus = true,
        },
        border_size = 4,
    })

    hl.window_rule({
        name = "foot-opacity",
        match = {
            class = "^(foot|footclient)$",
        },
        opacity = "0.94 0.90",
    })

    hl.window_rule({
        name = "daemonarchy-screensaver",
        match = {
            class = "^(DaemonarchyScreensaver)$",
        },
        fullscreen = 1,
        no_anim = true,
        opacity = "1.0 1.0",
    })

    hl.layer_rule({
        name = "quickshell-blur",
        match = {
            namespace = "^(quickshell)$",
        },
        blur = true,
        ignore_alpha = 0.3,
    })

    hl.window_rule({
        name = "about-fastfetch",
        match = { class = "foot-about" },
        opacity = "0.94 0.90",
        float = true,
        center = true,
        size = { 640, 400 },
    })

    hl.window_rule({
        name = "zfs-status",
        match = { class = "foot-zfs" },
        opacity = "0.94 0.90",
        float = true,
        center = true,
        size = { 640, 440 },
    })
     -- Enable background blur behind Fuzzel
    hl.layer_rule({
        name = "fuzzel-blur",
        match = { namespace = "launcher" },
        blur = true,
        ignore_alpha = 0.5,
    })

end

return M
