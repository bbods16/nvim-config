require("nvchad.configs.lspconfig").defaults()

-- same C++ version as F5 and the debugger
vim.lsp.config("clangd", { init_options = { fallbackFlags = { "-std=c++20" } } })
vim.lsp.enable { "clangd" }
