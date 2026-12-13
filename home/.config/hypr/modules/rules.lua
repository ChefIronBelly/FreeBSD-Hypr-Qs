local M = {}

function M.setup()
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
        fullscreen_state = "1 1",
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
end

return M
