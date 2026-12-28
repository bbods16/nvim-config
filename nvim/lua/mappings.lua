require "nvchad.mappings"

-- add yours here

local map = vim.keymap.set

map("n", ";", ":", { desc = "CMD enter command mode" })
map("i", "jk", "<ESC>")

-- map({ "n", "i", "v" }, "<C-s>", "<cmd> w <cr>")

-- F5 and all debugger keys: change them in lua/debug_settings.lua (:DebugSettings)
require("configs.debug_config").setup()
