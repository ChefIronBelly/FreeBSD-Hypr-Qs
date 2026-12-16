local M = {
    name = "gruvbox",
    bg = "#282828",
    surface = "#3c3836",
    elevated = "#504945",
    border = "#665c54",
    fg = "#ebdbb2",
    bright = "#fbf1c7",
    muted = "#fe8019",
    accent = "#fabd2f",
    alert = "#fb4934",
    warn = "#fe8019",
    green = "#b8bb26",
    magenta = "#d3869b",
    cyan = "#8ec07c",
}

function M.apply()
    vim.o.background = "dark"
    vim.o.termguicolors = true

    -- Try matching installed colorscheme plugin first; fall back to built-in highlight sync
    local scheme_map = {
        nord = "nord",
        tokyoNight = "tokyonight",
        tokyonight = "tokyonight",
        gruvbox = "gruvbox",
    }
    local target = scheme_map[M.name]
    if target and pcall(vim.cmd.colorscheme, target) then
        return
    end

    -- Self-contained fallback palette (works with zero plugins installed)
    vim.cmd("highlight clear")
    if vim.fn.exists("syntax_on") == 1 then
        vim.cmd("syntax reset")
    end
    vim.g.colors_name = "quickshell_" .. M.name

    local hl = vim.api.nvim_set_hl
    hl(0, "Normal", { fg = M.fg, bg = "NONE" })
    hl(0, "NormalFloat", { fg = M.fg, bg = M.surface })
    hl(0, "FloatBorder", { fg = M.accent, bg = M.surface })
    hl(0, "CursorLine", { bg = M.surface })
    hl(0, "CursorLineNr", { fg = M.accent, bold = true })
    hl(0, "LineNr", { fg = M.border })
    hl(0, "Visual", { bg = M.elevated })
    hl(0, "StatusLine", { fg = M.bright, bg = M.surface })
    hl(0, "StatusLineNC", { fg = M.border, bg = M.bg })
    hl(0, "VertSplit", { fg = M.border })
    hl(0, "WinSeparator", { fg = M.border })
    hl(0, "Pmenu", { fg = M.fg, bg = M.surface })
    hl(0, "PmenuSel", { fg = M.bg, bg = M.accent, bold = true })
    hl(0, "Search", { fg = M.bg, bg = M.warn })
    hl(0, "IncSearch", { fg = M.bg, bg = M.accent })
    hl(0, "Comment", { fg = M.border, italic = true })
    hl(0, "String", { fg = M.green })
    hl(0, "Function", { fg = M.accent })
    hl(0, "Keyword", { fg = M.magenta })
    hl(0, "Statement", { fg = M.magenta })
    hl(0, "Type", { fg = M.cyan })
    hl(0, "Constant", { fg = M.warn })
    hl(0, "Identifier", { fg = M.muted })
    hl(0, "Error", { fg = M.alert, bold = true })
    hl(0, "DiagnosticError", { fg = M.alert })
    hl(0, "DiagnosticWarn", { fg = M.warn })
    hl(0, "DiagnosticInfo", { fg = M.accent })
    hl(0, "DiagnosticHint", { fg = M.cyan })
end

return M
