local M = {}

function M.setup()
    hl.monitor({
        output = "DP-1",
        mode = "preferred",
        position = "auto",
        scale = 1,
    })
end

return M
