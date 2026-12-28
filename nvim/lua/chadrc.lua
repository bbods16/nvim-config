-- Same structure as nvconfig.lua: https://github.com/NvChad/ui/blob/v3.0/lua/nvconfig.lua
---@type ChadrcConfig
local M = {}

M.base46 = { theme = "catppuccin" }

-- :MasonInstallAll installs these
M.mason = { pkgs = { "clangd", "clang-format", "codelldb" } }

return M
