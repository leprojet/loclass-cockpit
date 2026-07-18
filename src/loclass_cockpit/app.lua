local config = require("loclass_cockpit.config")
local filesystem = require("loclass_cockpit.filesystem")
local input = require("loclass_cockpit.input")
local loclass = require("loclass_cockpit.loclass")
local picker = require("loclass_cockpit.picker")
local process = require("loclass_cockpit.process")
local starter = require("loclass_cockpit.starter")

local M = {}

local function print_error(message)
	io.stderr:write("loclass-cockpit: ", message, "\n")
end

local function wait_for_enter()
	io.write("\nWeiter mit Enter …")
	io.flush()
	io.read("*l")
end

local function starter_source()
	local configured_source = os.getenv("LOCLASS_STARTER")

	if configured_source and configured_source ~= "" then
		return configured_source
	end

	local home = os.getenv("HOME") or "."

	return home .. "/git/loclass/loclass-starter"
end

local function editor_command()
	local editor = os.getenv("EDITOR")

	if not editor or editor == "" then
		return "nvim"
	end

	return editor
end

local function open_document(document)
	local command = string.format(
		"%s %s",
		editor_command(),
		process.shell_quote(document.entry_file)
	)

	return process.run(command)
end

local function build_document(document)
	if not document.runner then
		print_error("Dieses Dokument enthält keine loclass.lua.")
		wait_for_enter()
		return
	end

	local command

	if filesystem.is_executable(document.runner) then
		command = "./loclass.lua build"
	else
		command = "lua ./loclass.lua build"
	end

	print(string.format("\nBaue Dokument: %s\n", document.name))

	local exit_code = process.run_in_directory(
		document.directory,
		command
	)

	if exit_code == 0 then
		print("\nBuild erfolgreich.")
	else
		print_error(
			string.format(
				"Build mit Exit-Code %d fehlgeschlagen.",
				exit_code
			)
		)
	end

	wait_for_enter()
end

local function open_output(document)
	if not document.pdf then
		print_error("Für dieses Dokument wurde keine PDF gefunden.")
		wait_for_enter()
		return
	end

	local viewer = os.getenv("LOCLASS_VIEWER")

	if not viewer or viewer == "" then
		viewer = "xdg-open"
	end

	local command = string.format(
		"%s %s",
		viewer,
		process.shell_quote(document.pdf)
	)

	process.run(command)
end

local function refresh_document(document)
	return filesystem.inspect_document(document.directory) or document
end

local function valid_directory_name(value)
	if not value or value == "" then
		return false
	end

	return value:match("^[a-z0-9][a-z0-9-]*$") ~= nil
end

local function show_packages()
	local packages, error_message = loclass.list_packages()

	if not packages then
		print_error(
			error_message
				or "Installierte Packages konnten nicht abgefragt werden."
		)
		wait_for_enter()
		return
	end

	print("\nInstallierte loclass-Packages")
	print("----------------------------")

	if #packages == 0 then
		print("Keine optionalen Packages installiert.")
	else
		for _, package_id in ipairs(packages) do
			print("  • " .. package_id)
		end
	end

	print()
	print("CLI: " .. loclass.command())

	wait_for_enter()
end

local function show_manifest(document)
	local output, error_message = loclass.show_manifest(
		document.entry_file
	)

	if not output then
		print_error(
			error_message or "Das Manifest konnte nicht gelesen werden."
		)
		wait_for_enter()
		return
	end

	print()
	print("Manifest: " .. document.name)
	print(string.rep("-", 10 + #document.name))
	print(output)

	wait_for_enter()
end

local function collect_boolean_value(field, current_value)
	if field.required then
		local default_value = current_value == "true"
		local enabled = input.confirm(field.label, default_value)

		return enabled and "true" or "false"
	end

	local prompt = field.label .. " (true/false, leer = nicht ändern)"
	local value = input.prompt(prompt, current_value)

	if value == nil then
		return ""
	end

	value = value:lower()

	if value ~= "true" and value ~= "false" then
		return nil,
			"Für " .. field.label .. " ist nur true oder false zulässig."
	end

	return value
end

local function collect_field_value(field, current_value)
	if field.field_type == "choice" then
		return picker.choose_value(
			field.label,
			field.choices,
			field.required,
			current_value
		)
	end

	if field.field_type == "boolean" then
		return collect_boolean_value(field, current_value)
	end

	local suffix = ""

	if not field.required then
		if current_value and current_value ~= "" then
			suffix = " (leer = aktuellen Wert behalten)"
		else
			suffix = " (leer = nicht setzen)"
		end
	end

	local value = input.prompt(field.label .. suffix, current_value)

	if value == nil then
		if field.required then
			return nil,
				"Das Pflichtfeld "
					.. field.label
					.. " wurde nicht ausgefüllt."
		end

		return ""
	end

	return value
end

local function collect_package_configuration(
	package_id,
	current_configuration
)
	local fields, schema_error = loclass.describe_package(package_id)

	if not fields then
		return nil, schema_error
	end

	local assignments = {}
	current_configuration = current_configuration or {}

	for _, field in ipairs(fields) do
		local current_value = current_configuration[field.name]
		local value, value_error = collect_field_value(
			field,
			current_value
		)

		if value_error then
			return nil, value_error
		end

		if value == nil then
			return nil,
				"Die Konfiguration von "
					.. package_id
					.. " wurde abgebrochen."
		end

		if value ~= "" then
			table.insert(assignments, field.name .. "=" .. value)
		elseif field.required then
			return nil,
				"Das Pflichtfeld "
					.. field.label
					.. " wurde nicht ausgefüllt."
		end
	end

	return assignments
end

local function collect_package_configurations(package_ids)
	local configurations = {}

	for _, package_id in ipairs(package_ids) do
		local assignments, error_message =
			collect_package_configuration(package_id)

		if not assignments then
			return nil, error_message
		end

		configurations[package_id] = assignments
	end

	return configurations
end

local function configured_package_ids(packages)
	local package_ids = {}

	for _, package in ipairs(packages) do
		table.insert(package_ids, package.package_id)
	end

	return package_ids
end

local function package_id_set(packages)
	local configured = {}

	for _, package in ipairs(packages) do
		configured[package.package_id] = true
	end

	return configured
end

local function show_document_packages(document)
	local packages, error_message = loclass.configured_packages(
		document.entry_file
	)

	if not packages then
		print_error(
			error_message
				or "Konfigurierte Packages konnten nicht gelesen werden."
		)
		wait_for_enter()
		return
	end

	print()
	print("Packages: " .. document.name)
	print(string.rep("-", 10 + #document.name))

	if #packages == 0 then
		print("Keine Packages konfiguriert.")
	else
		for _, package in ipairs(packages) do
			print("  • " .. package.package_id)
			print("      " .. package.configuration)
		end
	end

	wait_for_enter()
end

local function add_document_package(document)
	local installed, installed_error = loclass.list_packages()

	if not installed then
		print_error(
			installed_error
				or "Installierte Packages konnten nicht abgefragt werden."
		)
		wait_for_enter()
		return
	end

	local configured, configured_error = loclass.configured_packages(
		document.entry_file
	)

	if not configured then
		print_error(
			configured_error
				or "Konfigurierte Packages konnten nicht gelesen werden."
		)
		wait_for_enter()
		return
	end

	local configured_set = package_id_set(configured)
	local available = {}

	for _, package_id in ipairs(installed) do
		if not configured_set[package_id] then
			table.insert(available, package_id)
		end
	end

	if #available == 0 then
		print("\nAlle installierten Packages sind bereits konfiguriert.")
		wait_for_enter()
		return
	end

	local package_id, picker_error = picker.choose_package(
		available,
		"Package hinzufügen › "
	)

	if picker_error then
		print_error(picker_error)
		wait_for_enter()
		return
	end

	if not package_id then
		return
	end

	local assignments, configuration_error =
		collect_package_configuration(package_id)

	if not assignments then
		print_error(
			configuration_error
				or "Die Package-Konfiguration ist fehlgeschlagen."
		)
		wait_for_enter()
		return
	end

	print()
	print("Package: " .. package_id)

	if #assignments == 0 then
		print("Konfiguration: leer")
	else
		print("Konfiguration:")

		for _, assignment in ipairs(assignments) do
			print("  • " .. assignment)
		end
	end

	print()

	if not input.confirm("Package hinzufügen", true) then
		print("\nAbgebrochen.")
		wait_for_enter()
		return
	end

	local added, add_error = loclass.add_package(
		document.entry_file,
		package_id
	)

	if not added then
		print_error(
			add_error or "Das Package konnte nicht hinzugefügt werden."
		)
		wait_for_enter()
		return
	end

	local configured_ok, set_error = loclass.set_package(
		document.entry_file,
		package_id,
		assignments
	)

	if not configured_ok then
		loclass.remove_package(document.entry_file, package_id)
		print_error(
			set_error
				or "Das Package konnte nicht konfiguriert werden."
		)
		print("Die unvollständige Package-Aktivierung wurde zurückgenommen.")
		wait_for_enter()
		return
	end

	print("\nPackage wurde hinzugefügt: " .. package_id)
	wait_for_enter()
end

local function configure_document_package(document)
	local packages, error_message = loclass.configured_packages(
		document.entry_file
	)

	if not packages then
		print_error(
			error_message
				or "Konfigurierte Packages konnten nicht gelesen werden."
		)
		wait_for_enter()
		return
	end

	if #packages == 0 then
		print("\nDieses Dokument verwendet noch keine Packages.")
		wait_for_enter()
		return
	end

	local package_id, picker_error = picker.choose_package(
		configured_package_ids(packages),
		"Package konfigurieren › "
	)

	if picker_error then
		print_error(picker_error)
		wait_for_enter()
		return
	end

	if not package_id then
		return
	end

	local current_configuration, configuration_read_error =
		loclass.package_configuration(
			document.entry_file,
			package_id
		)

	if not current_configuration then
		print_error(
			configuration_read_error
				or "Die Package-Konfiguration konnte nicht gelesen werden."
		)
		wait_for_enter()
		return
	end

	local assignments, configuration_error =
		collect_package_configuration(
			package_id,
			current_configuration
		)

	if not assignments then
		print_error(
			configuration_error
				or "Die Package-Konfiguration ist fehlgeschlagen."
		)
		wait_for_enter()
		return
	end

	local configured_ok, set_error = loclass.set_package(
		document.entry_file,
		package_id,
		assignments
	)

	if not configured_ok then
		print_error(
			set_error
				or "Das Package konnte nicht konfiguriert werden."
		)
		wait_for_enter()
		return
	end

	print("\nPackage wurde aktualisiert: " .. package_id)
	wait_for_enter()
end

local function remove_document_package(document)
	local packages, error_message = loclass.configured_packages(
		document.entry_file
	)

	if not packages then
		print_error(
			error_message
				or "Konfigurierte Packages konnten nicht gelesen werden."
		)
		wait_for_enter()
		return
	end

	if #packages == 0 then
		print("\nDieses Dokument verwendet noch keine Packages.")
		wait_for_enter()
		return
	end

	local package_id, picker_error = picker.choose_package(
		configured_package_ids(packages),
		"Package entfernen › "
	)

	if picker_error then
		print_error(picker_error)
		wait_for_enter()
		return
	end

	if not package_id then
		return
	end

	print()

	if not input.confirm(
		"Package " .. package_id .. " wirklich entfernen",
		false
	) then
		print("\nAbgebrochen.")
		wait_for_enter()
		return
	end

	local removed, remove_error = loclass.remove_package(
		document.entry_file,
		package_id
	)

	if not removed then
		print_error(
			remove_error or "Das Package konnte nicht entfernt werden."
		)
		wait_for_enter()
		return
	end

	print("\nPackage wurde entfernt: " .. package_id)
	wait_for_enter()
end

local function manage_document_packages(document)
	while true do
		local packages, error_message = loclass.configured_packages(
			document.entry_file
		)

		if not packages then
			print_error(
				error_message
					or "Konfigurierte Packages konnten nicht gelesen werden."
			)
			wait_for_enter()
			return
		end

		local action, picker_error = picker.choose_package_action(
			document.name,
			#packages
		)

		if picker_error then
			print_error(picker_error)
			return
		end

		if not action or action == "back" then
			return
		end

		if action == "show" then
			show_document_packages(document)
		elseif action == "add" then
			add_document_package(document)
		elseif action == "configure" then
			configure_document_package(document)
		elseif action == "remove" then
			remove_document_package(document)
		end
	end
end

local function create_document(root)
	print("\nNeues loclass-Dokument")
	print("----------------------")

	local title = input.prompt("Dokumenttitel")

	if not title or title == "" then
		print("\nAbgebrochen.")
		wait_for_enter()
		return nil
	end

	local suggested_name = input.slugify(title)

	if suggested_name == "" then
		print_error(
			"Aus dem Titel konnte kein Verzeichnisname gebildet werden."
		)
		wait_for_enter()
		return nil
	end

	local directory_name = input.prompt(
		"Verzeichnisname",
		suggested_name
	)

	if not valid_directory_name(directory_name) then
		print_error(
			"Der Verzeichnisname darf nur Kleinbuchstaben, "
				.. "Ziffern und Bindestriche enthalten."
		)
		wait_for_enter()
		return nil
	end

	local destination = root .. "/" .. directory_name

	if filesystem.path_exists(destination) then
		print_error("Das Verzeichnis existiert bereits: " .. destination)
		wait_for_enter()
		return nil
	end

	local available_packages, package_error = loclass.list_packages()

	if not available_packages then
		print_error(
			package_error
				or "Installierte Packages konnten nicht abgefragt werden."
		)
		wait_for_enter()
		return nil
	end

	local selected_packages, picker_error =
		picker.choose_packages(available_packages)

	if not selected_packages then
		print_error(
			picker_error or "Die Package-Auswahl ist fehlgeschlagen."
		)
		wait_for_enter()
		return nil
	end

	local package_configurations, configuration_error =
		collect_package_configurations(selected_packages)

	if not package_configurations then
		print_error(
			configuration_error
				or "Die Package-Konfiguration ist fehlgeschlagen."
		)
		wait_for_enter()
		return nil
	end

	print()
	print("Titel:       " .. title)
	print("Verzeichnis: " .. destination)
	print("Starter:     " .. starter_source())
	print("Packages:")

	if #selected_packages == 0 then
		print("  keine")
	else
		for _, package_id in ipairs(selected_packages) do
			print("  • " .. package_id)

			for _, assignment in ipairs(
				package_configurations[package_id]
			) do
				print("      " .. assignment)
			end
		end
	end

	print()

	if not input.confirm("Dokument anlegen", true) then
		print("\nAbgebrochen.")
		wait_for_enter()
		return nil
	end

	print("\nStarter wird übernommen …\n")

	local ok, error_message = starter.create(
		starter_source(),
		destination
	)

	if not ok then
		print_error(
			error_message or "Das Dokument konnte nicht angelegt werden."
		)
		wait_for_enter()
		return nil
	end

	local document = filesystem.inspect_document(destination)

	if not document then
		print_error(
			"Der Starter wurde kopiert, aber darin wurde "
				.. "keine LDL-Startdatei gefunden."
		)
		wait_for_enter()
		return nil
	end

	local manifest_ok, manifest_error = loclass.update_manifest(
		document.entry_file,
		title
	)

	if not manifest_ok then
		print_error(
			manifest_error or "Das Manifest konnte nicht aktualisiert werden."
		)
		print("Das Dokument wurde dennoch angelegt: " .. destination)
		wait_for_enter()
		return document
	end

	for _, package_id in ipairs(selected_packages) do
		local package_ok, package_write_error = loclass.add_package(
			document.entry_file,
			package_id
		)

		if package_ok then
			package_ok, package_write_error = loclass.set_package(
				document.entry_file,
				package_id,
				package_configurations[package_id]
			)
		end

		if not package_ok then
			loclass.remove_package(document.entry_file, package_id)
			print_error(
				package_write_error
					or (
						"Package "
						.. package_id
						.. " konnte nicht konfiguriert werden."
					)
			)
			print(
				"Das Dokument wurde angelegt, ist aber noch nicht "
					.. "vollständig konfiguriert: "
					.. destination
			)
			wait_for_enter()
			return document
		end
	end

	print("\nDokument wurde angelegt: " .. destination)

	if input.confirm("Jetzt im Editor öffnen", true) then
		open_document(document)
	end

	return document
end

local function document_menu(document)
	while true do
		document = refresh_document(document)

		local action, error_message = picker.choose_action(document)

		if error_message then
			print_error(error_message)
			return "quit"
		end

		if not action or action == "back" then
			return "back"
		end

		if action == "quit" then
			return "quit"
		end

		if action == "open" then
			open_document(document)
		elseif action == "manifest" then
			show_manifest(document)
		elseif action == "packages" then
			manage_document_packages(document)
		elseif action == "build" then
			build_document(document)
		elseif action == "output" then
			open_output(document)
		end
	end
end

local function print_usage()
	print([[
loclass-cockpit

Verwendung:
  loclass-cockpit [ROOT]
  loclass-cockpit --root ROOT
  loclass-cockpit --show-root
  loclass-cockpit --forget-root

Ohne ROOT verwendet das Cockpit das zuletzt gespeicherte
Dokument-Root. Ist noch keines gespeichert, wird das aktuelle
Verzeichnis verwendet.
]])
end

local function resolve_requested_root(arguments)
	local first = arguments[1]

	if first == "--help" or first == "-h" then
		print_usage()
		return nil, "handled"
	end

	if first == "--show-root" then
		local saved_root = config.load_root()

		if saved_root then
			print(saved_root)
		else
			print("Kein Dokument-Root gespeichert.")
		end

		return nil, "handled"
	end

	if first == "--forget-root" then
		local ok, error_message = config.clear_root()

		if not ok then
			print_error(error_message)
			return nil, "error"
		end

		print("Gespeichertes Dokument-Root wurde entfernt.")
		return nil, "handled"
	end

	if first == "--root" then
		if not arguments[2] or arguments[2] == "" then
			print_error("Nach --root fehlt ein Verzeichnis.")
			return nil, "error"
		end

		return arguments[2], "explicit"
	end

	if first and first ~= "" then
		return first, "explicit"
	end

	local saved_root = config.load_root()

	if saved_root then
		return saved_root, "saved"
	end

	return ".", "default"
end

function M.run(arguments)
	if not process.command_exists("fzf") then
		print_error("fzf wurde nicht gefunden.")
		return 1
	end

	if not process.command_exists("jq") then
		print_error("jq wurde nicht gefunden.")
		return 1
	end

	local requested_root, root_source = resolve_requested_root(arguments)

	if root_source == "handled" then
		return 0
	end

	if root_source == "error" then
		return 1
	end

	local root = filesystem.absolute_path(requested_root)

	if not root or not filesystem.is_directory(root) then
		print_error(
			string.format(
				"Dokument-Root existiert nicht: %s",
				tostring(requested_root)
			)
		)

		if root_source == "saved" then
			io.stderr:write(
				"Das gespeicherte Root kann mit "
					.. "`loclass-cockpit --forget-root` "
					.. "entfernt werden.\n"
			)
		end

		return 1
	end

	if root_source == "explicit" then
		local ok, error_message = config.save_root(root)

		if not ok then
			print_error(
				error_message
					or "Das Dokument-Root konnte nicht gespeichert werden."
			)
			return 1
		end
	end

	while true do
		local documents, error_message = filesystem.discover_documents(root)

		if not documents then
			print_error(
				error_message or "Dokumente konnten nicht gelesen werden."
			)
			return 1
		end

		local item, picker_error = picker.choose_root_item(documents)

		if picker_error then
			print_error(picker_error)
			return 1
		end

		if not item or item.kind == "quit" then
			return 0
		end

		if item.kind == "new" then
			create_document(root)
		elseif item.kind == "packages" then
			show_packages()
		elseif item.kind == "document" then
			local result = document_menu(item.document)

			if result == "quit" then
				return 0
			end
		end
	end
end

return M
