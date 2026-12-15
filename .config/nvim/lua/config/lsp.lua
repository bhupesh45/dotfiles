local servers = {
	"lua_ls",
	"ts_ls",
	"vtsls",
	"html",
	"cssls",
	"pylsp",
	"bashls",
	"clangd",
	"emmet_language_server",
	"jdtls",
	"jsonls",
	"eslint",
	"gopls",
	"qmlls",
}

-- pylsp configuration
vim.lsp.config("pylsp", {
	settings = {
		pylsp = {
			plugins = {
				pycodestyle = {
					enabled = false,
				},
			},
		},
	},
})

vim.lsp.enable(servers)

-- Your existing diagnostic configuration
vim.diagnostic.config({
	virtual_text = true,
	underline = true,
	update_in_insert = false,
	severity_sort = true,
	float = {
		border = "rounded",
		source = true,
	},
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "󰅚 ",
			[vim.diagnostic.severity.WARN] = "󰀪 ",
			[vim.diagnostic.severity.INFO] = "󰋽 ",
			[vim.diagnostic.severity.HINT] = "󰌶 ",
		},
		numhl = {
			[vim.diagnostic.severity.ERROR] = "ErrorMsg",
			[vim.diagnostic.severity.WARN] = "WarningMsg",
		},
	},
})
