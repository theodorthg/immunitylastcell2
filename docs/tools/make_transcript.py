"""Erzeugt docs/Sitzungstranskript.odt aus dem echten Claude-Code-Sitzungsprotokoll.

    python -I docs/tools/make_transcript.py [pfad/zur/sitzung.jsonl]

Ohne Pfad wird das neueste Protokoll unter ~/.claude/projects/C--tmp-immunitycell2 benutzt.
Der chronologische Teil wird automatisch aus dem Protokoll gewonnen (Eingaben des Nutzers,
Mitteilungen von Claude, ausgeführte Kommandos, Ergebnisse); Einleitung, Kapitel-
Überlegungen und Zusammenfassung sind redaktionell ergänzt.
"""
import datetime as dt
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from odf import NS, escape, png_size, text_runs, write_package  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / 'docs' / 'media' / 'screens'
DIAG = ROOT / 'docs' / 'media' / 'diagrams'
OUT = ROOT / 'docs' / 'Sitzungstranskript.odt'
TZ = dt.timezone(dt.timedelta(hours=1))      # Ortszeit (MEZ)

MAX_CMD_LINES = 9
MAX_RESULT_LINES = 4

E = []   # (art, wert) – Arten: h1, h2, p, user, cmd, think, act, err, img, note


def h1(t): E.append(('h1', t))
def h2(t): E.append(('h2', t))
def p(t): E.append(('p', t))
def user(t): E.append(('user', t))
def cmd(t): E.append(('cmd', t))
def think(t): E.append(('think', t))
def act(t): E.append(('act', t))
def err(t): E.append(('err', t))
def note(t): E.append(('note', t))
def tm(t): E.append(('time', t))
def res(t): E.append(('res', t))
def img(path, caption, width_cm=15.0): E.append(('img', (path, caption, width_cm)))


# ---------------------------------------------------------------------------
# Datenschutz: lokale Benutzerpfade und private Adressen nicht ins Dokument
# ---------------------------------------------------------------------------
SCRUB = [
    (re.compile(r'[A-Za-z0-9._%+-]+@mail\.de'), '[E-Mail]'),
    (re.compile(r'C:[\\/]+Users[\\/]+[^\\/\s"\']+', re.I), '%USERPROFILE%'),
    (re.compile(r'/c/Users/[^/\s"\']+', re.I), '%USERPROFILE%'),
    # Windows-Benutzername auch außerhalb von Pfaden (z. B. Besitzer in „ls -la“)
    (re.compile(r'\b' + re.escape(Path.home().name) + r'\b', re.I), '[Benutzer]'),
]


def clean(s):
    s = s.replace('\r\n', '\n')
    for rx, rep in SCRUB:
        s = rx.sub(rep, s)
    # Steuerzeichen, die XML nicht erlaubt
    return re.sub(r'[\x00-\x08\x0b\x0c\x0e-\x1f]', '', s)


def shorten(s, max_lines, max_chars=900):
    lines = s.strip('\n').split('\n')
    cut = len(lines) > max_lines
    lines = lines[:max_lines]
    out = '\n'.join(ln if len(ln) <= 170 else ln[:167] + ' …' for ln in lines)
    if len(out) > max_chars:
        out, cut = out[:max_chars].rstrip() + ' …', True
    if cut:
        out += '\n[… gekürzt]'
    return out


# ---------------------------------------------------------------------------
# Kapitel (Beginn in UTC laut Protokoll) mit redaktioneller Kern-Überlegung
# ---------------------------------------------------------------------------
CHAPTERS = [
    ('12:26:00', 'Auftrag und Umgebung',
     'Erst prüfen, was unter C:\\tmp\\project-claude schon vorhanden ist (Git, Godot 4.8, MCP-Plugin, '
     'Android-SDK, Export-Templates), statt alles neu zu installieren. Das neue Repository gehört nach '
     'C:\\tmp\\immunitycell2, die Werkzeuge liegen dort in tools/ außerhalb von Git.'),
    ('12:31:38', 'Projektgerüst, Einstellungen, Speicherung, Sounds',
     'Zuerst die Dinge, von denen alles andere abhängt: Projektkonfiguration (GL Compatibility, 1280×720, '
     'Querformat), globale Dienste für Einstellungen/Tasten, Speicherstand/Bestenliste und Audio. Sounds '
     'werden synthetisiert, damit es keine Lizenzfragen gibt.'),
    ('12:36:57', 'Kampfsystem und Spielfigur',
     'Die Zusage „kein Schaden beim Blocken“ verlangt eine deterministische Trefferlogik. Deshalb eigene '
     'AABB-Physik, Angriffe als reine Daten (Attack) und Hitboxen, die sich getroffene Ziele merken. '
     'Die Basisklasse Actor bündelt alles, was Spieler und Gegner gemeinsam haben.'),
    ('12:44:12', 'Gegner, Boss und Räume',
     'Fünf Bakterienarten mit klar unterscheidbarer Silhouette und eigenen Angriffen, nacheinander in den '
     'Räumen I–V eingeführt; danach resistente Elite-Stämme und mehr Gegner pro Welle. Der Boss Septikor '
     'kombiniert in drei Phasen die Muster aller Arten.'),
    ('12:49:14', 'Welt, Oberfläche und Menüs',
     'Dunkelrot, aber lesbar: Hintergründe als Parallax-Ebenen mit acht Körperregionen, Figuren hell '
     'abgesetzt. Alle Menüs erben von UiScreen, damit Tastatur, Gamepad, D-Pad und Touch überall gleich '
     'funktionieren.'),
    ('12:59:03', 'Erste Prüfung: Import, Parser, Kampftests',
     'GDScript meldet viele Fehler erst beim Laden. Daher zuerst ein Parser-Check aller Skripte, dann '
     'die Kampftests, die für jeden Gegnerangriff Treffer, Block, Deckungsbruch, Parade und Ausweichen prüfen.'),
    ('13:14:38', 'Autopilot, Balancing und Oberflächentests',
     'Ein Bot, der wie ein Mensch spielt, beweist, dass das ganze Spiel von Raum I bis zum Sieg schaffbar '
     'ist, und liefert Zahlen für das Balancing (Treffer je Gegnerangriff und Raum).'),
    ('13:26:04', 'Web-Export und erster Browsertest',
     'Der Browser ist die heikelste Plattform (WebGL, Fokus, Speicher in IndexedDB). Deshalb früh exportieren '
     'und im integrierten Browser spielen.'),
    ('13:33:24', 'Nachfrage: Werden Tastendrücke verschluckt?',
     'Die Nachfrage war berechtigt: is_action_just_pressed gilt nur für einen Physikschritt. Während eines '
     'Treffer-Stopps oder bei Bildraten unter 60 FPS gehen kurze Drücke verloren. Lösung: Eingabe-Latch mit '
     'Zeitstempel, belegt mit Tests über echte Ereignisse.'),
    ('13:36:28', 'Flüssige Darstellung messen und optimieren',
     'Erst messen, dann optimieren: Im Browser lief Raum IX nur mit 12 FPS bei über 800 Draw Calls. '
     'Ursache sind viele kleine Zeichenbefehle der Vektorgrafik. Lösung: Primitive über einen Atlas bündeln, '
     'statische Ebenen backen, Physik-Interpolation gegen Mikroruckeln.'),
    ('13:55:19', 'Funktionstest im integrierten Browser',
     'Alles, was ein Spieler anfasst, einmal wirklich bedienen: Menü, Charakter, Spielen, Pause, '
     'Einstellungen, Tastenbelegung, Speichern über Neuladen hinweg, Bestenliste.'),
    ('14:04:27', 'Exporte für Windows, Linux und Android',
     'Alle Zielplattformen bauen und so weit wie möglich prüfen. Linux konnte mangels Linux/WSL nur gebaut, '
     'nicht gestartet werden. Das ist dokumentiert.'),
    ('14:05:53', 'Dokumentation, ADRs und Setup-Skripte',
     'Die Doku muss die Weiterarbeit zu Hause ermöglichen: README mit Schnellstart, CLAUDE.md mit dem '
     'Originalauftrag, 14 ADRs, Problem-Logbuch und Setup-Skripte, die Godot 4.8 reproduzierbar laden.'),
    ('14:09:58', 'Screenshots, Spielvideo und Diagramme',
     'Bilder entstehen aus echten Spielszenen (Autopilot bzw. kleine Skript-Steuerungen für Parade und Rolle), '
     'das Video mit Godots Movie Writer. Diagramme werden aus Code erzeugt, damit sie aktualisierbar bleiben.'),
    ('14:25:49', 'Transkript, Präsentation und Git',
     'Das Transkript wird aus dem echten Sitzungsprotokoll erzeugt, nicht nacherzählt. Zum Schluss alles '
     'committen. Den Push übernimmt der Nutzer, weil die GitHub-Anmeldung im Browser seine Sache ist.'),
    ('15:36:40', 'Veröffentlichung auf GitHub',
     'Repository-Name vom Nutzer übernehmen, Clone-Adresse in README und Präsentation anpassen, dann pushen. '
     'Die Anmeldung läuft über den Git Credential Manager im Browser, die Zugangsdaten gibt der Nutzer selbst ein.'),
    ('15:52:17', 'Test auf dem Android-Handheld Anbernic RG552',
     'ADB fand das Gerät nicht, weil es sich nur zur Dateiübertragung meldete (USB-PID 0007 statt 0017 mit '
     'ADB-Schnittstelle). Statt weiter zu raten: APK per MTP in den Download-Ordner kopieren und den Nutzer '
     'am Gerät installieren lassen.'),
    ('15:59:39', 'Gamepad-Tasten auf dem Handheld',
     'Menü-Navigation ging, A/B/X/Y nicht: Godots ui_*-Aktionen gelten für alle Geräte, die eigenen '
     'Gamepad-Ereignisse hatten dagegen device = 0. Das eingebaute Pad hat eine andere Nummer. '
     'Fix: device = -1, belegt mit einem Test für Controller 1, 2, 3 und 5.'),
    ('16:13:26', 'Menü-Bestätigung, Pause und Beenden',
     'A bestätigte „genau einmal“: Das war das Titelbild, das auf jede Taste reagiert. ui_accept/ui_cancel '
     'kennen in Godot 4.8 keine Gamepad-Taste. Dazu Start/Select für die Pause und „Beenden“ auch auf Android.'),
    ('16:20:27', 'Touch-Wahl per Gamepad, ADB-Ursache',
     'Die Touch-Einstellung gab es schon, sie war mit dem Gamepad nur schwer erreichbar. LB/RB wechseln '
     'jetzt die Reiter. Bei ADB fand sich eine blockierende Firewall-Regel, die aber nur WLAN-ADB betrifft. '
     'Sicherheitseinstellungen ändert der Nutzer selbst.'),
    ('16:25:55', 'Freie Belegung für Gamepad und Maus',
     'Godot zählt Gamepad-Tasten nach Position, das RG552 trägt „A“ rechts (Nintendo-Anordnung). Ein '
     'Tastenlayout-Schalter tauscht A↔B und X↔Y samt Menü-Bestätigung. Dazu wie bei der Tastatur freie '
     'Belegung für Gamepad und Maus mit Tausch statt Doppelbelegung.'),
    ('17:23:20', 'Transkript und Präsentation aktualisiert',
     'Die Ergebnisse vom echten Gerät gehören in die Unterlagen: neue Kapitel, neue Folien und Screenshots '
     'der Einstellungen.'),
]


def find_log():
    if len(sys.argv) > 1:
        return Path(sys.argv[1])
    d = Path.home() / '.claude' / 'projects' / 'C--tmp-immunitycell2'
    logs = sorted(d.glob('*.jsonl'), key=lambda f: f.stat().st_size)
    return logs[-1]


def ts(s):
    return dt.datetime.fromisoformat(s.replace('Z', '+00:00'))


def result_text(content):
    if isinstance(content, str):
        return content
    out = []
    for b in content or []:
        if isinstance(b, dict) and b.get('type') == 'text':
            out.append(b.get('text', ''))
    return '\n'.join(out)


def tool_entry(name, inp):
    """Gibt (Aktion, Kommando) zurück; None = nicht ins Transkript."""
    if name in ('Bash', 'PowerShell'):
        desc = inp.get('description', '')
        shell = 'bash' if name == 'Bash' else 'PowerShell'
        return (f'{desc} ({shell}{", im Hintergrund" if inp.get("run_in_background") else ""})', inp.get('command', ''))
    if name == 'Write':
        n = inp.get('content', '').count('\n') + 1
        return (f'Datei geschrieben: {inp.get("file_path", "")} ({n} Zeilen)', None)
    if name == 'Edit':
        return (f'Datei geändert: {inp.get("file_path", "")}', None)
    if name == 'Read':
        return (f'Datei gelesen: {inp.get("file_path", "")}', None)
    if name.startswith('mcp__Claude_Browser__'):
        what = name.split('__')[-1]
        if what == 'browser_batch':
            steps = []
            for a in inp.get('actions', []):
                i = a.get('input', {})
                steps.append(i.get('action_summary') or i.get('url') or i.get('action') or a.get('name'))
            return ('Integrierter Browser: ' + ' → '.join(str(s) for s in steps if s), None)
        if what == 'javascript_tool':
            return ('Integrierter Browser: JavaScript zur Prüfung ausgeführt', inp.get('text', ''))
        i = inp
        return (f'Integrierter Browser ({what}): ' + str(i.get('action_summary') or i.get('url') or i.get('action') or i.get('query') or ''), None)
    if name == 'Skill':
        return (f'Fähigkeit geladen: {inp.get("skill")}', None)
    if name == 'TaskStop':
        return ('Hintergrundprozess beendet', None)
    return None


def chronicle(log):
    rows = []
    results = {}
    seen = set()
    for line in log.open(encoding='utf-8'):
        try:
            d = json.loads(line)
        except ValueError:
            continue
        t = d.get('type')
        m = d.get('message') or {}
        stamp = d.get('timestamp')
        if t == 'attachment' and (d.get('attachment') or {}).get('type') == 'queued_command':
            rows.append((stamp, 'user', d['attachment'].get('prompt', '')))
        elif t == 'user':
            c = m.get('content')
            if isinstance(c, str):
                if d.get('isCompactSummary') or c.startswith('This session is being continued'):
                    rows.append((stamp, 'note', 'Der Gesprächskontext wurde an dieser Stelle automatisch '
                                 'zusammengefasst; die Arbeit lief ohne Unterbrechung weiter.'))
                elif not c.startswith('<'):
                    rows.append((stamp, 'user', c))
            elif isinstance(c, list):
                for b in c:
                    if b.get('type') == 'tool_result':
                        results[b.get('tool_use_id')] = (result_text(b.get('content')), b.get('is_error'))
        elif t == 'assistant':
            for b in m.get('content', []):
                if b.get('type') == 'text' and b['text'].strip():
                    key = ('text', b['text'][:200], stamp[:16])
                    if key not in seen:
                        seen.add(key)
                        rows.append((stamp, 'think', b['text'].strip()))
                elif b.get('type') == 'tool_use' and b['id'] not in seen:
                    seen.add(b['id'])
                    rows.append((stamp, 'tool', (b['name'], b.get('input', {}), b['id'])))
    # Nach einer Kontext-Zusammenfassung stehen Zeilen nicht streng chronologisch
    # in der Datei; außerdem können Nutzereingaben doppelt vorkommen.
    rows.sort(key=lambda r: r[0] or '')
    uniq, seen_user = [], set()
    for r in rows:
        if r[1] == 'user':
            k = (r[0][:19], r[2][:200])
            if k in seen_user:
                continue
            seen_user.add(k)
        uniq.append(r)
    return uniq, results


def build():
    log = find_log()
    rows, results = chronicle(log)
    start = ts(rows[0][0]).astimezone(TZ)
    end = ts(rows[-1][0]).astimezone(TZ)
    n_cmd = sum(1 for r in rows if r[1] == 'tool' and r[2][0] in ('Bash', 'PowerShell'))

    # --- Einleitung ---------------------------------------------------------
    h1('Überblick')
    p(f'Dieses Dokument zeichnet die Arbeitssitzung vom {start:%d.%m.%Y} ({start:%H:%M}–{end:%H:%M} Uhr) nach, '
      'in der mit Claude Code (Desktop-App, Modell Claude Opus 5.5) das Spiel „Immunity the last cell 2“ '
      'entstanden ist: von der Prüfung der Werkzeuge über Programmierung, automatische Tests, Browser-Tests '
      'und Exporte bis zu Dokumentation, Video und Präsentation. Der chronologische Teil ist automatisch aus '
      f'dem Sitzungsprotokoll erzeugt ({n_cmd} Shell-Kommandos). Lange Kommandos und Ausgaben sind gekürzt. '
      'Pfade beziehen sich auf C:\\tmp\\immunitycell2.')
    h2('Legende der Zeichensätze')
    user('Eingabe des Nutzers (wörtlich)')
    think('Überlegung bzw. Mitteilung von Claude')
    cmd('Von Claude ausgeführtes Kommando')
    res('Ausgabe des Kommandos (gekürzt)')
    act('Aktion bzw. Ergebnis')
    err('Problem bzw. Fehlermeldung')
    h2('Ergebnis auf einen Blick')
    act('Spielbares 2D-Actionspiel mit 10 Kampfräumen und Bosskampf, fünf Bakterienarten, Block/Parade/'
        'Ausweichrolle mit I-Frames, Evolution mit 15 Mutationen und Immungedächtnis, Titelbild mit Hauptmenü, '
        'Einstellungen (Audio, Touch; Tastatur, Gamepad und Maus frei belegbar), Charakter mit Name und Farbe, '
        'Bestenliste nach Spielzeit.')
    act('Exporte: Web (getestet in Chrome und im integrierten Browser), Windows (gestartet), Android-APK '
        '(vom Nutzer auf dem Handheld Anbernic RG552 gespielt), Linux (gebaut).')
    act('Tests: 41 Skripte fehlerfrei, 105 Kampftests, 26 Eingabetests (auch Controller ≠ 0, Umbelegung, '
        'Nintendo-Layout), Oberflächentest mit reiner Gamepad-Bedienung, Gesamtdurchlauf aller 11 Räume '
        'durch einen Autopiloten.')
    act('Veröffentlicht auf GitHub: theodorthg/immunitylastcell2.')
    act('Browser-Leistung Raum IX: 12 → 57 FPS (VSync-Grenze), Draw Calls 843 → 147. '
        'Tastendrücke: 20 von 20 kurzen Drücken kommen in echtem Chrome an.')
    img(SHOTS / '01_titel.png', 'Abb. 1: Titelbild mit Hauptmenü', 14)
    img(SHOTS / '19_boss.png', 'Abb. 2: Bosskampf gegen Septikor', 14)

    # --- Chronik -------------------------------------------------------------
    chap = 0
    last_text = ''
    for stamp, kind, val in rows:
        hhmmss = stamp[11:19]
        while chap < len(CHAPTERS) and hhmmss >= CHAPTERS[chap][0]:
            _, title, thought = CHAPTERS[chap]
            local = ts(stamp[:11] + CHAPTERS[chap][0] + 'Z').astimezone(TZ)
            h1(f'{chap + 1}  {title}')
            tm(f'ab {local:%H:%M} Uhr')
            think('Kern-Überlegung: ' + thought)
            chap += 1
        if kind == 'user':
            user(clean(val))
        elif kind == 'note':
            note(val)
        elif kind == 'think':
            t = clean(val)
            if t != last_text:
                think(shorten(t, 14, 1400))
                last_text = t
        elif kind == 'tool':
            name, inp, tid = val
            ent = tool_entry(name, inp)
            if ent is None:
                continue
            action, command = ent
            act(clean(action))
            if command:
                cmd(shorten(clean(command), MAX_CMD_LINES))
            out, is_err = results.get(tid, ('', False))
            out = clean(out).strip()
            if name in ('Bash', 'PowerShell') and out:
                out = re.sub(r'\n?Shell cwd was reset to .*', '', out).strip()
                if out:
                    (err if is_err or 'SCRIPT ERROR' in out else res)(shorten(out, MAX_RESULT_LINES, 500))

    # --- Anhang ---------------------------------------------------------------
    h1('Anhang A  Architektur und Abläufe')
    for name, cap in [('architektur', 'Architektur: App-Hülle, Partie, Raum'),
                      ('klassen', 'Vererbung und Komposition'),
                      ('trefferpruefung', 'Trefferprüfung mit Block, Parade und I-Frames'),
                      ('physikschritt', 'Eingabe, Physikschritt und Zeichnen'),
                      ('leistung', 'Browser-Leistung vorher und nachher')]:
        img(DIAG / f'{name}.png', cap, 16)
    h1('Anhang B  Wichtige Dateien')
    cmd('scripts/main.gd               App-Hülle: Titel, Menüs, Spielstart\n'
        'scripts/game/game.gd          eine Partie: Räume, Evolution, Tod, Sieg\n'
        'scripts/game/room.gd          ein Raum: Bewegung, Kollision, Kampf, Wellen\n'
        'scripts/game/actors/          Actor, Player, Enemy + 6 Gegnerarten, PlayerControl\n'
        'scripts/game/combat/          Attack (Daten), Hitbox\n'
        'scripts/core/gfx.gd           gebündeltes Zeichnen (Atlas)\n'
        'tests/                        Runner, Kampf-/Eingabe-/UI-Tests, Autopilot, Aufnahmen\n'
        'tools/                        Setup, Tests, Web-Server, Messung, Diagramme\n'
        'docs/adr/                     14 Architekturentscheidungen\n'
        'docs/technik/                 Leistung, Eingabe, Problem-Logbuch\n'
        'CLAUDE.md, README.md          Auftrag, Befehle, Weiterarbeit zu Hause')
    return start


STYLES = f'''<?xml version="1.0" encoding="UTF-8"?>
<office:document-styles {NS}>
<office:font-face-decls>
 <style:font-face style:name="Liberation Sans" svg:font-family="'Liberation Sans'" style:font-family-generic="swiss"/>
 <style:font-face style:name="Liberation Serif" svg:font-family="'Liberation Serif'" style:font-family-generic="roman"/>
 <style:font-face style:name="Liberation Mono" svg:font-family="'Liberation Mono'" style:font-family-generic="modern" style:font-pitch="fixed"/>
 <style:font-face style:name="DejaVu Sans Condensed" svg:font-family="'DejaVu Sans Condensed'" style:font-family-generic="swiss"/>
</office:font-face-decls>
<office:styles>
 <style:default-style style:family="paragraph">
  <style:paragraph-properties fo:hyphenation-ladder-count="no-limit"/>
  <style:text-properties style:font-name="Liberation Sans" fo:font-size="10.5pt" fo:language="de" fo:country="DE" fo:hyphenate="true"/>
 </style:default-style>
 <style:style style:name="Standard" style:family="paragraph">
  <style:paragraph-properties fo:margin-top="0cm" fo:margin-bottom="0.2cm" fo:line-height="125%"/>
 </style:style>
 <style:style style:name="Titel" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-bottom="0.1cm"/>
  <style:text-properties style:font-name="Liberation Serif" fo:font-size="28pt" fo:font-weight="bold" fo:color="#5c0f16"/>
 </style:style>
 <style:style style:name="Untertitel" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-bottom="0.6cm" fo:border-bottom="0.06cm solid #b3262f" fo:padding-bottom="0.2cm"/>
  <style:text-properties fo:font-size="13pt" fo:color="#7a2a30"/>
 </style:style>
 <style:style style:name="H1" style:family="paragraph" style:parent-style-name="Standard" style:default-outline-level="1">
  <style:paragraph-properties fo:margin-top="0.7cm" fo:margin-bottom="0.15cm" fo:keep-with-next="always" fo:border-bottom="0.03cm solid #c0505a" fo:padding-bottom="0.08cm"/>
  <style:text-properties fo:font-size="17pt" fo:font-weight="bold" fo:color="#7d1420"/>
 </style:style>
 <style:style style:name="H2" style:family="paragraph" style:parent-style-name="Standard" style:default-outline-level="2">
  <style:paragraph-properties fo:margin-top="0.4cm" fo:margin-bottom="0.15cm" fo:keep-with-next="always"/>
  <style:text-properties fo:font-size="12.5pt" fo:font-weight="bold" fo:color="#9a3b20"/>
 </style:style>
 <style:style style:name="Nutzer" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-top="0.15cm" fo:margin-bottom="0.3cm" fo:background-color="#e8f0ff" fo:border-left="0.16cm solid #3b6fd8" fo:border-right="none" fo:border-top="none" fo:border-bottom="none" fo:padding="0.2cm" fo:padding-left="0.3cm"/>
  <style:text-properties style:font-name="Liberation Serif" fo:font-size="11.5pt" fo:font-style="italic" fo:color="#0b3d91"/>
 </style:style>
 <style:style style:name="Ueberlegung" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-left="0.4cm" fo:margin-bottom="0.25cm" fo:background-color="#fff8e1" fo:border-left="0.12cm solid #e0a800" fo:border-right="none" fo:border-top="none" fo:border-bottom="none" fo:padding="0.15cm" fo:padding-left="0.25cm"/>
  <style:text-properties style:font-name="DejaVu Sans Condensed" fo:font-size="9.5pt" fo:font-style="italic" fo:color="#5c5346"/>
 </style:style>
 <style:style style:name="Kommando" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-left="0.4cm" fo:margin-bottom="0.2cm" fo:line-height="112%" fo:background-color="#22191b" fo:border="0.03cm solid #4a3034" fo:padding="0.16cm"/>
  <style:text-properties style:font-name="Liberation Mono" fo:font-size="8pt" fo:color="#c8f7d0" fo:hyphenate="false"/>
 </style:style>
 <style:style style:name="Aktion" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-left="0.4cm" fo:margin-bottom="0.12cm" fo:border-left="0.12cm solid #1e9e4a" fo:border-right="none" fo:border-top="none" fo:border-bottom="none" fo:padding-left="0.25cm"/>
  <style:text-properties fo:font-size="9.5pt" fo:font-weight="600" fo:color="#116b2e"/>
 </style:style>
 <style:style style:name="Ergebnis" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-left="0.8cm" fo:margin-bottom="0.2cm" fo:line-height="112%"/>
  <style:text-properties style:font-name="Liberation Mono" fo:font-size="7.5pt" fo:color="#3d5a45" fo:hyphenate="false"/>
 </style:style>
 <style:style style:name="Problem" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-left="0.4cm" fo:margin-bottom="0.2cm" fo:background-color="#fdecec" fo:border-left="0.12cm solid #c62828" fo:border-right="none" fo:border-top="none" fo:border-bottom="none" fo:padding="0.15cm" fo:padding-left="0.25cm"/>
  <style:text-properties fo:font-size="9.5pt" fo:color="#8e1b1b"/>
 </style:style>
 <style:style style:name="Hinweis" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:text-align="center" fo:margin-top="0.3cm" fo:margin-bottom="0.3cm" fo:border-top="0.02cm dashed #999999" fo:border-bottom="0.02cm dashed #999999" fo:border-left="none" fo:border-right="none" fo:padding="0.1cm"/>
  <style:text-properties fo:font-size="9pt" fo:font-style="italic" fo:color="#777777"/>
 </style:style>
 <style:style style:name="Zeit" style:family="paragraph" style:parent-style-name="Standard">
  <style:text-properties fo:font-size="9pt" fo:color="#888888"/>
 </style:style>
 <style:style style:name="Bild" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:text-align="center" fo:margin-top="0.3cm" fo:margin-bottom="0.05cm" fo:keep-with-next="always"/>
 </style:style>
 <style:style style:name="Bildunterschrift" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:text-align="center" fo:margin-bottom="0.4cm"/>
  <style:text-properties fo:font-size="9pt" fo:font-style="italic" fo:color="#666666"/>
 </style:style>
 <style:style style:name="Fusszeile" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:text-align="center"/>
  <style:text-properties fo:font-size="8.5pt" fo:color="#888888"/>
 </style:style>
 <style:style style:name="Label" style:family="text">
  <style:text-properties style:font-name="Liberation Sans" fo:font-size="8pt" fo:font-style="normal" fo:font-weight="bold" fo:letter-spacing="0.03cm" fo:text-transform="uppercase"/>
 </style:style>
</office:styles>
<office:automatic-styles>
 <style:page-layout style:name="pm1">
  <style:page-layout-properties fo:page-width="21cm" fo:page-height="29.7cm" fo:margin-top="1.8cm" fo:margin-bottom="1.5cm" fo:margin-left="2.2cm" fo:margin-right="2.2cm"/>
  <style:footer-style><style:header-footer-properties fo:min-height="0.6cm" fo:margin-top="0.4cm"/></style:footer-style>
 </style:page-layout>
</office:automatic-styles>
<office:master-styles>
 <style:master-page style:name="Standard" style:page-layout-name="pm1">
  <style:footer><text:p text:style-name="Fusszeile">Immunity the last cell 2 · Sitzungstranskript · Seite <text:page-number text:select-page="current"/></text:p></style:footer>
 </style:master-page>
</office:master-styles>
</office:document-styles>'''

STYLE_OF = {'user': 'Nutzer', 'cmd': 'Kommando', 'think': 'Ueberlegung', 'act': 'Aktion', 'err': 'Problem',
            'p': 'Standard', 'time': 'Zeit', 'res': 'Ergebnis', 'h1': 'H1', 'h2': 'H2', 'note': 'Hinweis'}
LABEL = {'user': 'Nutzer:  ', 'think': 'Claude:  ', 'act': '▶  ', 'err': '⚠  ', 'cmd': '$ ', 'res': '→ '}


def main():
    global E, OUT
    start = build()
    import os
    if os.environ.get('PREVIEW_FROM'):   # nur zur Sichtprüfung: ab Eintrag N beginnen
        E = E[int(os.environ['PREVIEW_FROM']):]
        OUT = Path(os.environ['PREVIEW_OUT'])
    body = ['<text:p text:style-name="Titel">Immunity the last cell 2</text:p>',
            '<text:p text:style-name="Untertitel">Sitzungstranskript · Entwicklung mit Claude Code · '
            f'{start:%d.%m.%Y}</text:p>']
    files = []
    for kind, val in E:
        if kind == 'img':
            path, caption, wcm = val
            if not Path(path).exists():
                continue
            w, h = png_size(path)
            hcm = wcm * h / w
            name = f'Pictures/{Path(path).name}'
            if not any(f[0] == name for f in files):
                files.append((name, str(path), 'image/png'))
            body.append(f'<text:p text:style-name="Bild"><draw:frame draw:style-name="fr1" draw:name="{escape(Path(path).stem)}" '
                        f'text:anchor-type="as-char" svg:width="{wcm:.2f}cm" svg:height="{hcm:.2f}cm" draw:z-index="0">'
                        f'<draw:image xlink:href="{name}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad"/>'
                        '</draw:frame></text:p>')
            body.append(f'<text:p text:style-name="Bildunterschrift">{escape(caption)}</text:p>')
            continue
        style = STYLE_OF[kind]
        if kind in ('h1', 'h2'):
            lvl = 1 if kind == 'h1' else 2
            body.append(f'<text:h text:style-name="{style}" text:outline-level="{lvl}">{escape(val)}</text:h>')
        elif kind in LABEL:
            lab = (f'<text:span text:style-name="Label">{escape(LABEL[kind])}</text:span>'
                   if kind in ('user', 'think') else escape(LABEL[kind]))
            body.append(f'<text:p text:style-name="{style}">{lab}{text_runs(val)}</text:p>')
        else:
            body.append(f'<text:p text:style-name="{style}">{text_runs(val)}</text:p>')
    content = (f'<?xml version="1.0" encoding="UTF-8"?><office:document-content {NS}>'
               '<office:automatic-styles>'
               '<style:style style:name="fr1" style:family="graphic"><style:graphic-properties '
               'style:vertical-pos="top" style:vertical-rel="baseline" fo:border="0.02cm solid #bbbbbb" fo:padding="0cm"/></style:style>'
               '</office:automatic-styles><office:body><office:text>'
               + ''.join(body) + '</office:text></office:body></office:document-content>')
    write_package(OUT, 'application/vnd.oasis.opendocument.text', STYLES, content, files,
                  'Immunity the last cell 2 – Sitzungstranskript')
    print('geschrieben:', OUT, f'({len(E)} Einträge)')


if __name__ == '__main__':
    main()
