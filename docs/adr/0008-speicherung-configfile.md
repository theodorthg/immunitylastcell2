# ADR 0008: Speicherung mit ConfigFile unter user://

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Einstellungen, Spielstand und Bestenliste sollen lokal bzw. im Browser gespeichert
werden, ohne Server.

## Entscheidung
- Eine Datei `user://immunity2.cfg` (Abschnitte `settings`, `keys`, `run`, `scores`).
- Godot bildet `user://` im Browser automatisch auf **IndexedDB** ab, auf Android auf den
  App-Speicher und unter Windows auf `%APPDATA%\Godot\app_userdata\…`.
- Der Pfad ist eine Variable (`save_path`). Tests leiten ihn auf
  `user://immunity2_test.cfg` um und berühren nie die echte Spielerdatei.
- Lesen immer mit `has_section_key` (siehe docs/technik/probleme.md).

## Konsequenzen
- \+ Menschenlesbar, robust, kein Server nötig.
- − Browser-Speicher geht beim Löschen der Website-Daten verloren (dokumentiert).
