-- ============================================================================
-- 1. CORE SPEED & CLEAN UI OPTIONS
-- ============================================================================
vim.g.mapleader = " "
vim.g.maplocalleader = " "


local disabled_builtins = {
	"gzip",
	"zip",
	"zipPlugin",
	"tar",
	"tarPlugin",
	"getscript",
	"getscriptPlugin",
	"vimball",
	"vimballPlugin",
	"2html_plugin",
	"logipat",
	"rrhelper",
	"spellfile_plugin",
	"matchit",
}
for _, plugin in ipairs(disabled_builtins) do
	vim.g["loaded_" .. plugin] = 1
end

local opt = vim.opt
opt.number = true
opt.relativenumber = true
opt.cursorline = true -- Highlight active line so you never lose your cursor
opt.signcolumn = "yes:1" -- Fixed 1-char margin prevents text jitter
opt.scrolloff = 8 -- Keep 8 lines visible above/below cursor
opt.tabstop = 4
opt.shiftwidth = 4
opt.expandtab = true
opt.smartindent = true
opt.wrap = false
opt.clipboard = "unnamedplus"
opt.ignorecase = true
opt.smartcase = true
opt.updatetime = 150
opt.termguicolors = true
opt.splitright = true
opt.splitbelow = true
opt.swapfile = false
opt.laststatus = 3 -- Single clean global statusline across all splits
opt.cmdheight = 1
opt.pumheight = 10 -- Clean, compact popup menu
-- Blinking cursor: block in normal, thin bar in insert, underline in replace
opt.guicursor = "n-v-c-sm:block,i-ci-ve:ver25,r-cr-o:hor20,a:blinkwait400-blinkoff350-blinkon350-Cursor/lCursor"

-- Crisp, modern split borders & clean empty buffer lines (removes ugly '~')
opt.fillchars = {
	vert = "│",
	horiz = "─",
	horizup = "┴",
	horizdown = "┬",
	vertleft = "┤",
	vertright = "├",
	verthoriz = "┼",
	eob = " ",
}

-- ============================================================================
-- 2. COMPETITIVE KEYBINDINGS
-- ============================================================================
local map = vim.keymap.set

map("n", "<C-h>", "<C-w>h", { desc = "Left split" })
map("n", "<C-j>", "<C-w>j", { desc = "Bottom split" })
map("n", "<C-k>", "<C-w>k", { desc = "Top split" })
map("n", "<C-l>", "<C-w>l", { desc = "Right split" })

map("n", "<leader>w", "<cmd>w<cr>", { desc = "Save" })
map("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search" })

-- Classic 3-Pane Competitive Layout (<leader>3)
map("n", "<leader>3", function()
	vim.cmd("vsplit input.txt")
	vim.cmd("split output.txt")
	vim.cmd("wincmd h")
end, { desc = "3-pane competitive layout" })

-- Precompiled <bits/stdc++.h>: built once in the background, about 2x faster compiles.
-- Both F5 and CompetiTest use CXXFLAGS; the PCH is only used when the flags match.
local CXXFLAGS = { "-std=c++20", "-O2", "-DLOCAL" }
local PCH_DIR = vim.fn.stdpath("cache") .. "/cp-pch"
local function build_pch(force)
	local gch = PCH_DIR .. "/bits/stdc++.h.gch"
	if not force and (vim.uv or vim.loop).fs_stat(gch) then
		return
	end
	vim.fn.mkdir(PCH_DIR .. "/bits", "p")
	vim.system(
		{ "g++", "-std=c++20", "-x", "c++", "-E", "-H", "-o", "/dev/null", "-" },
		{ stdin = "#include <bits/stdc++.h>\n" },
		function(r)
			local hdr = (r.stderr or ""):match("^%.+ (%S+)")
			if not hdr then
				return
			end
			local cmd = vim.list_extend({ "g++" }, CXXFLAGS)
			vim.list_extend(cmd, { "-x", "c++-header", hdr, "-o", gch .. ".tmp" })
			vim.system(cmd, {}, function(b)
				if b.code == 0 then
					os.rename(gch .. ".tmp", gch)
				end
				vim.schedule(function()
					vim.notify(
						b.code == 0 and "PCH ready: bits/stdc++.h" or ("PCH build failed:\n" .. (b.stderr or "")),
						b.code == 0 and vim.log.levels.INFO or vim.log.levels.WARN
					)
				end)
			end)
		end
	)
end
vim.api.nvim_create_autocmd("FileType", {
	pattern = "cpp",
	once = true,
	callback = function()
		build_pch(false)
	end,
})
vim.api.nvim_create_user_command("CPpch", function()
	build_pch(true)
end, { desc = "Rebuild bits/stdc++.h PCH" })

-- One-Key Compile & Run (F5)
map("n", "<F5>", function()
	vim.cmd("w")
	local file = vim.fn.expand("%:p")
	local exe = vim.fn.expand("%:p:r")
	local dir = vim.fn.expand("%:p:h")
	local input_file = dir .. "/input.txt"

	local run_cmd = vim.fn.filereadable(input_file) == 1 and string.format('"%s" < "%s"', exe, input_file)
		or string.format('"%s"', exe)

	local full_cmd = string.format(
		'g++ %s -Wall -Wextra -I"%s" "%s" -o "%s" && %s',
		table.concat(CXXFLAGS, " "),
		PCH_DIR,
		file,
		exe,
		run_cmd
	)

	vim.cmd("botright 12split | terminal " .. full_cmd)
end, { desc = "Compile and run C++" })

-- ============================================================================
-- Custom User commands
-- ============================================================================

-- Custom Commands
-- Open Config file aka init.lua via ":Config"
vim.api.nvim_create_user_command("Config", function()
	vim.cmd.edit(vim.fn.stdpath("config") .. "/init.lua")
end, { desc = "Open init.lua" })



-- Keybind to open the init.lua file from any v-editor which is open
vim.keymap.set("n", "<leader>ec", "<cmd>Config<CR>", { desc = "Edit init.lua" })
vim.keymap.set("i", "==>", "⇒")
vim.keymap.set("i", "-->", "→")
vim.keymap.set("i", "-->*", "↠")

vim.api.nvim_create_user_command("Color", function()
Snacks.picker.colorschemes()
end, {desc = "Open the interactive, live color picking panel "})

vim.api.nvim_create_user_command("Fuck", function()
    vim.cmd("CellularAutomaton make_it_rain")
end,{desc = "FUCK YOUR DUMBASS CODE"})

vim.api.nvim_create_user_command("Cunt", function()
    vim.cmd("CellularAutomaton game_of_life")
end,{desc = "FUCK YOUR DUMBASS CODE"})
-- ============================================================================
-- 3. ULTRA-FAST UI & COMPETITIVE PLUGINS
-- ============================================================================
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath .. "/lua/lazy/init.lua") then
	vim.fn.system({
		"gh",
		"repo",
		"clone",
		"folke/lazy.nvim",
		lazypath,
		"--",
		"--filter=blob:none",
		"--branch=stable",
	})
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
	-- Project files: snacks.nvim picker + explorer (pure Lua, very fast)
	{
		"folke/snacks.nvim",
		lazy = false,
		priority = 900,
		opts = {
			picker = { enabled = true },
			explorer = { enabled = true, replace_netrw = true },
		},
		keys = {
			{ "<leader>ff", function() Snacks.picker.files() end, desc = "Find files" },
			{ "<leader>fg", function() Snacks.picker.grep() end, desc = "Grep in project" },
			{ "<leader>fw", function() Snacks.picker.grep_word() end, desc = "Grep word under cursor" },
			{ "<leader>fb", function() Snacks.picker.buffers() end, desc = "Open buffers" },
			{ "<leader>fr", function() Snacks.picker.recent() end, desc = "Recent files" },
			{ "<leader>fs", function() Snacks.picker.lsp_symbols() end, desc = "Symbols in file" },
			{ "<leader>fe", function() Snacks.explorer() end, desc = "File explorer" },
			{ "<leader>fc", function() Snacks.picker.colorschemes() end, desc = "Colorschemes (live preview)" },
		},
	},
    { "rcarriga/nvim-dap-ui", dependencies = {"mfussenegger/nvim-dap", "nvim-neotest/nvim-nio"} },
    {
  "folke/tokyonight.nvim",
  lazy = false,
  priority = 1000,
  opts = {
      style = "storm" -- tokyonight styles: storm, night, moon, day

  },
  config = function(_, opts)
        require("tokyonight").setup(opts)
        vim.cmd.colorscheme("nightfox") -- the scheme you picked; use "tokyonight" to switch back
      end,
},
	-- Colorscheme pack: browse them all live with <leader>fc
	-- (no Lua runs until you pick one, so startup cost is basically zero)
	{ "catppuccin/nvim", name = "catppuccin" },
	"rebelot/kanagawa.nvim",
	{ "rose-pine/neovim", name = "rose-pine" },
	"EdenEast/nightfox.nvim", -- nightfox, duskfox, carbonfox, terafox...
	"sainnhe/gruvbox-material",
	"sainnhe/everforest",
	"navarasu/onedark.nvim",
	"scottmckendry/cyberdream.nvim",
	"AlexvZyl/nordic.nvim",
	{ "bluz71/vim-moonfly-colors", name = "moonfly" },
	"Mofiqul/vscode.nvim",
	{ "projekt0n/github-nvim-theme", name = "github-theme" },

	-- Transparent background: lets your terminal's background image show behind the code
	-- :TransparentToggle or <leader>ft (remembers your choice between sessions)
	{
		"xiyaowong/transparent.nvim",
		lazy = false,
		opts = {
			extra_groups = { "NormalFloat", "FloatBorder", "SignColumn", "LineNr", "CursorLineNr", "EndOfBuffer" },
		},
		keys = {
			{ "<leader>ft", "<cmd>TransparentToggle<cr>", desc = "Toggle transparent background" },
		},
	},
    "eandrju/cellular-automaton.nvim",
    
    {
    'nvim-lualine/lualine.nvim',
    dependencies = { 'nvim-tree/nvim-web-devicons' }

    },
	{
		-- Makes Refactoring easier via rename all under said name
		-- To Use type :IncRename <New_Name>
		"smjonas/inc-rename.nvim",
		opts = {},
	},
	-- Shows the current keys the user is typing on screen
	{ -- Must write command :ShowKeysToggle 
		"nvzone/showkeys",
		cmd = "ShowkeysToggle",
		opts = {
			timeout = 1,
			maxkeys = 5,
            excluded_modes = {"i"},

			-- more opts
		},
	}, --Keeps the mouse centered on the screen when typing
	{
		"arnamak/stay-centered.nvim",
		lazy = false,
		opts = {
			skip_filetypes = {  "typescript" },
		},
	},
	-- Completion menu: blink.cmp (Rust fuzzy matcher, faster than nvim-cmp)
	-- Shows clangd suggestions (keywords, std:: members, your variables), snippets, buffer words, paths
	{
		"saghen/blink.cmp",
		version = "1.*", -- downloads the prebuilt Rust matcher
		event = "InsertEnter",
		dependencies = { "L3MON4D3/LuaSnip" },
		opts = {
			snippets = { preset = "luasnip" },
			keymap = {
				preset = "enter", -- <CR> accepts, <C-Space> opens menu, <C-e> closes
				["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
				["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
			},
			sources = { default = { "lsp", "snippets", "buffer", "path" } },
			completion = {
				list = { selection = { preselect = true, auto_insert = false } },
				documentation = { auto_show = true, auto_show_delay_ms = 200 },
				menu = { border = "rounded" },
			},
			signature = { enabled = true }, -- shows function arguments while typing
			fuzzy = { implementation = "prefer_rust_with_warning" },
		},
	},

	{
		"L3MON4D3/LuaSnip",
		version = "v2.*",
		lazy = true, -- loaded by blink.cmp on first InsertEnter
		dependencies = {
			"rafamadriz/friendly-snippets" --[[This is the library of premade luasnippets]],
		},
		config = function()
			local ls = require("luasnip")
			ls.filetype_extend("cpp", { "c" }) -- share C snippets like `main` with C++
			require("luasnip.loaders.from_vscode").lazy_load() -- friendly-snippets
			ls.setup({ update_events = "TextChanged,TextChangedI" }) -- updates mirrored loop vars as you type
			require("luasnip.loaders.from_lua").load({ paths = { vim.fn.stdpath("config") .. "/snippets" } })
			-- :Snips (or <leader>s) shows each trigger with the first line it expands to
			local function list_snips()
				local rows = {}
				for _, sn in ipairs(ls.get_snippets("cpp") or {}) do
					local body = sn:get_docstring()[1] or ""
					table.insert(rows, string.format("%-8s %s", sn.trigger, body))
				end
				table.sort(rows)
				print(table.concat(rows, "\n"))
			end
			vim.api.nvim_create_user_command("Snips", list_snips, { desc = "List C++ snippets" })
			vim.keymap.set("n", "<leader>s", list_snips, { desc = "List C++ snippets" })
			local function feed(k)
				vim.api.nvim_feedkeys(vim.keycode(k), "n", false)
			end
			vim.keymap.set({ "i", "s" }, "<Tab>", function()
				if ls.expand_or_locally_jumpable() then
					ls.expand_or_jump()
				else
					feed("<Tab>")
				end
			end, { silent = true })
			vim.keymap.set({ "i", "s" }, "<S-Tab>", function()
				if ls.locally_jumpable(-1) then
					ls.jump(-1)
				else
					feed("<S-Tab>")
				end
			end, { silent = true })
		end,
	},

	-- 2. Featherweight Statusline (<1ms load, zero background polling)
	{
		"nvim-lualine/lualine.nvim",
		config = function()
			require("lualine").setup({
				options = {
					theme = "auto", -- follows the active colorscheme
					icons_enabled = false, -- Crisp ASCII text, works on any terminal font
					component_separators = { left = "│", right = "│" },
					section_separators = { left = "", right = "" },
					globalstatus = true,
				},
				sections = {
					lualine_a = { "mode" },
					lualine_b = { { "filename", path = 1 } },
					lualine_c = {},
					lualine_x = { "filetype" },
					lualine_y = { "progress" },
					lualine_z = { "location" },
				},
			})
		end,
	},

	-- 3. Ultra-Thin Indent Guides (helps trace nested loops & DP blocks)
	{
		"lukas-reineke/indent-blankline.nvim",
		main = "ibl",
		event = "BufReadPost",
		config = function()
			require("ibl").setup({
				indent = { char = "│" },
				scope = { enabled = true, show_start = false, show_end = false },
			})
		end,
	},

	-- 4. Auto-close brackets & quotes
	{
		"windwp/nvim-autopairs",
		event = "InsertEnter",
		config = true,
	},

	-- 5. CompetiTest: test runner + Competitive Companion receiver
	{
		"xeluxee/competitest.nvim",
		dependencies = "MunifTanjim/nui.nvim",
		ft = "cpp", -- load with any C++ file so :CompetiTest exists and the receiver starts listening
		cmd = "CompetiTest",
		keys = {
			{ "<leader>r", "<cmd>CompetiTest run<cr>", desc = "CT: compile + run all tests" },
			{ "<leader>R", "<cmd>CompetiTest run_no_compile<cr>", desc = "CT: rerun without compiling" },
			{ "<leader>u", "<cmd>CompetiTest show_ui<cr>", desc = "CT: reopen last results" },
			{ "<leader>a", "<cmd>CompetiTest add_testcase<cr>", desc = "CT: add test case" },
			{ "<leader>e", "<cmd>CompetiTest edit_testcase<cr>", desc = "CT: edit test case" },
			{ "<leader>d", "<cmd>CompetiTest delete_testcase<cr>", desc = "CT: delete test case" },
			{ "<leader>p", "<cmd>CompetiTest receive problem<cr>", desc = "CT: receive problem (one-shot)" },
			{ "<leader>P", "<cmd>CompetiTest receive contest<cr>", desc = "CT: receive whole contest" },
			{ "<leader>t", "<cmd>CompetiTest receive testcases<cr>", desc = "CT: receive tests into this file" },
		},
		config = function()
			-- "A. Watermelon" -> "A_Watermelon" so file names stay shell-safe
			local function clean(name)
				return (name:gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", ""))
			end

			require("competitest").setup({
				floating_border = "rounded",
				floating_border_highlight = "FloatBorder",

				-- Compile / run: same flags as F5 + PCH; TLE after 2s like most judges
				compile_command = {
					cpp = {
						exec = "g++",
						args = vim.list_extend(
							vim.deepcopy(CXXFLAGS),
							{ "-Wall", "-I" .. PCH_DIR, "$(FNAME)", "-o", "$(FNOEXT)" }
						),
					},
				},
				run_command = { cpp = { exec = "./$(FNOEXT)" } },
				maximum_time = 2000,
				multiple_testing = -1, -- run tests in parallel on all cores
				output_compare_method = "squish", -- ignore trailing spaces / blank lines
				view_output_diff = true, -- highlight wrong characters in red

				-- THE FIX: normal a_input0.txt / a_output0.txt files (old .testcases files still auto-detected)
				testcases_use_single_file = false,
				testcases_auto_detect_storage = true,

				-- Bigger popup: test list on the left, then output|expected and input|stderr
				popup_ui = {
					total_width = 0.9,
					total_height = 0.85,
					layout = {
						{ 2, "tc" },
						{ 5, { { 1, "so" }, { 1, "eo" } } },
						{ 5, { { 1, "si" }, { 1, "se" } } },
					},
				},
				runner_ui = {
					interface = "popup",
					selector_show_nu = false,
					show_nu = true,
					viewer = { width = 0.6, height = 0.6, open_when_compilation_fails = true },
				},
				editor_ui = { popup_width = 0.42, popup_height = 0.6 },

				-- Competitive Companion: always listening (Windows browser reaches WSL through localhost)
				companion_port = 27121,
				start_receiving_persistently_on_setup = true,
				template_file = vim.fn.stdpath("config") .. "/templates/template.cpp",
				evaluate_template_modifiers = true,
				received_files_extension = "cpp",
				received_problems_prompt_path = false,
				received_problems_path = function(task, ext)
					return vim.fn.getcwd() .. "/" .. clean(task.name) .. "." .. ext
				end,
				received_contests_prompt_directory = false,
				received_contests_prompt_extension = false,
				received_contests_directory = function(task)
					return vim.fn.getcwd() .. "/" .. clean(task.group)
				end,
				received_contests_problems_path = function(task, ext)
					return clean(task.name) .. "." .. ext
				end,
				replace_received_testcases = true,
			})

			-- Verdict colors that pop on tokyonight-night
			local hl = vim.api.nvim_set_hl
			hl(0, "CompetiTestRunning", { fg = "#e0af68", bold = true })
			hl(0, "CompetiTestDone", { fg = "#7aa2f7" })
			hl(0, "CompetiTestCorrect", { fg = "#9ece6a", bold = true })
			hl(0, "CompetiTestWarning", { fg = "#ff9e64", bold = true })
			hl(0, "CompetiTestWrong", { fg = "#f7768e", bold = true })
		end,
	},
-- V zF to create a fold
	-- 6. Smear cursor: animated trail + spark particles when the cursor jumps
	{
		"sphamba/smear-cursor.nvim",
		event = "VeryLazy",
		opts = {
			cursor_color = "#7dcfff", -- tokyonight cyan
			smear_between_buffers = true,
            min_horizontal_distance_smear = 1.00,
            min_vertical_distance_smear = 1.00,
			smear_between_neighbor_lines = true,
			smear_insert_mode = true,
			vertical_bar_cursor_insert_mode = true,
			stiffness = 0.20, -- snappier head
			trailing_stiffness = 0.15, --orig 45
			damping = 0.85, -- adjust smear bounciness
			distance_stop_animating = 0.3, -- Default 0.3
			never_draw_over_target = true,-- Default true
			particles_enabled = true,
			particle_max_num = 1060, -- Default 60
			particle_max_lifetime = 1950, -- Default 250
			particle_gravity = 95, -- Default 15
			filetypes_disabled = { "lazy", "CompetiTest" },

		},
	},

	-- 7. C++ tooling: treesitter, clangd LSP, cppman docs
  {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
    opts = {
      ensure_installed = { "c", "cpp" },
      highlight = { enable = true },
    },
  },

  -- 2. LSP for semantic highlighting, hover help (K), and header jumps (gd)
    {
    "neovim/nvim-lspconfig",
    dependencies = { "saghen/blink.cmp" },
    config = function()
      vim.lsp.config("clangd", {
        capabilities = require("blink.cmp").get_lsp_capabilities(),
        cmd = {
          vim.fn.stdpath("data") .. "/clangd/bin/clangd", -- this config's own copy
          "--background-index",
          "--clang-tidy",
          "--header-insertion=never", -- Prevents annoying automatic #include insertions
          "--query-driver=/usr/bin/g++*", -- read g++ headers so bits/stdc++.h resolves
          "--completion-style=detailed",
        },
        init_options = {
          fallbackFlags = { "-std=c++20", "-Wall", "-Wextra" },
        },
      })
      vim.lsp.enable("clangd")

      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(args)
          local opts = { buffer = args.buf }
          -- Show type info & docs under cursor (Shift + k)
          vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
          -- Jump to header/declaration
          vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
          -- Show code actions (quick fixes, missing includes)
          vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
        end,
      })
    end,
  },
-- 3. Open cppreference docs inside Neovim for word under cursor
  {
    "madskjeldgaard/cppman.nvim",
    dependencies = { "MunifTanjim/nui.nvim" },
    config = function()
      local cppman = require("cppman")
      cppman.setup()
      vim.keymap.set("n", "<leader>cm", function()
        cppman.open_cppman_for(vim.fn.expand("<cword>"))
      end, { desc = "Open C++ docs for word under cursor" })
    end,
  },
}, {
	ui = { border = "rounded" },
	checker = { enabled = false },
	change_detection = { enabled = false },
})
