local process = require("loclass_cockpit.process")

local M = {}

local function config_home()
	local xdg_config_home = os.getenv("XDG_CONFIG_HOME")

	if xdg_config_home and xdg_config_home ~= "" then
		return xdg_config_home
	end

	local home = os.getenv("HOME")

	if home and home ~= "" then
		return home .. "/.config"
	end

	return "."
end

function M.directory()
	return config_home() .. "/loclass-cockpit"
end

function M.root_file()
	return M.directory() .. "/root"
end

function M.load_root()
	local file = io.open(M.root_file(), "r")

	if not file then
		return nil
	end

	local root = file:read("*l")
	file:close()

	if not root then
		return nil
	end

	root = root:match("^%s*(.-)%s*$")

	if root == "" then
		return nil
	end

	return root
end

function M.save_root(root)
	local exit_code = process.run("mkdir -p -- " .. process.shell_quote(M.directory()))

	if exit_code ~= 0 then
		return nil, "Das Konfigurationsverzeichnis konnte nicht angelegt werden."
	end

	local file, error_message = io.open(M.root_file(), "w")

	if not file then
		return nil, error_message or "Das Dokument-Root konnte nicht gespeichert werden."
	end

	file:write(root, "\n")
	file:close()

	return true
end

function M.clear_root()
	local path = M.root_file()
	local file = io.open(path, "r")

	if not file then
		return true
	end

	file:close()

	local ok, error_message = os.remove(path)

	if not ok then
		return nil, error_message or "Das gespeicherte Dokument-Root konnte nicht entfernt werden."
	end

	return true
end

return M
