local process = require("loclass_cockpit.process")

local M = {}

local function first_output_line(command)
	local output = process.capture(command)

	if not output then
		return nil
	end

	local line = output:match("([^\r\n]+)")

	if line == "" then
		return nil
	end

	return line
end

function M.absolute_path(path)
	local command = string.format("realpath -m -- %s", process.shell_quote(path))

	return first_output_line(command)
end

function M.path_exists(path)
	local command = string.format("test -e %s", process.shell_quote(path))

	local ok, _, code = os.execute(command)

	return ok == true and code == 0
end

function M.is_directory(path)
	local command = string.format("test -d %s", process.shell_quote(path))

	local ok, _, code = os.execute(command)

	return ok == true and code == 0
end

function M.is_file(path)
	local command = string.format("test -f %s", process.shell_quote(path))

	local ok, _, code = os.execute(command)

	return ok == true and code == 0
end

function M.is_executable(path)
	local command = string.format("test -x %s", process.shell_quote(path))

	local ok, _, code = os.execute(command)

	return ok == true and code == 0
end

function M.find_entry_file(directory)
	local quoted_directory = process.shell_quote(directory)

	local main_file = first_output_line(
		string.format("find %s -maxdepth 3 -type f -name 'main.ldl' -print -quit 2>/dev/null", quoted_directory)
	)

	if main_file then
		return main_file
	end

	return first_output_line(
		string.format("find %s -maxdepth 3 -type f -name '*.ldl' -print -quit 2>/dev/null", quoted_directory)
	)
end

function M.find_runner(directory)
	local runner = directory .. "/loclass.lua"

	if M.is_file(runner) then
		return runner
	end

	return nil
end

function M.find_pdf(directory)
	local quoted_directory = process.shell_quote(directory)

	return first_output_line(
		string.format(
			"find %s -maxdepth 4 -type f -name '*.pdf' -print 2>/dev/null" .. " | sort | head -n 1",
			quoted_directory
		)
	)
end

function M.inspect_document(directory)
	local entry_file = M.find_entry_file(directory)

	if not entry_file then
		return nil
	end

	return {
		name = directory:match("([^/]+)$") or directory,
		directory = directory,
		entry_file = entry_file,
		runner = M.find_runner(directory),
		pdf = M.find_pdf(directory),
	}
end

function M.discover_documents(root)
	local command =
		string.format("find %s -mindepth 1 -maxdepth 1 -type d -print 2>/dev/null | sort", process.shell_quote(root))

	local output, error_message = process.capture(command)

	if not output then
		return nil, error_message
	end

	local documents = {}

	for directory in output:gmatch("[^\r\n]+") do
		local document = M.inspect_document(directory)

		if document then
			table.insert(documents, document)
		end
	end

	return documents
end

return M
