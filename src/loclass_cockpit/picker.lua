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

local function run_fzf(temporary_path, prompt, header)
	local command_parts = {
		"fzf",
		"--delimiter='\\t'",
		"--with-nth=1",
		"--prompt=" .. process.shell_quote(prompt),
		"--border",
		"--height=80%",
		"--layout=reverse",
	}

	if header and header ~= "" then
		table.insert(
			command_parts,
			"--header=" .. process.shell_quote(header)
		)
	end

	table.insert(command_parts, "<")
	table.insert(command_parts, process.shell_quote(temporary_path))

	local selection, error_message, exit_code = process.capture(
		table.concat(command_parts, " ")
	)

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

local function selected_value(selection, error_message)
	local _, value = selection:match("^([^\t]+)\t(.+)$")

	if not value then
		return nil, error_message
	end

	return value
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
		return "▶ " .. document.name
	end

	return string.format(
		"▶ %-34s [%s]",
		document.name,
		table.concat(markers, ", ")
	)
end

function M.choose_root_item(documents)
	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	file:write("＋ Neues Dokument\tnew\n")
	file:write("Installierte Packages anzeigen\tpackages\n")

	for _, document in ipairs(documents) do
		file:write(
			document_label(document),
			"\tdocument:",
			document.directory,
			"\n"
		)
	end

	file:write("Cockpit beenden\tquit\n")
	file:close()

	local selection, picker_error = run_fzf(
		temporary_path,
		"loclass-cockpit › "
	)

	if not selection then
		return nil, picker_error
	end

	local value, value_error = selected_value(
		selection,
		"Die Auswahl konnte nicht ausgewertet werden."
	)

	if not value then
		return nil, value_error
	end

	if value == "new" then
		return { kind = "new" }
	end

	if value == "packages" then
		return { kind = "packages" }
	end

	if value == "quit" then
		return { kind = "quit" }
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

function M.choose_packages(packages)
	if #packages == 0 then
		return {}
	end

	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	for _, package_id in ipairs(packages) do
		file:write(package_id, "\n")
	end

	file:close()

	local command = table.concat({
		"fzf",
		"--multi",
		"--prompt=" .. process.shell_quote("Packages › "),
		"--header=" .. process.shell_quote(
			"Tab: auswählen · Enter: übernehmen · Esc: keine Packages"
		),
		"--border",
		"--height=80%",
		"--layout=reverse",
		"<",
		process.shell_quote(temporary_path),
	}, " ")

	local selection, picker_error, exit_code = process.capture(command)

	os.remove(temporary_path)

	if exit_code == 1 or exit_code == 130 then
		return {}
	end

	if not selection then
		return nil, picker_error
	end

	local selected_packages = {}

	for line in selection:gmatch("[^\r\n]+") do
		local package_id = line:match("^%s*(.-)%s*$")

		if package_id ~= "" then
			table.insert(selected_packages, package_id)
		end
	end

	table.sort(selected_packages)

	return selected_packages
end

function M.choose_package(packages, prompt)
	if #packages == 0 then
		return nil
	end

	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	for _, package_id in ipairs(packages) do
		file:write(package_id, "\t", package_id, "\n")
	end

	file:close()

	local selection, picker_error = run_fzf(
		temporary_path,
		prompt or "Package › "
	)

	if not selection then
		return nil, picker_error
	end

	return selected_value(
		selection,
		"Die Package-Auswahl konnte nicht ausgewertet werden."
	)
end

function M.choose_value(label, values, required, current_value)
	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	if not required then
		local skip_label = "Nicht setzen"

		if current_value and current_value ~= "" then
			skip_label = "Aktuellen Wert beibehalten"
		end

		file:write(skip_label, "\t__skip__\n")
	end

	if current_value and current_value ~= "" then
		file:write(
			current_value,
			"  [aktuell]\t",
			current_value,
			"\n"
		)
	end

	for _, value in ipairs(values) do
		if value ~= current_value then
			file:write(value, "\t", value, "\n")
		end
	end

	file:close()

	local header

	if current_value and current_value ~= "" then
		header = "Aktueller Wert: " .. current_value
	end

	local selection, picker_error = run_fzf(
		temporary_path,
		label .. " › ",
		header
	)

	if not selection then
		return nil, picker_error
	end

	local value, value_error = selected_value(
		selection,
		"Die Feldauswahl konnte nicht ausgewertet werden."
	)

	if not value then
		return nil, value_error
	end

	if value == "__skip__" then
		return ""
	end

	return value
end

function M.choose_action(document)
	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	file:write("Im Editor öffnen\topen\n")
	file:write("Manifest anzeigen\tmanifest\n")
	file:write("Packages verwalten\tpackages\n")

	if document.runner then
		file:write("Dokument bauen\tbuild\n")
	end

	if document.pdf then
		file:write("PDF öffnen\toutput\n")
	end

	file:write("Zurück zur Dokumentauswahl\tback\n")
	file:write("Cockpit beenden\tquit\n")
	file:close()

	local selection, picker_error = run_fzf(
		temporary_path,
		document.name .. " › "
	)

	if not selection then
		return nil, picker_error
	end

	return selected_value(
		selection,
		"Die Aktion konnte nicht ausgewertet werden."
	)
end

function M.choose_package_action(document_name, configured_count)
	local temporary_path, file, error_message = create_temporary_file()

	if not file then
		return nil, error_message
	end

	file:write("Konfigurierte Packages anzeigen\tshow\n")
	file:write("Package hinzufügen\tadd\n")

	if configured_count > 0 then
		file:write("Package konfigurieren\tconfigure\n")
		file:write("Package entfernen\tremove\n")
	end

	file:write("Zurück zum Dokument\tback\n")
	file:close()

	local selection, picker_error = run_fzf(
		temporary_path,
		document_name .. " › Packages › "
	)

	if not selection then
		return nil, picker_error
	end

	return selected_value(
		selection,
		"Die Package-Aktion konnte nicht ausgewertet werden."
	)
end

return M
