#!/bin/sh

set -eu

PROJECT_ROOT=$(
    CDPATH= cd -- "$(dirname -- "$0")/.." &&
    pwd
)

cd "$PROJECT_ROOT"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

check_command() {
    command -v "$1" >/dev/null 2>&1 ||
        fail "Erforderliches Kommando fehlt: $1"
}

printf 'loclass-cockpit smoke test\n'
printf '==========================\n\n'

printf '1. Abhängigkeiten prüfen\n'

check_command lua
check_command luac
check_command fzf
check_command jq
check_command find
check_command realpath

printf '   OK\n\n'

printf '2. Lua-Syntax prüfen\n'

for file in src/loclass_cockpit/*.lua bin/loclass-cockpit; do
    luac -p "$file" ||
        fail "Ungültige Lua-Syntax: $file"
done

printf '   OK\n\n'

printf '3. Module laden\n'

lua - <<'LUA'
package.path = table.concat({
    "./src/?.lua",
    "./src/?/init.lua",
    package.path,
}, ";")

local modules = {
    "loclass_cockpit.app",
    "loclass_cockpit.config",
    "loclass_cockpit.filesystem",
    "loclass_cockpit.input",
    "loclass_cockpit.loclass",
    "loclass_cockpit.picker",
    "loclass_cockpit.process",
    "loclass_cockpit.starter",
}

for _, module_name in ipairs(modules) do
    package.loaded[module_name] = nil

    local loaded = require(module_name)

    assert(
        type(loaded) == "table",
        module_name .. " exportiert keine Tabelle"
    )
end

local app = require("loclass_cockpit.app")

assert(
    type(app.run) == "function",
    "loclass_cockpit.app exportiert keine run()-Funktion"
)

local input = require("loclass_cockpit.input")

assert(
    input.slugify("Adminoberfläche") == "adminoberflaeche",
    "slugify() liefert ein unerwartetes Ergebnis"
)

assert(
    input.slugify("Technisches Betriebskonzept") ==
        "technisches-betriebskonzept",
    "slugify() behandelt Leerzeichen nicht wie erwartet"
)

print("   OK")
LUA

printf '\n4. Dokumenterkennung prüfen\n'

TEMPORARY_ROOT=$(mktemp -d)

cleanup() {
    rm -rf -- "$TEMPORARY_ROOT"
}

trap cleanup EXIT HUP INT TERM

mkdir -p \
    "$TEMPORARY_ROOT/systemkonzept" \
    "$TEMPORARY_ROOT/kein-dokument"

cat > "$TEMPORARY_ROOT/systemkonzept/main.ldl" <<'LDL'
---
title: Systemkonzept
---

chapter
  Einführung
LDL

ROOT_UNDER_TEST="$TEMPORARY_ROOT" lua - <<'LUA'
package.path = table.concat({
    "./src/?.lua",
    "./src/?/init.lua",
    package.path,
}, ";")

local filesystem = require("loclass_cockpit.filesystem")
local root = assert(os.getenv("ROOT_UNDER_TEST"))

local documents, error_message =
    filesystem.discover_documents(root)

assert(
    documents ~= nil,
    error_message or "Dokumente konnten nicht gesucht werden"
)

assert(
    #documents == 1,
    "Es wurde nicht genau ein Dokument erkannt"
)

local document = documents[1]

assert(
    document.name == "systemkonzept",
    "Das erkannte Dokument besitzt den falschen Namen"
)

assert(
    document.entry_file:match("main%.ldl$") ~= nil,
    "Die erwartete main.ldl wurde nicht erkannt"
)

assert(
    document.directory ==
        root .. "/systemkonzept",
    "Das Dokumentverzeichnis ist unerwartet"
)

print("   OK")
LUA

printf '\n5. loclass-CLI prüfen\n'

LOCLASS_EXECUTABLE=${LOCLASS_COMMAND:-loclass}

if [ -x "$LOCLASS_EXECUTABLE" ]; then
    :
elif command -v "$LOCLASS_EXECUTABLE" >/dev/null 2>&1; then
    :
else
    fail "loclass-CLI nicht gefunden: $LOCLASS_EXECUTABLE"
fi

"$LOCLASS_EXECUTABLE" packages list >/dev/null ||
    fail "loclass packages list ist fehlgeschlagen"

printf '   OK\n\n'

printf '6. Package-Schema prüfen\n'

PACKAGES=$("$LOCLASS_EXECUTABLE" packages list)

if printf '%s\n' "$PACKAGES" |
    grep -Fx 'loclass.tlp' >/dev/null 2>&1
then
    "$LOCLASS_EXECUTABLE" \
        packages describe loclass.tlp --json |
        jq -e '
            .schema_version == 1
            and .package_id == "loclass.tlp"
            and any(
                .fields[];
                .name == "label"
                and .type == "choice"
                and .required == true
            )
        ' >/dev/null ||
        fail "Das Schema von loclass.tlp ist unerwartet"

    printf '   loclass.tlp: OK\n\n'
else
    printf '   Übersprungen: loclass.tlp ist nicht installiert\n\n'
fi

printf 'Smoke-Test erfolgreich.\n'
