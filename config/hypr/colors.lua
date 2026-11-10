-- Catppuccin Mocha palette, shared by hyprland.lua
local M = {
    base     = "1e1e2e",
    mantle   = "181825",
    crust    = "11111b",
    surface0 = "313244",
    surface1 = "45475a",
    text     = "cdd6f4",
    subtext  = "a6adc8",
    mauve    = "cba6f7",
    blue     = "89b4fa",
    sapphire = "74c7ec",
    green    = "a6e3a1",
    yellow   = "f9e2af",
    peach    = "fab387",
    red      = "f38ba8",
    pink     = "f5c2e7",
}

function M.rgba(hex, alpha)
    return "rgba(" .. hex .. (alpha or "ff") .. ")"
end

return M
