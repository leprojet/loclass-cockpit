local M = {}

local substitutions = {
	["ä"] = "ae",
	["ö"] = "oe",
	["ü"] = "ue",
	["Ä"] = "ae",
	["Ö"] = "oe",
	["Ü"] = "ue",
	["ß"] = "ss",
}

function M.slugify(value)
	for source, replacement in pairs(substitutions) do
		value = value:gsub(source, replacement)
	end

	return value:lower():gsub("[^a-z0-9]+", "-"):gsub("^-+", ""):gsub("-+$", ""):gsub("%-+", "-")
end

function M.prompt(label, default)
	if default and default ~= "" then
		io.write(string.format("%s [%s]: ", label, default))
	else
		io.write(label .. ": ")
	end

	io.flush()

	local value = io.read("*l")

	if value == nil then
		return nil
	end

	value = value:match("^%s*(.-)%s*$")

	if value == "" then
		return default
	end

	return value
end

function M.confirm(label, default)
	local suffix = default and "[J/n]" or "[j/N]"

	io.write(string.format("%s %s: ", label, suffix))
	io.flush()

	local value = io.read("*l")

	if value == nil then
		return false
	end

	value = value:lower():match("^%s*(.-)%s*$")

	if value == "" then
		return default
	end

	return value == "j" or value == "ja" or value == "y" or value == "yes"
end

return M
