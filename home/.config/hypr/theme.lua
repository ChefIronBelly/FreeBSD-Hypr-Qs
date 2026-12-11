local state_file = (os.getenv("HOME") or "") .. "/.config/hypr/.active_theme"

local function get_active_name()
    local f = io.open(state_file, "r")
    if f then
        local name = f:read("*l")
        f:close()
        if name and name ~= "" then
            return name
        end
    end
    return "nord"
end

local M = {}

function M.set(name)
    local f = assert(io.open(state_file, "w"))
    f:write(name .. "\n")
    f:close()
end

function M.load()
    local t = require("themes." .. get_active_name())
    t.rgb = function(hex)
        return "rgb(" .. hex .. ")"
    end
    t.rgba = function(hex, alpha)
        return "rgba(" .. hex .. alpha .. ")"
    end
    return t
end

return M
