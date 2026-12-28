return {
  -- autoformatting (the video used null-ls, which is archived)
  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    opts = require "configs.conform",
  },

  -- autosuggestions / diagnostics
  {
    "neovim/nvim-lspconfig",
    config = function()
      require "configs.lspconfig"
    end,
  },

  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = { "lua", "luadoc", "printf", "vim", "vimdoc", "c", "cpp", "cmake", "make" },
    },
  },

  -- debugger
  {
    "rcarriga/nvim-dap-ui",
    event = "VeryLazy",
    dependencies = { "mfussenegger/nvim-dap", "nvim-neotest/nvim-nio" },
    config = function()
      require "configs.dap"
    end,
  },
  {
    "jay-babu/mason-nvim-dap.nvim",
    event = "VeryLazy",
    dependencies = { "mason-org/mason.nvim", "mfussenegger/nvim-dap" },
    opts = { handlers = {} },
  },
  vim.api.nvim_create_user_command("Config", function()
	vim.cmd.edit(vim.fn.stdpath("config") .. "/init.lua")
    end, { desc = "Open init.lua" })

}
