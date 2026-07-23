# Changelog

## [0.2.0] - 2026-07-23

### Hinzugefügt

- Unterstützung für den eigenständigen `template/`-Bereich von
  `loclass-starter`.
- Sicheres temporäres Checkout für entfernte Starter-Quellen.

### Geändert

- Neue Dokumente enthalten nur noch die Endanwender-Vorlage und keine
  Repository-, Entwicklungs-, Test- oder Beispielinhalte.
- Ältere Starter ohne `template/` bleiben als Fallback weiterhin nutzbar.

Alle wesentlichen Änderungen an `loclass-cockpit` werden in dieser Datei
dokumentiert.

## [0.1.1] - 2026-07-18

### Hinzugefügt

- vollständige Installations- und Bedienungsdokumentation
- nichtinteraktiver Smoke-Test
- Prüfung externer Abhängigkeiten
- Syntaxprüfung aller Lua-Dateien
- Prüfung der Lua-Module und der öffentlichen `run()`-Funktion
- Prüfung der Dokumenterkennung
- Prüfung der loclass-Package-Schnittstelle
- optionale Prüfung des Konfigurationsschemas von `loclass.tlp`

## [0.1.0] - 2026-07-18

### Hinzugefügt

- Auswahl und Speicherung eines Dokument-Roots
- Erkennung von loclass-Dokumenten in direkten Unterverzeichnissen
- Dokumentauswahl über `fzf`
- Öffnen von Dokumenten im konfigurierten Editor
- Anzeige von Manifesten über die loclass-CLI
- Ausführung dokumenteigener Builds
- Öffnen erzeugter PDF-Dateien
- Erzeugung neuer Dokumente aus `loclass-starter`
- Auswahl installierter loclass-Packages
- generische Auswertung von Package-Konfigurationsschemata
- interaktive Konfiguration von Package-Feldern
- Aktualisierung von Metadaten und Package-Konfigurationen über die
  loclass-CLI

### Architektur

- keine eigene LDL- oder YAML-Verarbeitung
- keine Package-spezifische Fachlogik
- Dateisystem als Workspace
- vollständige Bearbeitbarkeit der Dokumente auch ohne Cockpit
