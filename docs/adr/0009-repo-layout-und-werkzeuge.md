# ADR 0009: Repository-Aufbau und lokale Werkzeuge außerhalb von Git

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Das Projekt soll auf einem anderen Rechner weitergeführt werden. Godot (ca. 150 MB),
Export-Templates, Android-SDK und ffmpeg gehören nicht ins Repository.

## Entscheidung
- Werkzeuge liegen in `tools/godot`, `tools/ffmpeg`, `tools/android-sdk` und sind in
  `.gitignore`. `tools/setup.ps1` und `tools/setup.sh` laden sie reproduzierbar.
- Builds in `build/` (ignoriert), Doku in `docs/` (mit `.gdignore`, damit Godot die
  Medien nicht importiert).
- Testskripte in `tests/`, MCP-Plugin in `addons/`. Beide werden beim Export ausgeschlossen.
- `.gitattributes` normalisiert Textdateien (`text=auto`, Shell-Skripte immer LF) und
  markiert PNG als binär.

## Konsequenzen
- \+ Klonen und Setup-Skript ausführen, schon ist die Umgebung vollständig.
- − Die erste Einrichtung lädt etwa 1,5 GB (Godot + Templates).
