return {
	"stevearc/conform.nvim",
	lazy = true,
	cmd = { "ConformInfo" },
	event = { "BufReadPre", "BufNewFile" },
	opts = {
		default_format_opts = {
			timeout_ms = 500,
			async = false,
			quiet = false,
			lsp_format = "fallback",
		},
		formatters_by_ft = {
			lua = { "stylua" },
			python = { "isort", "black" },
			rust = { "rustfmt", lsp_format = "fallback" },
			javascript = { "prettierd", "prettier", stop_after_first = true },
			typescript = { "biome" },
			javascriptreact = { "prettierd", "prettier", stop_after_first = true },
			typescriptreact = { "biome" },
			svelte = { "prettierd" },
			css = { "prettierd" },
			html = { "prettierd" },
			htmldjango = { "djlint" },
			json = { "prettierd" },
			yaml = { "prettierd" },
			markdown = function(bufnr)
				if vim.api.nvim_buf_get_name(bufnr):match("%.ipynb$") then
					return { "injected" }
				end
				return { "prettierd" }
			end,
			quarto = { "injected" },
			graphql = { "prettierd" },
			java = { "google-java-format" },
			go = { "goimports", "gofumpt" },
			xml = { "xmlformatter" },
		},
		formatters = {
			injected = {
				options = {
					ignore_errors = true,
				},
			},
		},
	},
	keys = {
		{
			"<leader>fm",
			function()
				local is_ipynb = vim.api.nvim_buf_get_name(0):match("%.ipynb$") ~= nil
				require("conform").format({
					timeout_ms = is_ipynb and 5000 or 500,
					async = true,
					lsp_format = "fallback",
				})
			end,
			mode = { "n", "v" },
			desc = "Format Buffer",
		},
		{
			"<leader>jf",
			function()
				require("conform").format({
					timeout_ms = 5000,
					async = true,
					formatters = { "injected" },
				})
			end,
			mode = { "n", "v" },
			desc = "Jupyter: Format code cells",
		},
	},
}
