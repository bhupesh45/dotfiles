return {
	{
		"nvim-treesitter/nvim-treesitter",
		branch = "main",
        version = false,
		lazy = false,
		build = ":TSUpdate",
		config = function()
			require("nvim-treesitter").install({
				"bash",
				"c",
				"cpp",
				"diff",
				"html",
				"java",
				"javascript",
				"jsdoc",
				"json",
				"jsonc",
				"lua",
				"luadoc",
				"luap",
				"markdown",
				"markdown_inline",
				"printf",
				"python",
				"query",
				"regex",
				"toml",
				"tsx",
				"typescript",
				"vim",
				"vimdoc",
				"xml",
				"yaml",
			})

			local disable_ts_indent = { c = true, cpp = true }

			vim.api.nvim_create_autocmd("FileType", {
				callback = function(args)
					local ft = vim.bo[args.buf].filetype
					if pcall(vim.treesitter.start, args.buf) and not disable_ts_indent[ft] then
						vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
					end
				end,
			})

			vim.api.nvim_create_autocmd("FileType", {
				pattern = { "c", "cpp" },
				callback = function()
					vim.opt_local.smartindent = true
					vim.opt_local.cindent = true
					vim.opt_local.expandtab = true
					vim.opt_local.shiftwidth = 4
					vim.opt_local.tabstop = 4
					vim.opt_local.softtabstop = 4
				end,
			})

			vim.keymap.set("n", "<C-space>", "van", { remap = true, desc = "Init treesitter selection" })
			vim.keymap.set("x", "<C-space>", "an", { remap = true, desc = "Increment treesitter selection" })
			vim.keymap.set("x", "<bs>", "in", { remap = true, desc = "Decrement treesitter selection" })
		end,
	},
	{
		"nvim-treesitter/nvim-treesitter-textobjects",
		branch = "main",
        version = false,
		config = function()
			require("nvim-treesitter-textobjects").setup({
				move = {
					set_jumps = true,
				},
			})

			local move = require("nvim-treesitter-textobjects.move")
			local modes = { "n", "x", "o" }

			local move_maps = {
				{ "]f", move.goto_next_start, "@function.outer", "Next function start" },
				{ "]c", move.goto_next_start, "@class.outer", "Next class start" },
				{ "]a", move.goto_next_start, "@parameter.inner", "Next argument start" },
				{ "]F", move.goto_next_end, "@function.outer", "Next function end" },
				{ "]C", move.goto_next_end, "@class.outer", "Next class end" },
				{ "]A", move.goto_next_end, "@parameter.inner", "Next argument end" },
				{ "[f", move.goto_previous_start, "@function.outer", "Prev function start" },
				{ "[c", move.goto_previous_start, "@class.outer", "Prev class start" },
				{ "[a", move.goto_previous_start, "@parameter.inner", "Prev argument start" },
				{ "[F", move.goto_previous_end, "@function.outer", "Prev function end" },
				{ "[C", move.goto_previous_end, "@class.outer", "Prev class end" },
				{ "[A", move.goto_previous_end, "@parameter.inner", "Prev argument end" },
			}

			for _, map in ipairs(move_maps) do
				vim.keymap.set(modes, map[1], function()
					map[2](map[3], "textobjects")
				end, { desc = map[4] })
			end
		end,
	},
}
