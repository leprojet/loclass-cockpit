local process = require("loclass_cockpit.process")

local M = {}

local MANIFEST_PACKAGE_FILTER = [[
def package_map:
  if (.packages? | type) == "object" then
    .packages
  elif (.package_configurations? | type) == "object" then
    .package_configurations
  elif (.manifest?.packages? | type) == "object" then
    .manifest.packages
  elif (.manifest?.package_configurations? | type) == "object" then
    .manifest.package_configurations
  else
    {}
  end;
]]

local function command_error(message, exit_code)
	return string.format(
		"%s (Exit-Code %s).",
		message,
		tostring(exit_code)
	)
end

local function run_loclass(arguments, error_message)
	local command_parts = {
		process.shell_quote(M.command()),
	}

	for _, argument in ipairs(arguments) do
		table.insert(command_parts, process.shell_quote(argument))
	end

	table.insert(command_parts, "2>&1")

	local output, capture_error, exit_code = process.capture(
		table.concat(command_parts, " ")
	)

	if not output then
		return nil,
			capture_error or command_error(error_message, exit_code)
	end

	return output
end

local function query_manifest(file, jq_filter, jq_arguments)
	local json_path = os.tmpname()
	local command_parts = {
		process.shell_quote(M.command()),
		"manifest",
		"show",
		process.shell_quote(file),
		"--json",
		">",
		process.shell_quote(json_path),
		"&&",
		"jq",
		"-r",
	}

	for _, argument in ipairs(jq_arguments or {}) do
		table.insert(command_parts, argument)
	end

	table.insert(command_parts, process.shell_quote(jq_filter))
	table.insert(command_parts, process.shell_quote(json_path))

	local output, error_message, exit_code = process.capture(
		"(" .. table.concat(command_parts, " ") .. ") 2>&1"
	)

	os.remove(json_path)

	if not output then
		return nil,
			error_message
				or command_error(
					"Das Manifest konnte nicht ausgewertet werden",
					exit_code
				)
	end

	return output
end

function M.command()
	local configured = os.getenv("LOCLASS_COMMAND")

	if configured and configured ~= "" then
		return configured
	end

	return "loclass"
end

function M.list_packages()
	local output, error_message = run_loclass(
		{
			"packages",
			"list",
		},
		"Die Package-Abfrage ist fehlgeschlagen"
	)

	if not output then
		return nil, error_message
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
	return run_loclass(
		{
			"manifest",
			"show",
			file,
		},
		"Die Manifest-Abfrage ist fehlgeschlagen"
	)
end

function M.update_manifest(file, title)
	local output, error_message = run_loclass(
		{
			"manifest",
			"update",
			file,
			"--title",
			title,
		},
		"Das Manifest konnte nicht aktualisiert werden"
	)

	if not output then
		return nil, error_message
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
		return nil,
			error_message
				or command_error(
					"Die Package-Beschreibung ist fehlgeschlagen",
					exit_code
				)
	end

	local fields = {}

	for line in output:gmatch("[^\r\n]+") do
		local name, label, field_type, required, choices_source = line:match(
			"^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$"
		)

		if not name then
			return nil,
				"Die Package-Beschreibung konnte nicht ausgewertet werden."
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

function M.configured_packages(file)
	local jq_filter = MANIFEST_PACKAGE_FILTER .. [[
package_map
| to_entries[]
| [.key, (.value | tojson)]
| @tsv
]]

	local output, error_message = query_manifest(file, jq_filter)

	if not output then
		return nil, error_message
	end

	local packages = {}

	for line in output:gmatch("[^\r\n]+") do
		local package_id, configuration = line:match(
			"^([^\t]+)\t(.*)$"
		)

		if not package_id then
			return nil,
				"Die Package-Liste des Manifests konnte nicht ausgewertet werden."
		end

		table.insert(packages, {
			package_id = package_id,
			configuration = configuration,
		})
	end

	table.sort(packages, function(left, right)
		return left.package_id < right.package_id
	end)

	return packages
end

function M.package_configuration(file, package_id)
	local jq_filter = MANIFEST_PACKAGE_FILTER .. [[
(package_map[$package] // {})
| to_entries[]
| [
    .key,
    (.value | if type == "string" then . else tostring end)
  ]
| @tsv
]]

	local output, error_message = query_manifest(
		file,
		jq_filter,
		{
			"--arg",
			"package",
			process.shell_quote(package_id),
		}
	)

	if not output then
		return nil, error_message
	end

	local configuration = {}

	for line in output:gmatch("[^\r\n]+") do
		local field_name, value = line:match("^([^\t]+)\t(.*)$")

		if not field_name then
			return nil,
				"Die Package-Konfiguration konnte nicht ausgewertet werden."
		end

		configuration[field_name] = value
	end

	return configuration
end

function M.add_package(file, package_id)
	local output, error_message = run_loclass(
		{
			"manifest",
			"update",
			file,
			"--package",
			package_id,
		},
		"Package " .. package_id .. " konnte nicht hinzugefügt werden"
	)

	if not output then
		return nil, error_message
	end

	return true
end

function M.remove_package(file, package_id)
	local output, error_message = run_loclass(
		{
			"manifest",
			"update",
			file,
			"--remove-package",
			package_id,
		},
		"Package " .. package_id .. " konnte nicht entfernt werden"
	)

	if not output then
		return nil, error_message
	end

	return true
end

function M.set_package(file, package_id, assignments)
	local arguments = {
		"manifest",
		"set-package",
		file,
		package_id,
	}

	for _, assignment in ipairs(assignments) do
		table.insert(arguments, "--set")
		table.insert(arguments, assignment)
	end

	local output, error_message = run_loclass(
		arguments,
		"Package " .. package_id .. " konnte nicht konfiguriert werden"
	)

	if not output then
		return nil, error_message
	end

	return true
end

return M
