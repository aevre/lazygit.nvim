vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.opt.runtimepath:prepend(vim.fn.getcwd() .. "/../terminal.nvim")
vim.opt.runtimepath:prepend(vim.fn.getcwd() .. "/../win.nvim")

local terminal = require("terminal")
local original_open = terminal.open
local calls = {}
---@diagnostic disable-next-line: duplicate-set-field
terminal.open = function(cmd, opts)
	calls[#calls + 1] = { cmd = cmd, opts = opts }
	return { cmd = cmd, opts = opts }
end

local lazygit = require("lazygit")
local theme = require("lazygit.theme")
local cache = vim.fn.tempname()
local old_config_file = vim.env.LG_CONFIG_FILE

local ok, err = pcall(function()
	local color = theme.resolve_color({ fg = "ErrorMsg", bold = true })
	assert(color[1]:match("^#%x%x%x%x%x%x$"))
	assert(color[2] == "bold")

	local theme_path = cache .. ".yml"
	lazygit.setup({ configure = false, theme_path = theme_path })
	lazygit.open({ args = { "--debug" } })
	assert(#calls == 1)
	assert(vim.deep_equal(calls[1].cmd, { "lazygit", "--debug" }))

	lazygit.log({ configure = false })
	assert(vim.deep_equal(calls[2].cmd, { "lazygit", "log" }))

	local file = vim.fn.tempname()
	vim.fn.writefile({ "line" }, file)
	vim.cmd.edit(file)
	lazygit.log_file({ configure = false })
	assert(vim.deep_equal(calls[3].cmd, { "lazygit", "-f", file }))
	assert(calls[3].opts.cwd == vim.fn.fnamemodify(file, ":h"))

	vim.cmd.enew()
	local notified
	local original_notify = vim.notify
	vim.notify = function(message, level)
		notified = { message, level }
	end
	assert(lazygit.log_file({ configure = false }) == nil)
	vim.notify = original_notify
	assert(#calls == 3)
	assert(notified[2] == vim.log.levels.WARN)

	vim.env.LG_CONFIG_FILE = nil
	lazygit.open({ configure = true, theme_path = theme_path })
	assert(vim.uv.fs_stat(theme_path))
	assert(vim.env.LG_CONFIG_FILE:find(theme_path, 1, true))
	local next_path = cache .. "-next.yml"
	lazygit.open({
		configure = true,
		theme_path = next_path,
		config = { gui = { nerdFontsVersion = "2" } },
	})
	assert(vim.uv.fs_stat(next_path))
	assert(vim.env.LG_CONFIG_FILE:find(next_path, 1, true))
	assert(not vim.env.LG_CONFIG_FILE:find(theme_path, 1, true))
	assert(table.concat(vim.fn.readfile(next_path), "\n"):find('nerdFontsVersion: "2"', 1, true))
	lazygit.open({
		configure = true,
		theme_path = next_path,
		config = { gui = { nerdFontsVersion = "3" } },
	})
	assert(table.concat(vim.fn.readfile(next_path), "\n"):find('nerdFontsVersion: "3"', 1, true))

	local values = vim.tbl_deep_extend(
		"force",
		{ gui = { theme = {} } },
		{ gui = { nerdFontsVersion = "3" } }
	)
	assert(values.gui.theme ~= nil)
end)

terminal.open = original_open
vim.env.LG_CONFIG_FILE = old_config_file
assert(ok, err)
vim.cmd("qa!")
