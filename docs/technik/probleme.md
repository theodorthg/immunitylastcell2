# Technische Probleme und Lösungen (Logbuch)

Gesammelt während der Entwicklung, damit niemand dieselben Fallen zweimal findet.
Ausführlich: [leistung.md](leistung.md) (Ruckeln im Browser), [eingabe.md](eingabe.md)
(verschluckte Tastendrücke).

## Godot / GDScript

| Problem | Ursache | Lösung |
|---|---|---|
| Testskripte melden „Identifier Settings not declared“ | Mit `--script` gestartete Skripte werden kompiliert, bevor Autoloads existieren | `tests/runner.gd` lädt das Testskript erst zur Laufzeit (ADR 0011) |
| Neue `class_name` wird nicht gefunden („Could not find type PerfOverlay“) | Globaler Klassen-Cache in `.godot/` veraltet | einmal `Godot --headless --path . --import` |
| Parser-Fehler bei `var x := a if c else b` | Getypte Ternär-Ausdrücke auf Variant-Ergebnisse | Typ explizit angeben: `var x: float = …` |
| `Array.filter()` liefert untypisiertes Array, Zuweisung an `Array[Enemy]` scheitert | Typisierte Arrays | Schleife oder `assign()` |
| Fehler „ConfigFile.get_value: section/key not found“ trotz Default `null` | Ein `null`-Default gilt als „kein Default“ | vorher `has_section_key()` prüfen |
| Titelbild unsichtbar, Vollbild-Controls haben Größe 0 | `set_anchors_preset(FULL_RECT)` setzt nur Anker, keine Offsets | `set_anchors_and_offsets_preset(PRESET_FULL_RECT)` |
| „Invalid polygon“ / Triangulierungsfehler | Polygone mit Größe 0 bzw. entarteten Dreiecken (Titelbild vor dem Layout, Tor-Blütenblätter) | Größenprüfung in `_draw`, Tor mit `draw_primitive` |
| Hinweistext „40 %“ führt zu Format-Fehler | `%` in Format-Strings | `%%` schreiben |
| `Input.release_pressed_events()` nicht vorhanden | Methode ist in GDScript nicht verfügbar | Schleife über alle Aktionen mit `Input.action_release()` |
| Warnung „MSAA 2D not supported“ im Compatibility-Renderer | GLES3 unterstützt kein 2D-MSAA | Einstellung entfernt |
| Datei beginnt mit BOM, Godot meldet Parserfehler | PowerShell `Set-Content`/`Out-File` schreiben BOM | Dateien mit UTF-8 ohne BOM schreiben (Python/Write-Werkzeug) |
| Android-Paketname wird abgelehnt | Großbuchstaben im Paketnamen | `de.immunity.lastcell2` |

## Kampf und Balancing (aus den automatischen Kampftests)

| Problem | Lösung |
|---|---|
| Bei leerer Ausdauer kam Restschaden durch den Block | Deckungsbruch = 0 Schaden + 0,7 s Schonfrist (ADR 0004) |
| Spieler-Schwung traf Gegner direkt vor sich nicht | Hitboxen der Klinge nach vorn/oben vergrößert |
| Gegner standen beim Spawn einen Frame in der Luft, Block-Tests uneindeutig | Spawn mit `on_floor = true` |
| Ausweichrolle vor dem Kolossstampfer, dann traf die nachlaufende Schockwelle | Schockwelle langsamer (360 px/s), nach den I-Frames kann man die Rolle per Sprung abbrechen |
| Parierte Giftkugel flog über den Schützen hinweg | Reflektierte Geschosse zielen gerade auf den nächsten Gegner in Flugrichtung |
| Doppelsprung (Geißel) ging nach Raumstart nicht | `air_jumps` wird in `reset_for_room` gesetzt |
| Boss zu leicht im Autopilot-Lauf | Boss 760 → 1050 LP, Gegnerschaden steigt pro Raum |

## Leistung und Eingabe

| Problem | Lösung |
|---|---|
| Browser: Raum IX mit 12 FPS, 843 Draw Calls | Atlas-Batching, gebackene Hintergründe, Live-Terrain (ADR 0013, leistung.md) |
| Mikroruckeln bei 75/120/144-Hz-Bildschirmen | Physik-Interpolation (ADR 0012) |
| Tastendrücke während Hitstop/niedriger Bildrate verloren | Eingabe-Latch (ADR 0014, eingabe.md) |
| Latch + `is_action_just_pressed` zählte doppelt (344 statt 200 Drücke) | nur noch Latch |
| Messmodus im Browser legte einen echten Spielstand an | `persist = false` für Mess-Partien |
| Leistungszahlen im integrierten Browser-Fenster unbrauchbar | Ausgeblendete Browserfenster werden gedrosselt → Messung mit externem Chrome über CDP (`tools/browser_perf.js`) |

## Gamepad auf Android-Handhelds

| Problem | Ursache | Lösung |
|---|---|---|
| Auf dem Anbernic RG552 reagierten A, B, X, Y im Spiel nicht; Menü-Navigation mit Steuerkreuz und Stick ging | `Settings.apply_input()` legte `InputEventJoypadButton`/`-Motion` ohne Geräteangabe an. Godot setzt dann `device = 0`, die Aktion passt nur zum ersten Controller. Das eingebaute Pad des Handhelds hat eine andere Nummer. Die Menüs nutzen Godots Standardaktionen (`ui_*`), die für alle Geräte gelten (`device = -1`) | Alle Gamepad-Ereignisse mit `device = -1` (`Settings.ALL_DEVICES`). Eingabetest 9b prüft Controller mit Gerätenummer 1, 2, 3, 5. Live-Anzeige „Zuletzt erkannt“ unter Einstellungen → Gamepad & Maus |

| A bestätigte im Menü nur ein einziges Mal (RG552); Steuerkreuz/Stick navigierten | Godots `ui_accept` enthält in 4.8 nur Enter/Leertaste, `ui_cancel` nur Esc. Das „eine Mal“ war das Titelbild, das auf jede Taste reagiert | `Settings.apply_input()` ergänzt A → `ui_accept`, B → `ui_cancel` (device -1). UI-Test bedient Menü und Pause nur mit dem Gamepad |
| Im Test baute jeder A-Druck das Hauptmenü neu auf | `show_menu()` direkt aufgerufen, `on_title` blieb gesetzt („beliebige Taste“ aktiv) | `_set_screen()` beendet den Titelmodus bei jedem Bildschirmwechsel |

| Touch-Steuerung ließ sich am RG552 nicht abschalten | Die Wahl gab es (Einstellungen → Touch), aber A wirkte im Menü nicht und Reiter ließen sich mit dem Gamepad kaum wechseln | A/B-Fix (s. o.) plus LB/RB bzw. Bild↑/↓ wechseln Reiter und fokussieren das erste Element; UI-Test stellt Touch nur per Gamepad auf „Aus“ |
| ADB fand das RG552 nicht | Das Gerät meldete sich nur als Dateiübertragung (USB-PID 0007), die ADB-Schnittstelle (PID 0017) fehlte. Zusätzlich blockiert eine Windows-Firewall-Regel eingehend `tools/android-sdk/platform-tools/adb.exe` (betrifft nur ADB über WLAN, nicht USB) | APK per Dateiübertragung (MTP) in „Download“ kopiert und am Gerät installiert |

| A und B am RG552 vertauscht | Godot zählt Gamepad-Tasten nach Position (A = unten). Das RG552 trägt „A“ rechts (Nintendo-Anordnung) | Tastenlayout „Nintendo / Handheld“ (tauscht A↔B, X↔Y inkl. Menü) und freie Gamepad-/Maus-Belegung |
| Pfeilzeichen (↑↓←→) erschienen als Kästchen | Die eingebettete Schrift enthält keine Pfeile | In Spieltexten ausgeschrieben („D-Pad hoch“, „Bild auf“) |
| Test „Erfassung bricht nach 6 s ab“ schlug fehl | Testlauf mit fester Bildrate: Spielzeit läuft schneller als die Wanduhr (`Time.get_ticks_msec`) | Wartezeit über `delta` in `_process` zählen |

## Oberfläche

| Problem | Lösung |
|---|---|
| Raumtitel des HUD schien durch das Pausen-/Einstellungsmenü | Titel nur im Zustand „play“ zeichnen |
| Lange Listen in den Einstellungen: man sah nicht, dass man scrollen kann; mit D-Pad verschwand der Fokus unten | Gut sichtbare Scrollleiste im Theme, `follow_focus` an den ScrollContainern |
| Mausrad scrollte im Browser scheinbar nicht | Godot braucht vorher eine Mausbewegung über dem Element (Hover); mit echter Maus kein Problem, nur bei synthetischen Ereignissen |

## Plattformen

| Thema | Stand |
|---|---|
| Linux-Export | gebaut (`build/linux/`), mangels Linux/WSL auf dem Entwicklungsrechner **nicht gestartet** |
| Android | Debug-APK (arm64-v8a, armeabi-v7a, Querformat) gebaut und mit `aapt2` geprüft. Für den Play Store einen eigenen Release-Keystore anlegen (nie ins Git) |
| Browser | getestet in Chrome (CDP) und im integrierten Browser der Claude-App |
