local M = {}

function M.shell_quote(value)
	return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

function M.command_exists(command)
	local check = string.format("command -v %s >/dev/null 2>&1", M.shell_quote(command))

	local ok, _, code = os.execute(check)

	return ok == true and code == 0
end

function M.capture(command)
	local handle, error_message = io.popen(command)

	if not handle then
		return nil, error_message or "Kommando konnte nicht gestartet werden.", 1
	end

	local output = handle:read("*a")
	local ok, reason, code = handle:close()

	if ok == true then
		return output, nil, 0
	end

	return nil,
		string.format("Kommando fehlgeschlagen (%s, Exit-Code %s).", tostring(reason), tostring(code)),
		tonumber(code) or 1
end

function M.run(command)
	local ok, reason, code = os.execute(command)

	if ok == true then
		return 0
	end

	io.stderr:write(string.format("Kommando fehlgeschlagen (%s, Exit-Code %s).\n", tostring(reason), tostring(code)))

	return tonumber(code) or 1
end

function M.run_in_directory(directory, command)
	local wrapped_command = string.format("cd %s && %s", M.shell_quote(directory), command)

	return M.run(wrapped_command)
end

return M
