local process = require("loclass_cockpit.process")

local M = {}

local function create_temporary_file()
	local temporary_path = os.tmpname()
	local file, error_message = io.open(temporary_path, "w")

	if not file then
		return nil, nil, error_message
	end

	return temporary_path, file
end

local function run_fzf(temporary_path, prompt)
	local command = table.concat({
		"fzf",
		"--delimiter='\\t'",
		"--with-nth=1",
		"--prompt=" .. process.shell_quote(prompt),
		"--border",
		"--height=80%",
		"--layout=reverse",
		"<",
		process.shell_quote(temporary_path),
	}, " ")

	local selection, error_message, exit_code = process.capture(command)

	os.remove(temporary_path)

	if exit_code == 1 or exit_code == 130 then
		return nil
	end

	if not selection then
		return nil, error_message
	end

	selection = selection:gsub("[\r\n]+$", "")

	if selection == "" then
		return nil
	end

	return selection
end

local function document_label(document)
	local markers = {}

	if document.runner then
		table.insert(markers, "build")
	end

	if document.pdf then
		table.insert(markers, "PDF")
	end

	if #markers == 0 then
		return document.name
	end

	return string.format("%-36s [%s]", document.name, table.concat(markers, ", "))
end

function M.choose_root_item(documents)
	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	file:write("＋ Neues Dokument\tnew\n")

	for _, document in ipairs(documents) do
		file:write(document_label(document), "\tdocument:", document.directory, "\n")
	end

	file:write("Cockpit beenden\tquit\n")
	file:close()

	local selection, picker_error = run_fzf(temporary_path, "loclass-cockpit › ")

	if not selection then
		return nil, picker_error
	end

	local _, value = selection:match("^([^\t]+)\t(.+)$")

	if not value then
		return nil, "Die Auswahl konnte nicht ausgewertet werden."
	end

	if value == "new" then
		return {
			kind = "new",
		}
	end

	if value == "quit" then
		return {
			kind = "quit",
		}
	end

	local directory = value:match("^document:(.+)$")

	if not directory then
		return nil, "Die Dokumentauswahl ist ungültig."
	end

	for _, document in ipairs(documents) do
		if document.directory == directory then
			return {
				kind = "document",
				document = document,
			}
		end
	end

	return nil, "Das ausgewählte Dokument wurde nicht gefunden."
end

function M.choose_action(document)
	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	file:write("Im Editor öffnen\topen\n")

	if document.runner then
		file:write("Dokument bauen\tbuild\n")
	end

	if document.pdf then
		file:write("PDF öffnen\toutput\n")
	end

	file:write("Zurück zur Dokumentauswahl\tback\n")
	file:write("Cockpit beenden\tquit\n")
	file:close()

	local selection, picker_error = run_fzf(temporary_path, document.name .. " › ")

	if not selection then
		return nil, picker_error
	end

	local _, action = selection:match("^([^\t]+)\t(.+)$")

	if not action then
		return nil, "Die Aktion konnte nicht ausgewertet werden."
	end

	return action
end

return M
