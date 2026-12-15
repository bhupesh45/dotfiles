local function find_local_venv()
	local start_dir = vim.fn.expand("%:p:h")
	if start_dir == "" then
		start_dir = vim.fn.getcwd()
	end

	local matches = vim.fs.find({ ".venv", "venv", "env" }, {
		path = start_dir,
		upward = true,
		type = "directory",
		limit = 5,
	})

	for _, dir in ipairs(matches) do
		local python = dir .. "/bin/python"
		if vim.fn.executable(python) == 1 then
			return dir, python
		end
	end

	local active = vim.env.VIRTUAL_ENV or vim.env.CONDA_PREFIX
	if active and vim.fn.executable(active .. "/bin/python") == 1 then
		return active, active .. "/bin/python"
	end

	return nil, nil
end

local function init_local_kernel()
	local venv, python = find_local_venv()
	if not venv then
		vim.notify("No local venv found; opening kernel picker.", vim.log.levels.INFO)
		vim.cmd("MoltenInit")
		return
	end

	local check = vim.system({ python, "-c", "import ipykernel" }):wait()
	if check.code ~= 0 then
		vim.notify(
			"ipykernel is not installed in " .. venv .. "\nRun: " .. python .. " -m pip install ipykernel",
			vim.log.levels.WARN
		)
		return
	end

	local project = vim.fn.fnamemodify(venv, ":h:t"):gsub("[^%w_-]", "_")
	if project == "" then
		project = "local"
	end
	local kernel_name = "venv-" .. project

	local data_home = vim.env.XDG_DATA_HOME or vim.fn.expand("~/.local/share")
	local spec_dir = data_home .. "/jupyter/kernels/" .. kernel_name
	vim.fn.mkdir(spec_dir, "p")

	local spec = vim.json.encode({
		argv = { python, "-m", "ipykernel_launcher", "-f", "{connection_file}" },
		display_name = "Python (" .. project .. ")",
		language = "python",
		env = {
			VIRTUAL_ENV = venv,
			PATH = venv .. "/bin:" .. (vim.env.PATH or ""),
		},
		metadata = { debugger = true },
	})
	vim.fn.writefile({ spec }, spec_dir .. "/kernel.json")

	vim.cmd("MoltenInit " .. kernel_name)
	vim.notify("Molten kernel: " .. python, vim.log.levels.INFO)
end

return {
	{
		"3rd/image.nvim",
		build = false,
		opts = {
			backend = "kitty",
			processor = "magick_cli",
			max_width = 100,
			max_height = 12,
			max_height_window_percentage = math.huge,
			max_width_window_percentage = math.huge,
			window_overlap_clear_enabled = true,
			window_overlap_clear_ft_ignore = {
				"cmp_menu",
				"cmp_docs",
				"blink-cmp-menu",
				"blink-cmp-documentation",
				"",
			},
			tmux_show_only_in_active_window = true,
		},
	},
	{
		"benlubas/molten-nvim",
		version = "^1.0.0",
		dependencies = { "3rd/image.nvim" },
		build = ":UpdateRemotePlugins",
		init = function()
			vim.g.python3_host_prog = vim.fn.expand("~/.venvs/nvim-jupyter/bin/python")
			vim.g.molten_image_provider = "image.nvim"
			vim.g.molten_output_win_max_height = 20
			vim.g.molten_auto_open_output = false
			vim.g.molten_virt_text_output = true
			vim.g.molten_virt_text_max_lines = 20
			vim.g.molten_output_virt_lines = true
			vim.g.molten_virt_lines_off_by_1 = false
			vim.g.molten_wrap_output = true
		end,
		keys = {
			{ "<leader>ji", init_local_kernel, desc = "Jupyter: Init local venv kernel" },
			{ "<leader>jI", ":MoltenInit<CR>", desc = "Jupyter: Pick kernel manually" },
			{ "<leader>jo", ":noautocmd MoltenEnterOutput<CR>", desc = "Jupyter: Enter output" },
			{ "<leader>jh", ":MoltenHideOutput<CR>", desc = "Jupyter: Hide output" },
			{ "<leader>jd", ":MoltenDelete<CR>", desc = "Jupyter: Delete cell output" },
			{ "<leader>jr", ":MoltenReevaluateCell<CR>", desc = "Jupyter: Re-run cell" },
		},
	},
	{
		"GCBallesteros/jupytext.nvim",
		lazy = false,
		opts = {
			style = "markdown",
			output_extension = "md",
			force_ft = "markdown",
		},
	},
	{
		"quarto-dev/quarto-nvim",
		ft = { "quarto", "markdown" },
		dependencies = {
			"jmbuhr/otter.nvim",
			"nvim-treesitter/nvim-treesitter",
		},
		opts = {
			lspFeatures = {
				languages = { "python", "bash" },
				chunks = "all",
				diagnostics = {
					enabled = true,
					triggers = { "BufWritePost" },
				},
				completion = { enabled = true },
			},
			codeRunner = {
				enabled = true,
				default_method = "molten",
			},
		},
		config = function(_, opts)
			local quarto = require("quarto")
			quarto.setup(opts)

			local function activate_if_real_buf(buf)
				if not vim.api.nvim_buf_is_valid(buf) or buf ~= vim.api.nvim_get_current_buf() then
					return
				end
				if vim.bo[buf].buftype ~= "" or not vim.bo[buf].buflisted then
					return
				end
				if vim.api.nvim_buf_get_name(buf) == "" then
					return
				end
				if vim.api.nvim_win_get_config(0).relative ~= "" then
					return
				end
				quarto.activate()
			end

			if vim.bo.filetype == "markdown" or vim.bo.filetype == "quarto" then
				activate_if_real_buf(vim.api.nvim_get_current_buf())
			end

			vim.api.nvim_create_autocmd("FileType", {
				pattern = { "markdown", "quarto" },
				callback = function(args)
					activate_if_real_buf(args.buf)
				end,
			})
		end,
		keys = {
			{
				"<leader>jc",
				function()
					require("quarto.runner").run_cell()
				end,
				desc = "Jupyter: Run cell",
			},
			{
				"<leader>ja",
				function()
					require("quarto.runner").run_above()
				end,
				desc = "Jupyter: Run cell and above",
			},
			{
				"<leader>jA",
				function()
					require("quarto.runner").run_all()
				end,
				desc = "Jupyter: Run all cells",
			},
			{
				"<leader>jl",
				function()
					require("quarto.runner").run_line()
				end,
				desc = "Jupyter: Run line",
			},
			{
				"<leader>jv",
				function()
					require("quarto.runner").run_range()
				end,
				mode = "v",
				desc = "Jupyter: Run visual selection",
			},
		},
	},
	{
		"MeanderingProgrammer/render-markdown.nvim",
		ft = { "markdown", "quarto" },
		dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
		opts = {
			completions = { lsp = { enabled = true } },
		},
	},
}
