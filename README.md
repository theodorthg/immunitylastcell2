# Immunity the last cell 2

2D-Side-Scroller-Actionspiel im Stil „Dark Biological Fantasy“: Du bist die letzte
weiße Blutzelle und kämpfst dich durch Adern, Lymphknoten, Lunge, Darm und nekrotisches
Gewebe bis ins septische Herz zum Boss **Septikor**.

- 10 Kampfräume + Bosskampf, fünf Bakterien-Arten, die nacheinander eingeführt werden
  (Staphylokokken-Krieger, Bazillen-Lanzer, Spirillen-Peitscher, Geißel-Speier,
  Streptokokken-Koloss), dazu resistente Elite-Stämme
- Nahkampf mit 3er-Kombo, Block und Parade, Ausweichrolle mit Unverwundbarkeit
  (I-Frames) durch Gegner hindurch, Sprung über Gegner, Fähigkeiten (Zytokin-Puls,
  Antikörper-Wurf, Zellreparatur)
- **Evolution**: Nach jedem Raum teilt sich die Zelle und wählt eine von drei
  Mutationen (Membran, Zytoskelett, Organellen). Das **Immungedächtnis** macht dich
  stärker gegen jede Bakterienart, die du oft besiegst.
- Titelbild mit Hauptmenü (Spiel fortsetzen, Neues Spiel, Einstellungen, Bestenliste),
  Charakter mit Name und Membranfarbe, drei Schwierigkeitsgrade, Bestenliste nach
  Spielzeit (lokal bzw. im Browser gespeichert), Sound- und Tasten-Einstellungen
- Plattformen: **Browser**, **Windows**, **Linux** (Tastatur + Maus, Gamepad) und
  **Android** im Querformat (Touch oder Bluetooth-Gamepad/D-Pad)

Engine: **Godot 4.8 stable** (GDScript, Renderer „GL Compatibility“), siehe
[ADR 0001](docs/adr/0001-godot-4-8-gdscript-compatibility.md).

## Steuerung (Standard; Tastatur, Gamepad und Maus frei belegbar unter Einstellungen)

| Aktion | Tastatur | Maus | Gamepad |
|---|---|---|---|
| Laufen | A / D, Pfeiltasten | – | linker Stick, D-Pad |
| Springen (2× mit Geißel) | Leertaste / W | – | A, D-Pad hoch |
| Angriff (3er-Kombo) | J / Enter | Linksklick | X |
| Blocken / Parieren | K / Strg (halten) | Rechtsklick (halten) | LB / LT |
| Ausweichrolle | L / Umschalt | Mittelklick | B |
| Zytokin-Puls | U / Q | Maustaste 4 | Y |
| Antikörper-Wurf | I / E | Maustaste 5 | RB |
| Zellreparatur (heilen) | H / R | – | RT / rechter Stick drücken |
| Durch Plattform fallen | S + Springen | – | runter + A |
| Pause / Menü | Esc / P | Pause-Knopf | Start oder Select |
| Einstellungen: Reiter wechseln | Bild auf / Bild ab | Reiter antippen | LB / RB |
| Menü: Bestätigen / Zurück | Enter / Esc | Klick | A / B |
| Vollbild (Desktop) | F11 | – | – |

Stimmen A und B am Gamepad nicht mit den Aufdrucken überein (Nintendo-Layout, viele
Handhelds wie das Anbernic RG552), unter **Einstellungen → Gamepad → Tastenlayout**
„Nintendo / Handheld“ wählen. Das tauscht A↔B und X↔Y, auch fürs Bestätigen im Menü.

Rot leuchtende Angriffe (mit Warndreieck) sind **nicht blockbar**: ausweichen oder springen.
Im letzten Moment blocken heißt **Parade**: Der Gegner taumelt und Geschosse fliegen zurück.

## Schnellstart (Entwicklung)

```powershell
git clone https://github.com/theodorthg/immunitylastcell2.git
cd immunitylastcell2
powershell -ExecutionPolicy Bypass -File tools\setup.ps1      # Godot 4.8 + Export-Templates
tools\godot\Godot_v4.8-stable_win64.exe --path . -e           # Editor öffnen
```

Linux: `bash tools/setup.sh` und danach `tools/godot/Godot_v4.8-stable_linux.x86_64 --path . -e`.
Android zusätzlich: `tools\setup.ps1 -Android` bzw. `bash tools/setup.sh --android` (JDK 17 nötig).

Die Godot-Binärdateien, Export-Templates, das Android-SDK und ffmpeg liegen **nicht** im
Repository. Die Setup-Skripte laden sie nach `tools/` (Ordner ist in `.gitignore`).

Was sonst noch nicht im Repository liegt (bewusst):

- **Builds** (`build/`): mit den Export-Befehlen unten neu erzeugen.
- **Android-Signatur:** Godot legt beim ersten Export selbst einen Debug-Keystore an. Im
  Editor unter *Editor → Editoreinstellungen → Export → Android* den SDK-Pfad
  (`tools/android-sdk`) und das JDK 17 eintragen. Für den Play Store einen eigenen
  Release-Keystore anlegen und sicher aufbewahren, nicht ins Git.
- **Sitzungsprotokoll von Claude Code:** `docs/tools/make_transcript.py` liest es vom
  Entwicklungsrechner. Das fertige `docs/Sitzungstranskript.odt` liegt im Repository, neu
  erzeugen lässt es sich nur dort. Den Projektkontext für Claude enthält `CLAUDE.md`.
- **Optionale Werkzeuge** für Doku und Medien: Python 3 (Transkript, Präsentation),
  LibreOffice (Prüfung der .odt/.odp), Chrome oder Edge (Diagramme, Browsertests), Node.js 22
  (Webserver, MCP), ffmpeg (`setup.ps1 -Ffmpeg`, nur für Musik/Video).

## Tests

```bash
tools/run_tests.sh          # alle Suiten (Git Bash unter Windows oder Linux)
tools/run_tests.sh combat   # einzeln: parse | combat | input | ui | full
```

| Suite | Inhalt |
|---|---|
| parse | alle Skripte kompilieren |
| combat | 105 Prüfungen: jeder Gegnerangriff ungeschützt, geblockt (0 Schaden), bei leerer Ausdauer (Deckung bricht, 0 Schaden), pariert, ausgewichen; Sprung über Gegner, Durchrollen, Block von hinten wirkungslos, Reichweiten, Kombo, Fähigkeiten, Mutationen, Gedächtnis, Speichern |
| input | 16 Prüfungen mit echten Tastatur-/Maus-/Gamepad-/Touch-Ereignissen, auch Controller mit Gerätenummer ≠ 0; kein Druck geht verloren (auch während Treffer-Stopps) |
| ui | Titel, Menü, Einstellungen, Bestenliste, Charakter, Pause, Tod, Evolution, Sieg |
| full | Autopilot spielt das ganze Spiel von Raum I bis zum Sieg über Septikor |

Im Browser: `node tools/browser_perf.js 9` misst die Bildrate,
`node tools/browser_input_check.js` prüft Tastendrücke End-to-End in Chrome/Edge.

## Exporte bauen

```powershell
$g = "tools\godot\Godot_v4.8-stable_win64_console.exe"
& $g --headless --path . --export-release "Web" build/web/index.html
& $g --headless --path . --export-release "Windows" build/windows/ImmunityTheLastCell2.exe
& $g --headless --path . --export-release "Linux" build/linux/ImmunityTheLastCell2.x86_64
& $g --headless --path . --export-debug "Android" build/android/ImmunityTheLastCell2.apk
node tools/serve_web.js 8061     # Web-Build unter http://localhost:8061
```

Der Web-Build braucht keine besonderen HTTP-Header (ohne Threads, siehe ADR 0010) und
läuft auf jedem statischen Webspace, z. B. GitHub Pages.

## Projektaufbau

```
scenes/main.tscn          Einstiegsszene (App-Hülle scripts/main.gd)
scripts/autoload/         Settings, SaveData, Audio (global)
scripts/core/             Gfx (Zeichen-Primitive), Rig (Gelenk-Animation)
scripts/game/             Game (Partie), Room, Terrain, Background, Effects, Projectile,
                          Evolution, RunState, RoomData
scripts/game/actors/      Actor → Player, Enemy → coccus, bacillus, spirillum,
                          flagellate, brute, boss; PlayerControl (Eingabe)
scripts/game/combat/      Attack (Angriffsdaten), Hitbox
scripts/ui/               Menüs, HUD, Touch-Steuerung, Overlays
assets/                   Schrift (Cinzel, OFL), Sounds (prozedural erzeugt)
tests/                    Test-Runner, Testsuiten, Autopilot, Aufnahme-Skripte
tools/                    Setup, Tests, Web-Server, Mess-Skripte, Sound-Generator
docs/                     ADRs, Technik, Spieldesign, Medien, Transkript, Präsentation
```

Weiterführend: [Spieldesign](docs/spieldesign.md) · [Architekturentscheidungen](docs/adr/README.md) ·
[Technische Probleme](docs/technik/probleme.md) · [Leistung](docs/technik/leistung.md) ·
[Eingabe](docs/technik/eingabe.md) · [CLAUDE.md](CLAUDE.md) (Kontext für KI-gestützte Weiterarbeit)

## Lizenzen

Code und Grafik: eigenes Werk (alles prozedural erzeugt). Sounds: prozedural mit
`tools/gen_audio.py` synthetisiert. Schrift Cinzel: SIL Open Font License
(`assets/fonts/OFL.txt`). Godot Engine: MIT-Lizenz.
