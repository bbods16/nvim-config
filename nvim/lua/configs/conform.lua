return {
  formatters_by_ft = {
    lua = { "stylua" },
    c = { "clang-format" },
    cpp = { "clang-format" },
  },

  -- only C/C++ is formatted on save
  format_on_save = function(bufnr)
    local ft = vim.bo[bufnr].filetype
    if ft == "c" or ft == "cpp" then
      return { timeout_ms = 1000, lsp_format = "never" }
    end
  end,
}
