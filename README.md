# loclass-cockpit

`loclass-cockpit` ist eine schlanke Terminaloberfläche für die tägliche Arbeit
mit loclass-Dokumenten.

Das Cockpit verwaltet keine eigene Dokumentdatenbank und implementiert weder
LDL-, Manifest- noch Package-Logik. Es durchsucht ein Dokumentverzeichnis,
nimmt häufig benötigte Eingaben entgegen und ruft dafür die vorhandenen
loclass-CLI-Befehle auf.

Die vollständige loclass-CLI bleibt der Werkzeugkasten für besondere,
komplexe oder automatisierte Arbeitsabläufe.

## Status

Aktuelle Version:

```text
0.1.0
```

Version `0.1.0` deckt den grundlegenden Arbeitsablauf ab:

- Dokument-Root auswählen
- vorhandene Dokumente finden
- Dokumente im Editor öffnen
- Manifeste anzeigen
- Dokumente bauen
- erzeugte PDF-Dateien öffnen
- neue Dokumente aus `loclass-starter` erzeugen
- installierte Packages auswählen
- Package-Konfigurationen generisch erfassen
- Metadaten und Packages über die loclass-CLI ins Manifest schreiben

## Grundidee

Ein Vorhaben wie `Adam` besteht aus einem Root-Verzeichnis mit mehreren
eigenständigen Dokumenten:

```text
Adam/
├── betriebskonzept/
├── schnittstellen/
├── systemkonzept/
└── usergroups/
```

Jedes direkte Unterverzeichnis kann ein vollständiges loclass-Dokument
enthalten.

Das Dateisystem ist der Workspace. Es gibt kein zusätzliches
Workspace-Manifest und keine Registrierung einzelner Dokumente.

Dokumentverzeichnisse können daher auch außerhalb des Cockpits:

- angelegt,
- kopiert,
- verschoben,
- umbenannt oder
- gelöscht

werden. Beim nächsten Scan zeigt das Cockpit den tatsächlichen Zustand des
Root-Verzeichnisses an.

## Abgrenzung

`loclass-cockpit` ist ausdrücklich:

- kein Dokumenteditor,
- kein WYSIWYG-Werkzeug,
- kein Office-Programm,
- keine zweite loclass-Implementierung,
- keine eigene Package-Verwaltung und
- keine automatische Migrationslösung für alte Projekte.

Die Zuständigkeiten sind bewusst getrennt:

```text
loclass-cockpit
    organisiert und orchestriert

loclass-CLI
    validiert, konvertiert und schreibt Manifeste

Editor
    bearbeitet LDL-Inhalte

Viewer
    zeigt erzeugte Dokumente an
```

Für spezielle Anwendungsfälle steht weiterhin die vollständige loclass-CLI
zur Verfügung.

## Funktionen

### Dokument-Root

Das Cockpit kann:

- ein Root-Verzeichnis als Argument übernehmen,
- das zuletzt explizit verwendete Root lokal speichern,
- das gespeicherte Root später automatisch wiederverwenden,
- das gespeicherte Root anzeigen und
- das gespeicherte Root vergessen.

Das Root-Verzeichnis selbst wird nicht verändert.

### Dokumenterkennung

Das Cockpit untersucht die direkten Unterverzeichnisse des Root-Verzeichnisses.

Ein Unterverzeichnis wird als Dokument erkannt, wenn darin eine LDL-Datei
gefunden wird. Bevorzugt wird eine Datei namens:

```text
main.ldl
```

Falls keine `main.ldl` vorhanden ist, wird die erste gefundene Datei mit der
Endung `.ldl` verwendet.

Unterverzeichnisse eines Dokuments werden nicht als weitere Dokumente im
Cockpit-Hauptmenü aufgeführt.

### Dokumentauswahl

Vorhandene Dokumente werden über `fzf` angezeigt und gefiltert.

Je nach erkanntem Zustand können zusätzliche Marker erscheinen:

```text
betriebskonzept                     [build]
schnittstellen                      [build, PDF]
systemkonzept
```

Nach Auswahl eines Dokuments öffnet sich das Dokumentmenü.

### Dokumentaktionen

Für ein ausgewähltes Dokument stehen abhängig vom Dokumentzustand folgende
Aktionen zur Verfügung:

```text
Im Editor öffnen
Manifest anzeigen
Dokument bauen
PDF öffnen
Zurück zur Dokumentauswahl
Cockpit beenden
```

### Dokument im Editor öffnen

Das Cockpit öffnet die erkannte LDL-Startdatei im konfigurierten Editor.

Standardmäßig wird verwendet:

```text
nvim
```

Ein anderer Editor kann über `EDITOR` konfiguriert werden.

### Manifest anzeigen

Das Cockpit liest das Manifest nicht selbst.

Stattdessen wird sinngemäß aufgerufen:

```bash
loclass manifest show DOCUMENT.ldl
```

Damit bleiben Parsing, Validierung und Darstellung in der loclass-CLI.

### Dokument bauen

Enthält das Dokumentverzeichnis eine Datei:

```text
loclass.lua
```

wird die Build-Aktion angeboten.

Ist die Datei ausführbar, verwendet das Cockpit:

```bash
./loclass.lua build
```

Andernfalls wird sie über Lua aufgerufen:

```bash
lua ./loclass.lua build
```

Die Build-Logik verbleibt damit vollständig beim Dokument beziehungsweise bei
loclass.

### PDF öffnen

Wurde unterhalb des Dokumentverzeichnisses eine PDF-Datei gefunden, bietet das
Cockpit die Aktion `PDF öffnen` an.

Standardmäßig wird verwendet:

```text
xdg-open
```

Ein anderer Viewer kann über `LOCLASS_VIEWER` konfiguriert werden.

### Neues Dokument

Im Hauptmenü steht die Aktion:

```text
＋ Neues Dokument
```

zur Verfügung.

Das Cockpit fragt zunächst den Dokumenttitel ab und erzeugt daraus einen
überschreibbaren Verzeichnisnamen.

Beispiel:

```text
Dokumenttitel: Adminoberfläche
Verzeichnisname [adminoberflaeche]:
```

Der Verzeichnisname darf Kleinbuchstaben, Ziffern und Bindestriche enthalten.

Anschließend:

1. fragt das Cockpit die installierten loclass-Packages ab,
2. ermöglicht eine Mehrfachauswahl über `fzf`,
3. liest die Konfigurationsbeschreibung jedes gewählten Packages,
4. fragt die beschriebenen Werte ab,
5. kopiert oder klont `loclass-starter`,
6. setzt den Dokumenttitel über die loclass-CLI und
7. schreibt die Package-Konfigurationen über die loclass-CLI.

### Package-Auswahl

Installierte Packages werden über folgenden CLI-Befehl ermittelt:

```bash
loclass packages list
```

Das Cockpit sucht nicht selbst nach Python-Paketen, Entry Points oder
Repositories.

### Package-Konfiguration

Die Konfigurationsfelder eines Packages werden maschinenlesbar abgefragt:

```bash
loclass packages describe PACKAGE_ID --json
```

Unterstützt werden derzeit die beschriebenen Feldtypen:

- `choice`
- `boolean`
- `string`
- `integer`
- `number`

Das Cockpit kennt keine Package-spezifischen Regeln.

Für `loclass.tlp` erhält es beispielsweise über das Package-Schema die
möglichen Werte:

```text
red
amber
amber+strict
green
clear
```

Das Cockpit enthält dabei keine Bedingung wie:

```text
Wenn Package loclass.tlp, dann frage nach einer TLP-Kennzeichnung.
```

Stattdessen beschreibt das Package seine Felder selbst.

Die gewählte Konfiguration wird über die CLI geschrieben:

```bash
loclass manifest set-package \
  DOCUMENT.ldl \
  loclass.tlp \
  --set label=amber+strict
```

Ein erzeugtes Manifest kann anschließend beispielsweise so aussehen:

```ldl
---
title: Usergroups
packages:
  loclass.tlp:
    label: amber+strict
---
```

## Voraussetzungen

Benötigt werden:

- Lua
- `fzf`
- `jq`
- `find`
- `realpath`
- eine funktionsfähige loclass-CLI
- ein lokales oder entferntes `loclass-starter`-Repository
- ein Texteditor
- optional ein PDF-Viewer

Auf Arch Linux können die grundlegenden Werkzeuge beispielsweise so
installiert werden:

```bash
sudo pacman -S lua fzf jq coreutils findutils
```

Die loclass-Komponenten werden separat installiert beziehungsweise in einer
gemeinsamen Entwicklungsumgebung bereitgestellt.

## Installation

Repository klonen:

```bash
git clone <REPOSITORY-URL> loclass-cockpit
cd loclass-cockpit
```

Startprogramm ausführbar machen:

```bash
chmod +x bin/loclass-cockpit
```

Direkt aus dem Repository starten:

```bash
./bin/loclass-cockpit ~/Dokumente/Adam
```

### Symlink unter `~/.local/bin`

Optional kann das Startprogramm über den normalen `PATH` verfügbar gemacht
werden:

```bash
mkdir -p ~/.local/bin

ln -s \
  "$PWD/bin/loclass-cockpit" \
  ~/.local/bin/loclass-cockpit
```

Danach kann das Cockpit unabhängig vom aktuellen Verzeichnis gestartet werden:

```bash
loclass-cockpit ~/Dokumente/Adam
```

`~/.local/bin` muss dafür im `PATH` enthalten sein.

## loclass-CLI konfigurieren

Standardmäßig ruft das Cockpit dieses Programm auf:

```text
loclass
```

Ein abweichender ausführbarer Befehl kann über `LOCLASS_COMMAND` gesetzt
werden.

Wichtig: `LOCLASS_COMMAND` muss auf ein einzelnes ausführbares Programm zeigen.
Es darf keine komplette Befehlszeile mit Leerzeichen enthalten.

Nicht geeignet:

```bash
export LOCLASS_COMMAND="uv run --project ~/git/loclass/loclass-tlp loclass"
```

Geeignet ist ein kleiner Wrapper.

### Entwicklungs-Wrapper

Datei:

```text
~/.local/bin/loclass-dev
```

Inhalt:

```sh
#!/bin/sh

exec uv run \
  --project "$HOME/git/loclass/loclass-tlp" \
  loclass "$@"
```

Ausführbar machen:

```bash
chmod +x ~/.local/bin/loclass-dev
```

Dann:

```bash
export LOCLASS_COMMAND="$HOME/.local/bin/loclass-dev"
```

Prüfen:

```bash
"$LOCLASS_COMMAND" packages list
```

Beispielausgabe:

```text
loclass.tlp
```

## Starter konfigurieren

Standardmäßig erwartet das Cockpit den Starter hier:

```text
~/git/loclass/loclass-starter
```

Ein anderer lokaler Pfad kann über `LOCLASS_STARTER` gesetzt werden:

```bash
export LOCLASS_STARTER="$HOME/git/loclass/loclass-starter"
```

`LOCLASS_STARTER` kann außerdem auf eine Git-Quelle zeigen.

Bei einer lokalen Quelle wird der Starter kopiert. Ein vorhandenes
`.git`-Verzeichnis des Starters wird im neuen Dokument entfernt.

Bei einer entfernten Quelle wird das Repository mit geringer Historientiefe
geklont. Auch dort wird anschließend das eingebettete `.git`-Verzeichnis
entfernt.

Das neue Dokument ist damit kein Unter-Repository des Starter-Repositories.

## Start

### Mit explizitem Root

```bash
loclass-cockpit ~/Dokumente/Adam
```

oder direkt aus dem Repository:

```bash
./bin/loclass-cockpit ~/Dokumente/Adam
```

Ein explizit angegebenes Root wird lokal gespeichert.

### Mit gespeichertem Root

Nach dem ersten Start genügt:

```bash
loclass-cockpit
```

### Aktuelles Verzeichnis

Ist kein Root gespeichert und wurde kein Root als Argument angegeben, verwendet
das Cockpit das aktuelle Verzeichnis.

## Kommandozeilenoptionen

### Hilfe

```bash
loclass-cockpit --help
```

### Root explizit setzen

```bash
loclass-cockpit --root ~/Dokumente/Adam
```

Alternativ:

```bash
loclass-cockpit ~/Dokumente/Adam
```

### Gespeichertes Root anzeigen

```bash
loclass-cockpit --show-root
```

Beispiel:

```text
/home/frank/Dokumente/Adam
```

### Gespeichertes Root vergessen

```bash
loclass-cockpit --forget-root
```

## Lokale Konfiguration

Das zuletzt explizit verwendete Root wird in einer einfachen lokalen Datei
gespeichert:

```text
${XDG_CONFIG_HOME:-$HOME/.config}/loclass-cockpit/root
```

Beispiel:

```text
/home/frank/.config/loclass-cockpit/root
```

Diese Datei enthält ausschließlich den lokalen Pfad zum Dokument-Root.

Im Dokument-Root selbst wird keine Cockpit-Konfiguration angelegt.

## Umgebungsvariablen

### `LOCLASS_COMMAND`

Ausführbares Programm für die loclass-CLI.

Standard:

```text
loclass
```

Beispiel:

```bash
export LOCLASS_COMMAND="$HOME/.local/bin/loclass-dev"
```

### `LOCLASS_STARTER`

Lokales Starter-Verzeichnis oder Git-Quelle.

Standard:

```text
$HOME/git/loclass/loclass-starter
```

Beispiel:

```bash
export LOCLASS_STARTER="$HOME/git/loclass/loclass-starter"
```

### `EDITOR`

Editor zum Öffnen der LDL-Startdatei.

Standard:

```text
nvim
```

Beispiel:

```bash
export EDITOR="nvim"
```

### `LOCLASS_VIEWER`

Programm zum Öffnen erzeugter PDF-Dateien.

Standard:

```text
xdg-open
```

Beispiel:

```bash
export LOCLASS_VIEWER="zathura"
```

### `XDG_CONFIG_HOME`

Optionaler Basispfad für die lokale Cockpit-Konfiguration.

Ist die Variable nicht gesetzt, verwendet das Cockpit:

```text
$HOME/.config
```

## Typischer Arbeitsablauf

### Neues Vorhaben anlegen

Root-Verzeichnis anlegen:

```bash
mkdir -p ~/Dokumente/Adam
```

Cockpit starten:

```bash
loclass-cockpit ~/Dokumente/Adam
```

Im Hauptmenü:

```text
＋ Neues Dokument
Installierte Packages anzeigen
Cockpit beenden
```

`Neues Dokument` auswählen.

Beispiel:

```text
Dokumenttitel: Betriebskonzept
Verzeichnisname [betriebskonzept]:
```

Packages auswählen:

```text
loclass.tlp
```

Package-Konfiguration wählen:

```text
TLP-Kennzeichnung
```

Beispielsweise:

```text
amber+strict
```

Danach entsteht:

```text
Adam/
└── betriebskonzept/
```

Das Startdokument enthält beispielsweise:

```ldl
---
title: Betriebskonzept
packages:
  loclass.tlp:
    label: amber+strict
---
```

### Vorhandenes Dokument bearbeiten

Cockpit starten:

```bash
loclass-cockpit
```

Dokument auswählen:

```text
▶ betriebskonzept
```

Danach:

```text
Im Editor öffnen
Manifest anzeigen
Dokument bauen
PDF öffnen
Zurück zur Dokumentauswahl
Cockpit beenden
```

### Dokument außerhalb des Cockpits kopieren

```bash
cp -a \
  ~/Dokumente/Adam/betriebskonzept \
  ~/Dokumente/Adam/betriebskonzept-alt
```

Beim nächsten Scan erscheint das kopierte Dokument automatisch im Cockpit.

Es ist keine zusätzliche Registrierung erforderlich.

## Architektur

```text
Benutzer
   │
   ▼
loclass-cockpit
   │
   ├── durchsucht das Dokument-Root
   ├── zeigt Auswahlmenüs mit fzf
   ├── sammelt Eingaben
   ├── startet Editor und Viewer
   │
   ▼
loclass-CLI
   │
   ├── entdeckt installierte Packages
   ├── beschreibt Package-Konfigurationen
   ├── validiert Package-Werte
   ├── liest und schreibt Manifeste
   ├── konvertiert Dokumente
   └── liefert Fehler und Ergebnisse
```

Die wichtigste Architekturregel lautet:

> Für jede fachliche Cockpit-Aktion soll ein entsprechender loclass-CLI-Befehl
> existieren.

Das Cockpit darf Komfortlogik enthalten, beispielsweise:

- einen Verzeichnisnamen aus einem Titel vorschlagen,
- eine Auswahl über `fzf` darstellen,
- zuletzt verwendete lokale Werte merken,
- externe Programme starten und
- CLI-Ausgaben kompakt anzeigen.

Es soll dagegen keine fachliche loclass-Logik duplizieren.

## Verzeichnisstruktur des Repositories

```text
loclass-cockpit/
├── bin/
│   └── loclass-cockpit
├── src/
│   └── loclass_cockpit/
│       ├── app.lua
│       ├── config.lua
│       ├── filesystem.lua
│       ├── input.lua
│       ├── loclass.lua
│       ├── picker.lua
│       ├── process.lua
│       └── starter.lua
├── tests/
│   └── smoke.sh
├── CHANGELOG.md
└── README.md
```

## Entwicklung

### Lua-Syntax prüfen

```bash
for file in src/loclass_cockpit/*.lua bin/loclass-cockpit; do
    luac -p "$file" || exit 1
done
```

### Einzelnes Modul laden

```bash
lua - <<'LUA'
package.path = table.concat({
    "./src/?.lua",
    "./src/?/init.lua",
    package.path,
}, ";")

local app = require("loclass_cockpit.app")

print("Modul:", type(app))
print("app.run:", type(app.run))
LUA
```

Erwartet:

```text
Modul:	table
app.run:	function
```

### Smoke-Test

```bash
tests/smoke.sh
```

Der Smoke-Test prüft unter anderem:

- erforderliche externe Programme,
- Syntax aller Lua-Dateien,
- Laden der Cockpit-Module,
- Export von `app.run`,
- Erzeugung von Verzeichnisnamen,
- Erkennung eines Testdokuments und
- Erreichbarkeit von `loclass packages list`.

Für eine Entwicklungsumgebung vorher gegebenenfalls setzen:

```bash
export LOCLASS_COMMAND="$HOME/.local/bin/loclass-dev"
```

## Fehlerdiagnose

### `app exportiert keine run()-Funktion`

Prüfen, welche Datei geladen wird:

```bash
lua - <<'LUA'
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local path = package.searchpath(
    "loclass_cockpit.app",
    package.path
)

local app = require("loclass_cockpit.app")

print("Geladen:", path)
print("Modul:", type(app))
print("run:", type(app.run))
LUA
```

Am Ende von `src/loclass_cockpit/app.lua` muss stehen:

```lua
return M
```

Und das Modul muss eine Funktion exportieren:

```lua
function M.run(arguments)
    -- ...
end
```

### `LOCLASS_COMMAND` wird nicht gefunden

`LOCLASS_COMMAND` darf keine komplette Befehlszeile mit Leerzeichen enthalten.

Falsch:

```bash
export LOCLASS_COMMAND="uv run --project ... loclass"
```

Richtig:

```bash
export LOCLASS_COMMAND="$HOME/.local/bin/loclass-dev"
```

Der Wrapper übernimmt die Argumentweitergabe mit:

```sh
exec uv run --project ... loclass "$@"
```

### Keine Packages werden angezeigt

Prüfen:

```bash
"$LOCLASS_COMMAND" packages list
```

Eine leere Ausgabe bedeutet, dass in der verwendeten Python-Umgebung keine
loclass-Packages über den Entry Point `loclass.packages` installiert sind.

Das bloße Vorhandensein eines Package-Repositories im Dateisystem reicht nicht
aus. Das Package muss in derselben Umgebung wie die loclass-CLI installiert
sein.

### Package-Beschreibung fehlt

Prüfen:

```bash
"$LOCLASS_COMMAND" packages describe loclass.tlp --json
```

Die verwendete loclass-Version muss den Subcommand `packages describe`
unterstützen, und das Package muss ein Konfigurationsschema bereitstellen.

### Dokument wird nicht gefunden

Prüfen, ob im direkten Unterverzeichnis des Roots eine `.ldl`-Datei vorhanden
ist:

```bash
find ~/Dokumente/Adam \
  -mindepth 2 \
  -maxdepth 4 \
  -type f \
  -name '*.ldl' \
  -print
```

Bevorzugt sollte das Dokument eine Startdatei namens `main.ldl` besitzen.

### Build-Aktion fehlt

Die Build-Aktion erscheint nur, wenn im Dokumentverzeichnis eine Datei namens:

```text
loclass.lua
```

vorhanden ist.

### PDF-Aktion fehlt

Die PDF-Aktion erscheint erst, wenn unterhalb des Dokumentverzeichnisses eine
PDF-Datei gefunden wurde.

Nach einem erfolgreichen Build wird das Dokument erneut inspiziert.

## Sicherheits- und Datenmodell

`loclass-cockpit` speichert keine Dokumentinhalte in einer eigenen Datenbank.

Lokal gespeichert wird nur das zuletzt verwendete Root-Verzeichnis.

Das Cockpit:

- verändert keine Dateien außerhalb ausdrücklich gewählter Dokumentaktionen,
- schreibt Manifeste nicht selbst,
- führt keine automatischen Projektmigrationen durch,
- aktualisiert keine alten Starter-Projekte automatisch und
- synchronisiert keine Dokumente mit entfernten Repositories.

Die konkreten loclass- und Package-Validatoren bleiben die maßgebliche Instanz
für gültige Konfigurationen.

## Release

Version prüfen und Smoke-Test ausführen:

```bash
tests/smoke.sh
git diff --check
git status --short
```

Release committen:

```bash
git add README.md CHANGELOG.md tests/smoke.sh
git commit -m "docs: prepare cockpit v0.1.0"
```

Annotierten Tag erstellen:

```bash
git tag -a v0.1.0 -m "loclass-cockpit 0.1.0"
```

Branch und Tag pushen:

```bash
git push origin main
git push origin v0.1.0
```

## Lizenz

Eine Lizenz ist derzeit noch nicht festgelegt. Vor einer öffentlichen
Veröffentlichung sollte eine passende `LICENSE`-Datei ergänzt werden.
