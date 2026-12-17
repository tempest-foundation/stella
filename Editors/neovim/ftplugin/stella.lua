if vim.b.did_ftplugin then
	return
end
vim.b.did_ftplugin = 1

local bufnr = vim.api.nvim_get_current_buf()

vim.bo[bufnr].commentstring = "// %s"
vim.bo[bufnr].comments = "s1:/*,mb:*,ex:*/,:///,://"
vim.bo[bufnr].suffixesadd = ".sl"
vim.bo[bufnr].include = [[\v^\s*(pub\s+)?import\s+]]
vim.bo[bufnr].define =
	[[\v^\s*(pub\s+|export\s+|extern\s+|const\s+)*(fn|macro|struct|union|enum|trait|mod|let)\s+]]
vim.opt_local.formatoptions:remove("t")
vim.opt_local.formatoptions:append("croql")

local undo = {
	"setlocal commentstring< comments< suffixesadd< include< define< formatoptions<",
}

local recommended = vim.g.stella_recommended_style
if recommended == nil then
	recommended = vim.g.filetype_recommended_style
end
if recommended == nil or recommended ~= 0 then
	vim.bo[bufnr].expandtab = false
	vim.bo[bufnr].tabstop = 4
	vim.bo[bufnr].shiftwidth = 4
	vim.bo[bufnr].softtabstop = 4
	table.insert(undo, "setlocal expandtab< tabstop< shiftwidth< softtabstop<")
end

local attached_folds = require("stella").attach(bufnr)
table.insert(undo, "silent! lua vim.treesitter.stop()")
if attached_folds then
	table.insert(undo, "setlocal foldmethod< foldexpr<")
end

vim.b.undo_ftplugin = table.concat(undo, " | ")
