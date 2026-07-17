local filesystem = require("loclass_cockpit.filesystem")
local process = require("loclass_cockpit.process")

local M = {}

local function remove_nested_git_repository(destination)
	local git_directory = destination .. "/.git"

	if not filesystem.path_exists(git_directory) then
		return 0
	end

	return process.run("rm -rf -- " .. process.shell_quote(git_directory))
end

local function copy_local_starter(source, destination)
	local create_exit_code = process.run("mkdir -p -- " .. process.shell_quote(destination))

	if create_exit_code ~= 0 then
		return nil, "Das Dokumentverzeichnis konnte nicht angelegt werden."
	end

	local copy_command = string.format("cp -a %s/. %s/", process.shell_quote(source), process.shell_quote(destination))

	local copy_exit_code = process.run(copy_command)

	if copy_exit_code ~= 0 then
		process.run("rm -rf -- " .. process.shell_quote(destination))

		return nil, "Der lokale loclass-Starter konnte nicht kopiert werden."
	end

	if remove_nested_git_repository(destination) ~= 0 then
		return nil, "Das eingebettete Git-Verzeichnis konnte nicht entfernt werden."
	end

	return true
end

local function clone_remote_starter(source, destination)
	if not process.command_exists("git") then
		return nil, "Git wurde nicht gefunden."
	end

	local command =
		string.format("git clone --depth 1 -- %s %s", process.shell_quote(source), process.shell_quote(destination))

	local exit_code = process.run(command)

	if exit_code ~= 0 then
		process.run("rm -rf -- " .. process.shell_quote(destination))

		return nil, "Der loclass-Starter konnte nicht geklont werden."
	end

	if remove_nested_git_repository(destination) ~= 0 then
		return nil, "Das eingebettete Git-Verzeichnis konnte nicht entfernt werden."
	end

	return true
end

function M.create(source, destination)
	if filesystem.path_exists(destination) then
		return nil, "Das Zielverzeichnis existiert bereits."
	end

	if filesystem.is_directory(source) then
		return copy_local_starter(source, destination)
	end

	return clone_remote_starter(source, destination)
end

return M
