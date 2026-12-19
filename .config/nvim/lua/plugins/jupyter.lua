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

local function install_molten_remove_comments_patch()
	local function remove_comments(content, lang)
		if type(content) ~= "string" or content == "" then
			return content
		end

		local ts_lang = vim.treesitter.language.get_lang(lang) or lang
		local ok_parser, parser = pcall(vim.treesitter.get_string_parser, content, ts_lang)
		if not ok_parser or not parser then
			return content
		end

		local trees = parser:parse()
		if not trees or not trees[1] then
			return content
		end

		local ok_query, query = pcall(vim.treesitter.query.parse, ts_lang, "(comment) @c")
		if not ok_query or not query then
			return content
		end

		local root = trees[1]:root()
		local lines = vim.split(content, "\n", { plain = true })
		local ranges = {}

		for _, node in query:iter_captures(root, content, root:start(), root:end_()) do
			local sr, sc, er, ec = node:range()
			table.insert(ranges, { sr, sc, er, ec })
		end

		table.sort(ranges, function(a, b)
			if a[1] ~= b[1] then
				return a[1] > b[1]
			end
			return a[2] > b[2]
		end)

		for _, r in ipairs(ranges) do
			local sr, sc, er, ec = r[1] + 1, r[2], r[3] + 1, r[4]
			if ec == 0 and er > sr then
				er = er - 1
				ec = #(lines[er] or "")
			end

			if sr == er then
				local line = lines[sr] or ""
				lines[sr] = line:sub(1, sc) .. line:sub(ec + 1)
			else
				local first = (lines[sr] or ""):sub(1, sc)
				local last = (lines[er] or ""):sub(ec + 1)
				lines[sr] = first .. last
				for i = er, sr + 1, -1 do
					table.remove(lines, i)
				end
			end
		end

		return table.concat(lines, "\n")
	end

	_G._remove_comments = remove_comments
	package.loaded["remove_comments"] = remove_comments
end

return {
	{
		"3rd/image.nvim",
		build = false,
		opts = {
			backend = "kitty",
			processor = "magick_cli",
			integrations = {
				markdown = {
					enabled = true,
					clear_in_insert_mode = true,
					only_render_image_at_cursor = false,
					filetypes = { "markdown", "quarto" },
				},
			},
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
			install_molten_remove_comments_patch()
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
		config = function()
			install_molten_remove_comments_patch()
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
		init = function()
			local local_bin = vim.fn.expand("~/.local/bin")
			if vim.fn.isdirectory(local_bin) == 1 and not (vim.env.PATH or ""):find(local_bin, 1, true) then
				vim.env.PATH = local_bin .. ":" .. (vim.env.PATH or "")
			end

			vim.api.nvim_create_autocmd("BufReadPre", {
				pattern = "*.ipynb",
				callback = function(args)
					local file = vim.api.nvim_buf_get_name(args.buf)
					if file == "" or vim.fn.filereadable(file) == 0 then
						return
					end

					local lines = vim.fn.readfile(file, "", 5)
					local first_nonempty = ""
					for _, line in ipairs(lines) do
						local trimmed = vim.trim(line)
						if trimmed ~= "" then
							first_nonempty = trimmed
							break
						end
					end

					if first_nonempty == "" then
						vim.fn.writefile({
							'{"cells":[],"metadata":{"kernelspec":{"display_name":"Python 3","language":"python","name":"python3"}},"nbformat":4,"nbformat_minor":5}',
						}, file)
						return
					elseif not first_nonempty:match("^{") and vim.fn.executable("jupytext") == 1 then
						local tmp_md = vim.fn.tempname() .. ".md"
						vim.fn.writefile(vim.fn.readfile(file), tmp_md)
						local res = vim.system({ "jupytext", "--to", "ipynb", "-o", file, tmp_md }):wait()
						vim.fn.delete(tmp_md)
						if res.code ~= 0 then
							vim.notify("jupytext conversion failed: " .. (res.stderr or ""), vim.log.levels.ERROR)
							return
						end
					end

					-- Ensure metadata.kernelspec.language exists so jupytext.nvim never indexes nil
					local py = vim.g.python3_host_prog or "python3"
					vim.system({
						py,
						"-c",
						[[
import json, sys
p = sys.argv[1]
with open(p, "r", encoding="utf-8") as f:
    nb = json.load(f)
meta = nb.setdefault("metadata", {})
ks = meta.get("kernelspec")
if not isinstance(ks, dict) or not ks.get("language"):
    meta["kernelspec"] = {"display_name": "Python 3", "language": "python", "name": "python3"}
    with open(p, "w", encoding="utf-8") as f:
        json.dump(nb, f, indent=1)
]],
						file,
					}):wait()
				end,
			})
		end,
		config = function(_, opts)
			require("jupytext").setup(opts)
			local ok, utils = pcall(require, "jupytext.utils")
			if ok and type(utils.get_ipynb_metadata) == "function" then
				local orig_get_metadata = utils.get_ipynb_metadata
				utils.get_ipynb_metadata = function(filename)
					local ok_call, res = pcall(orig_get_metadata, filename)
					if ok_call and res and res.language then
						return res
					end
					local fallback_ext = (utils.language_extensions and utils.language_extensions.python) or ".py"
					return { language = "python", extension = fallback_ext }
				end
			end
		end,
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
			file_types = { "markdown", "quarto" },
			render_modes = { "n", "c", "t" },
			anti_conceal = {
				enabled = false,
			},
			win_options = {
				conceallevel = { rendered = 3 },
				concealcursor = { rendered = "nc" },
			},
			completions = { lsp = { enabled = true } },
			heading = {
				sign = false,
				width = "full",
				left_pad = 1,
				border = true,
				border_virtual = true,
			},
			code = {
				sign = false,
				style = "full",
				width = "block",
				left_pad = 2,
				right_pad = 2,
				border = "thin",
				conceal_delimiters = true,
			},
			pipe_table = {
				preset = "round",
			},
			bullet = {
				left_pad = 1,
			},
			quote = {
				repeat_linebreak = true,
			},
			html = {
				enabled = true,
				comment = { conceal = true },
			},
			latex = {
				enabled = true,
				converter = { "utftex", "latex2text" },
			},
		},
		keys = {
			{ "<leader>jm", "<cmd>RenderMarkdown buf_toggle<CR>", desc = "Jupyter: Toggle Markdown render" },
		},
	},
}
