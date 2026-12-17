if vim.g.loaded_stella then
	return
end
vim.g.loaded_stella = 1

local stella = require("stella")
stella.register_parser()

vim.api.nvim_create_user_command("StellaBuildParser", function(cmd)
	local grammar_dir = cmd.args ~= "" and vim.fn.expand(cmd.args) or nil
	stella.build_parser({ grammar_dir = grammar_dir })
end, {
	nargs = "?",
	complete = "dir",
	desc = "Build and install the Stella Tree-sitter parser",
})
