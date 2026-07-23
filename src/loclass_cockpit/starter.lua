local filesystem = require("loclass_cockpit.filesystem")
local process = require("loclass_cockpit.process")

local M = {}

local function remove_nested_git_repository(destination)
	local git_directory = destination .. "/.git"

	if not filesystem.path_exists(git_directory) then
		return 0
	end

	return process.run(
		"rm -rf -- " .. process.shell_quote(git_directory)
	)
end

local function resolve_local_starter(source)
	local template = source .. "/template"

	if filesystem.is_directory(template) then
		return template
	end

	return source
end

local function copy_local_starter(source, destination)
	local selected_source = resolve_local_starter(source)

	local create_exit_code = process.run(
		"mkdir -p -- " .. process.shell_quote(destination)
	)

	if create_exit_code ~= 0 then
		return nil, "Das Dokumentverzeichnis konnte nicht angelegt werden."
	end

	local copy_command = string.format(
		"cp -a %s/. %s/",
		process.shell_quote(selected_source),
		process.shell_quote(destination)
	)

	local copy_exit_code = process.run(copy_command)

	if copy_exit_code ~= 0 then
		process.run(
			"rm -rf -- " .. process.shell_quote(destination)
		)

		return nil, "Der lokale loclass-Starter konnte nicht kopiert werden."
	end

	if remove_nested_git_repository(destination) ~= 0 then
		process.run(
			"rm -rf -- " .. process.shell_quote(destination)
		)

		return nil, "Das eingebettete Git-Verzeichnis konnte nicht entfernt werden."
	end

	return true
end

local function create_temporary_directory()
	local output, error_message, exit_code =
		process.capture("mktemp -d 2>&1")

	if not output then
		return nil,
			error_message
				or (
					"Temporäres Verzeichnis konnte nicht angelegt werden "
					.. "(Exit-Code "
					.. tostring(exit_code)
					.. ")."
				)
	end

	local directory = output:match("([^\\r\\n]+)")

	if not directory or directory == "" then
		return nil, "mktemp hat kein temporäres Verzeichnis zurückgegeben."
	end

	return directory
end

local function clone_remote_starter(source, destination)
	if not process.command_exists("git") then
		return nil, "Git wurde nicht gefunden."
	end

	local temporary_directory, temporary_error =
		create_temporary_directory()

	if not temporary_directory then
		return nil, temporary_error
	end

	local checkout = temporary_directory .. "/starter"

	local command = string.format(
		"git clone --depth 1 -- %s %s",
		process.shell_quote(source),
		process.shell_quote(checkout)
	)

	local clone_exit_code = process.run(command)

	if clone_exit_code ~= 0 then
		process.run(
			"rm -rf -- "
				.. process.shell_quote(temporary_directory)
		)

		return nil, "Der loclass-Starter konnte nicht geklont werden."
	end

	local ok, error_message =
		copy_local_starter(checkout, destination)

	process.run(
		"rm -rf -- "
			.. process.shell_quote(temporary_directory)
	)

	return ok, error_message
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
