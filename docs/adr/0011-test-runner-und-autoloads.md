# ADR 0011: Test-Runner mit verzögertem Laden und Autopilot

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Headless-Tests werden mit `godot --script` gestartet. Ein so gestartetes Skript wird
kompiliert, **bevor** Autoloads (`Settings`, `SaveData`, `Audio`) existieren. Jeder Verweis
darauf ist dann ein Parser-Fehler.

## Entscheidung
- `tests/runner.gd` kennt keine Autoloads. Es wartet einen Frame, setzt den Testspeicherpfad
  und lädt dann das eigentliche Testskript per `load()`. Ein Watchdog bricht hängende Tests ab.
- `tools/run_tests.sh` führt die Suiten **parse, combat, input, ui, full** aus und wertet
  zusätzlich jede Zeile „SCRIPT ERROR“ als Fehlschlag.
- `tests/autopilot.gd` ist ein Bot, der über `PlayerControl` spielt (blocken, parieren,
  ausweichen, Fähigkeiten). Der Gesamtlauf spielt damit alle 11 Räume.

## Konsequenzen
- \+ Echte Integrationstests inkl. Hauptszene, Menüs und Gesamtdurchlauf.
- \+ Der Autopilot dient zugleich als Balancing-Messgerät (Treffer je Angriff und Raum).
