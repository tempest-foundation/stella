local M = {}

local DEFAULT_REPO_URL = "https://github.com/tempest-foundation/stella"
local DEFAULT_GRAMMAR_LOCATION = "Editors/tree-sitter"

local uv = vim.uv or vim.loop

local function plugin_root()
	local source = debug.getinfo(1, "S").source
	if source:sub(1, 1) == "@" then
		source = source:sub(2)
	end
	return vim.fn.fnamemodify(source, ":p:h:h:h")
end

local function detect_local_grammar()
	local candidate = vim.fs.normalize(plugin_root() .. "/../tree-sitter")
	if uv.fs_stat(candidate .. "/grammar.js") then
		return candidate
	end
	return nil
end

local function shared_lib_ext()
	if vim.fn.has("win32") == 1 or vim.fn.has("win64") == 1 then
		return ".dll"
	end
	if vim.fn.has("macunix") == 1 then
		return ".dylib"
	end
	return ".so"
end

local config = {
	parser_url = nil,
	parser_location = nil,
	branch = "main",
	revision = nil,
	treesitter = {
		highlight = true,
		folds = false,
	},
}

local ts_update_autocmd_registered = false

local function install_info()
	local local_grammar = detect_local_grammar()
	if config.parser_url then
		local info = {
			url = config.parser_url,
			location = config.parser_location,
			branch = config.branch,
			revision = config.revision,
			files = { "src/parser.c" },
			generate = true,
			requires_generate_from_grammar = true,
		}
		return info
	end

	if local_grammar then
		return {
			url = local_grammar,
			path = local_grammar,
			files = { "src/parser.c" },
			generate = true,
			requires_generate_from_grammar = true,
		}
	end

	return {
		url = DEFAULT_REPO_URL,
		location = DEFAULT_GRAMMAR_LOCATION,
		branch = config.branch,
		revision = config.revision,
		files = { "src/parser.c" },
		generate = true,
		requires_generate_from_grammar = true,
	}
end

local function apply_nvim_treesitter_config()
	local ok, parsers = pcall(require, "nvim-treesitter.parsers")
	if not ok or type(parsers) ~= "table" then
		return
	end

	local info = install_info()
	if type(parsers.get_parser_configs) == "function" then
		local configs = parsers.get_parser_configs()
		configs.stella = {
			install_info = info,
			filetype = "stella",
		}
	else
		parsers.stella = {
			install_info = info,
		}
	end
end

--- Registers the Stella parser with Neovim and nvim-treesitter (if installed).
function M.register_parser()
	pcall(vim.treesitter.language.register, "stella", "stella")
	apply_nvim_treesitter_config()

	if not ts_update_autocmd_registered then
		ts_update_autocmd_registered = true
		vim.api.nvim_create_autocmd("User", {
			group = vim.api.nvim_create_augroup("StellaTreeSitter", { clear = true }),
			pattern = "TSUpdate",
			callback = apply_nvim_treesitter_config,
		})
	end
end

--- Configures the Stella Neovim plugin.
---@param opts? table
function M.setup(opts)
	if opts then
		config = vim.tbl_deep_extend("force", config, opts)
	end
	M.register_parser()
end

--- Attaches Tree-sitter highlighting (and optionally folds) to a Stella buffer.
---@param bufnr integer
---@return boolean folds_attached
function M.attach(bufnr)
	if not config.treesitter then
		return false
	end

	local has_parser = pcall(vim.treesitter.language.add, "stella")
	if not has_parser then
		return false
	end

	if config.treesitter.highlight ~= false then
		pcall(vim.treesitter.start, bufnr, "stella")
	end

	if config.treesitter.folds then
		local win = vim.fn.bufwinid(bufnr)
		if win ~= -1 then
			vim.wo[win].foldmethod = "expr"
			vim.wo[win].foldexpr = "v:lua.vim.treesitter.foldexpr()"
			return true
		end
	end

	return false
end

local function copy_file(src, dst)
	local data = vim.fn.readfile(src, "b")
	vim.fn.writefile(data, dst, "b")
end

local function run_cmd(cmd, cwd)
	if vim.system then
		local res = vim.system(cmd, { cwd = cwd, text = true }):wait()
		return res.code == 0, (res.stderr ~= "" and res.stderr or res.stdout) or ""
	end
	local out = vim.fn.system(cmd)
	return vim.v.shell_error == 0, out
end

--- Builds and installs the Stella Tree-sitter parser using the `tree-sitter` CLI.
---@param opts? { grammar_dir?: string, output_dir?: string }
---@return boolean ok
function M.build_parser(opts)
	opts = opts or {}
	local grammar_dir = opts.grammar_dir or detect_local_grammar()
	if not grammar_dir or not uv.fs_stat(grammar_dir .. "/grammar.js") then
		vim.notify(
			"stella.nvim: could not locate Editors/tree-sitter/grammar.js; pass grammar_dir",
			vim.log.levels.ERROR
		)
		return false
	end

	if vim.fn.executable("tree-sitter") ~= 1 then
		vim.notify(
			"stella.nvim: `tree-sitter` CLI not found in PATH",
			vim.log.levels.ERROR
		)
		return false
	end

	local output_dir = opts.output_dir or (vim.fn.stdpath("data") .. "/site/parser")
	vim.fn.mkdir(output_dir, "p")
	local output_path = vim.fs.normalize(output_dir .. "/stella" .. shared_lib_ext())

	local work_dir = vim.fn.tempname()
	vim.fn.mkdir(work_dir, "p")

	local ok = false
	local err = ""
	local cleanup = function()
		vim.fn.delete(work_dir, "rf")
	end

	local status, call_err = pcall(function()
		copy_file(grammar_dir .. "/grammar.js", work_dir .. "/grammar.js")
		for _, meta in ipairs({ "tree-sitter.json", "package.json" }) do
			local src = grammar_dir .. "/" .. meta
			if uv.fs_stat(src) then
				copy_file(src, work_dir .. "/" .. meta)
			end
		end

		local gen_ok, gen_out = run_cmd({ "tree-sitter", "generate" }, work_dir)
		if not gen_ok then
			err = "tree-sitter generate failed:\n" .. gen_out
			return
		end

		local build_ok, build_out = run_cmd(
			{ "tree-sitter", "build", "-o", output_path, work_dir },
			work_dir
		)
		if not build_ok then
			err = "tree-sitter build failed:\n" .. build_out
			return
		end

		ok = true
	end)

	cleanup()

	if not status then
		vim.notify("stella.nvim: " .. tostring(call_err), vim.log.levels.ERROR)
		return false
	end

	if not ok then
		vim.notify("stella.nvim: " .. err, vim.log.levels.ERROR)
		return false
	end

	pcall(vim.treesitter.language.add, "stella", { path = output_path })
	vim.notify("stella.nvim: installed parser to " .. output_path, vim.log.levels.INFO)
	return true
end

return M
