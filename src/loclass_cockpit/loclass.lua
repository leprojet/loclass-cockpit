local process = require("loclass_cockpit.process")

local M = {}

function M.command()
	local configured = os.getenv("LOCLASS_COMMAND")

	if configured and configured ~= "" then
		return configured
	end

	return "loclass"
end

function M.list_packages()
	local command = table.concat({
		process.shell_quote(M.command()),
		"packages",
		"list",
	}, " ")

	local output, error_message, exit_code = process.capture(command)

	if not output then
		return nil, error_message
			or string.format(
				"Package-Abfrage ist mit Exit-Code %s fehlgeschlagen.",
				tostring(exit_code)
			)
	end

	local packages = {}

	for line in output:gmatch("[^\r\n]+") do
		local package_id = line:match("^%s*(.-)%s*$")

		if package_id ~= "" then
			table.insert(packages, package_id)
		end
	end

	table.sort(packages)

	return packages
end

function M.show_manifest(file)
	local command = table.concat({
		process.shell_quote(M.command()),
		"manifest",
		"show",
		process.shell_quote(file),
	}, " ")

	local output, error_message, exit_code = process.capture(command)

	if not output then
		return nil, error_message
			or string.format(
				"Manifest-Abfrage ist mit Exit-Code %s fehlgeschlagen.",
				tostring(exit_code)
			)
	end

	return output
end

function M.update_manifest(file, title)
	local command = table.concat({
		process.shell_quote(M.command()),
		"manifest",
		"update",
		process.shell_quote(file),
		"--title",
		process.shell_quote(title),
		"2>&1",
	}, " ")

	local output, error_message, exit_code = process.capture(command)

	if not output then
		return nil, error_message
			or string.format(
				"Manifest-Aktualisierung ist mit Exit-Code %s fehlgeschlagen.",
				tostring(exit_code)
			)
	end

	return true
end

function M.describe_package(package_id)
	local json_path = os.tmpname()
	local jq_filter = [[
.fields[]
| [
    .name,
    .label,
    .type,
    (.required | tostring),
    (.choices // [] | join("\u001f"))
  ]
| @tsv
]]

	local inner_command = table.concat({
		process.shell_quote(M.command()),
		"packages",
		"describe",
		process.shell_quote(package_id),
		"--json",
		">",
		process.shell_quote(json_path),
		"&&",
		"jq",
		"-r",
		process.shell_quote(jq_filter),
		process.shell_quote(json_path),
	}, " ")

	local output, error_message, exit_code = process.capture(
		"(" .. inner_command .. ") 2>&1"
	)

	os.remove(json_path)

	if not output then
		return nil, error_message
			or string.format(
				"Package-Beschreibung ist mit Exit-Code %s fehlgeschlagen.",
				tostring(exit_code)
			)
	end

	local fields = {}

	for line in output:gmatch("[^\r\n]+") do
		local name, label, field_type, required, choices_source = line:match(
			"^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$"
		)

		if not name then
			return nil, "Die Package-Beschreibung konnte nicht ausgewertet werden."
		end

		local choices = {}

		for choice in choices_source:gmatch("[^\31]+") do
			if choice ~= "" then
				table.insert(choices, choice)
			end
		end

		table.insert(fields, {
			name = name,
			label = label,
			field_type = field_type,
			required = required == "true",
			choices = choices,
		})
	end

	return fields
end

function M.set_package(file, package_id, assignments)
	local command_parts = {
		process.shell_quote(M.command()),
		"manifest",
		"set-package",
		process.shell_quote(file),
		process.shell_quote(package_id),
	}

	for _, assignment in ipairs(assignments) do
		table.insert(command_parts, "--set")
		table.insert(command_parts, process.shell_quote(assignment))
	end

	table.insert(command_parts, "2>&1")

	local output, error_message, exit_code = process.capture(
		table.concat(command_parts, " ")
	)

	if not output then
		return nil, error_message
			or string.format(
				"Package %s konnte nicht konfiguriert werden (Exit-Code %s).",
				package_id,
				tostring(exit_code)
			)
	end

	return true
end

return M
