# CLAUDE.md – Kontext für die Weiterarbeit

Dieses Dokument richtet sich an KI-Assistenten (Claude Code) und Menschen, die das
Projekt fortführen. Sprache im Projekt: **Deutsch** (Kommentare, Doku, Spieltexte).

## Auftrag (Originalanforderungen des Auftraggebers, sinngemäß vollständig)

- 2D-Side-Scroller-Actionspiel **„Immunity the last cell 2“**, spielbar im **Browser**,
  auf **Android (quer)** mit **Touch oder Bluetooth-D-Pad**, unter **Windows** und **Linux**.
  Claude übernimmt die praktische Programmierung, nicht nur Beratung.
- Weiße humanoide Blutzelle als Protagonist kämpft im menschlichen Körper gegen
  humanoide Bakterien. Stil **Dark Biological Fantasy / Dark Sci-Fi** (wie Dark Souls,
  nur 2D und im Körper), dunkle rote organische Umgebungen, aber nicht zu dunkel.
- **10 normale Kampfabschnitte + abschließender Bosskampf**. **Fünf** unterschiedliche
  Bakterien-Gegner mit einzigartigem Aussehen und eigenen Angriffen, nacheinander
  eingeführt. Von Raum zu Raum schwerer, Boss als Höhepunkt.
- Mechaniken: **Nahkampf, Blocken, Ausweichen, Fähigkeiten**. Besonders testen: **kein
  Schaden beim Blocken** (zuverlässige Schadenserkennung). **Über Gegner springen**.
  **Ausweichen mit I-Frames, durch Gegner hindurchrollen**. **Hitboxen** für Spieler
  und Gegner.
- Ein zur Zellbiologie passendes System wie **Evolution**, das das Spiel abhebt.
- Spielbares Spiel, kein Prototyp. Das Wort **„Demo“ darf nirgends im Spiel** vorkommen
  (Release-Version).
- **Git-Repository** im Projektordner, erste Version erst **am Ende pushen** (der
  Auftraggeber loggt sich dafür selbst im Browser bei GitHub ein). Weiterarbeit zu Hause
  auf einem anderen Rechner muss möglich sein.
- Übersichtlich programmieren, Wartung einfach halten, **technische Probleme
  dokumentieren**. Nicht nur die Anweisungen speichern.
- **Alles im integrierten Browser testen.** Windows/Linux/Browser: **Maus und Tastatur**.
- **Sounds**, tolles **Intro-Bild mit Hauptmenü** (Spiel fortsetzen, Einstellungen,
  Bestenliste, Neues Spiel), **Sound- und Tastatur-Einstellungen**, **Bestenliste nach
  Spielzeit**, lokal bzw. im Browser gespeichert. Charakter mit **Name und Farbe**.
- Nach erfolgreichem Testen: **Sitzungstranskript als .odt** (unterschiedliche
  Schriften für Kommandos, Nutzereingaben, Überlegungen und Aktionen) und eine
  **Präsentation als .odp** (vor allem Überschriften, kaum Text, aussagekräftige
  Screenshots, Diagramme zu Programmierung/OOP, ADR-Auszüge, kurzes Spielvideo).
- Nachtrag während der Sitzung: prüfen, dass **keine Tastendrücke verschluckt werden**
  und dass die prozedurale Vektorgrafik **nicht ruckelt, vor allem im Browser**
  (→ docs/technik/eingabe.md, docs/technik/leistung.md).

## Werkzeuge und Befehle

- Godot **4.8 stable** liegt in `tools/godot/` (nicht im Git, `tools/setup.ps1` / `setup.sh`).
- Tests: `tools/run_tests.sh [parse|combat|input|ui|full]`. Headless-Läufe immer mit
  `GODOT_MCP_RUNTIME=0` (das Skript setzt es), sonst startet der MCP-Laufzeitserver.
- Tests laufen über `tests/runner.gd`. Ein per `--script` gestartetes Skript wird
  kompiliert, **bevor** Autoloads existieren. Deshalb lädt der Runner das eigentliche
  Testskript erst zur Laufzeit (ADR 0011). Tests schreiben in `user://immunity2_test.cfg`,
  nie in die echte Spielerdatei.
- Neue `class_name`-Klassen brauchen einmal `Godot --headless --path . --import`, damit
  der globale Klassen-Cache sie kennt.
- Web: `node tools/serve_web.js 8061` (Launch-Konfiguration „web“ in `.claude/launch.json`).
  Messmodus `index.html?perf&room=9` (Konsole), `tools/browser_perf.js`, `tools/browser_input_check.js`.
- MCP: `.mcp.json` (godot-mcp-server 1.1.2) + Plugin `addons/godot_mcp_toolkit`
  (wird beim Export ausgeschlossen). Warnung „Godot 4.8 detected – latest tested 4.7.0“
  ist harmlos.
- ffmpeg (nur für `tools/gen_audio.py`, Musik → OGG) liegt in `tools/ffmpeg/` (nicht im Git).

## Architektur in Kürze

- `scripts/main.gd` = App-Hülle (Titel, Menüs). `scripts/game/game.gd` = eine Partie
  (Räume, Evolution, Tod, Sieg). Kommunikation über Signale (ADR 0005).
- Eigene AABB-Physik und Hitboxen statt Godot-Physik (ADR 0003). Reihenfolge pro
  Physik-Schritt im Raum: Akteure bewegen → Körper trennen → Kampf auflösen → Orbs →
  Wellen → Tor → Kamera.
- `Attack` = reine Daten (Vorlauf/aktiv/Erholung, Box relativ zu den Füßen, blockbar,
  parierbar, Wucht, Vorstoß). `Hitbox` merkt sich getroffene Ziele (ein Treffer pro Schwung).
- Kampfregeln (ADR 0004): Block nur frontal. Parade in den ersten 0,2 s. Bricht die
  Deckung, gibt es trotzdem 0 Schaden und 0,7 s Schonfrist. Rot markierte Angriffe sind
  nicht blockbar. Rolle mit 0,32 s I-Frames, danach Sprung-Abbruch möglich.
- Spieler/Gegner lesen Eingaben nur über `PlayerControl` (Mensch, Test oder Autopilot).
- Alle Grafik prozedural (`Gfx`, `Rig`). Für Leistung **immer `Gfx.disc/line/glow`**
  statt `draw_circle/draw_line` verwenden, große statische Flächen backen (ADR 0013).
- Physik 60 Hz mit Physik-Interpolation. Teleports brauchen `reset_physics_interpolation()`.

## Konventionen

- GDScript mit statischen Typen. Keine getypten Ternär-Ausdrücke mit `:=` auf
  Variant-Ergebnisse (Parser-Fehler), stattdessen explizit typisieren.
- `set_anchors_and_offsets_preset(PRESET_FULL_RECT)` statt `set_anchors_preset` für
  Vollbild-Controls (sonst bleibt die Größe 0, siehe docs/technik/probleme.md).
- `ConfigFile.get_value(section, key, null)` wirft Fehler. Erst `has_section_key` prüfen.
- Texte mit `%` in Format-Strings als `%%` schreiben.
- Gamepad-Ereignisse für die InputMap immer mit `device = -1` anlegen (alle Controller),
  sonst reagiert nur Gerät 0 (eingebaute Pads von Android-Handhelds bleiben stumm).
- Neue Gegner: Unterklasse von `Enemy` in `scripts/game/actors/enemies/`, in
  `Enemy.KINDS`/`NAMES` eintragen, Angriffe als `Attack.make({...})`. Die Kampftests
  prüfen automatisch jeden Angriff (Block, Parade, Ausweichen).
- Keine Pfeil- oder Sonderzeichen außerhalb der Schrift in Spieltexten (↑↓←→ erscheinen
  als Kästchen); „–“, „…“ und Umlaute gehen.
- Commit-Nachrichten auf Deutsch.

## Offene Punkte / Ideen

- Linux-Build wurde exportiert, aber mangels Linux/WSL auf dem Entwicklungsrechner
  nicht gestartet.
- Getestetes Android-Gerät: Anbernic RG552 (APK per Dateiübertragung installiert; ADB kam dort
  nicht zustande). Läuft mit Tastenlayout „Nintendo / Handheld“ (A rechts), vom Auftraggeber
  am 18.12.2026 bestätigt: Menü, Spiel, A/B korrekt.
- Android-APK ist mit dem Debug-Keystore signiert. Für den Play Store einen
  Release-Keystore anlegen (nicht ins Git!).
- Der Autopilot (`tests/autopilot.gd`) eignet sich als Balancing-Werkzeug: Der
  Gesamtdurchlauf protokolliert Treffer je Gegnerangriff und Raum.
