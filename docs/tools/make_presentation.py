"""Erzeugt docs/Praesentation.odp (16:9).  Aufruf: python -I docs/tools/make_presentation.py

Vorwiegend Überschriften, Screenshots, Diagramme, ADR-Auszüge und das Spielvideo.
Bilder: docs/media/screens (tests/capture_screens.gd), Diagramme: docs/media/diagrams
(tools/make_diagrams.py), Video: docs/media/spieldurchlauf.mp4 (tests/record_video.gd).
"""
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from odf import NS, escape, png_size, text_runs, write_package  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / 'docs' / 'media' / 'screens'
DIAG = ROOT / 'docs' / 'media' / 'diagrams'
VIDEO = ROOT / 'docs' / 'media' / 'spieldurchlauf.mp4'
OUT = ROOT / 'docs' / 'Praesentation.odp'

PW, PH = 28.0, 15.75
BG = '#140809'
COLORS = {'spiel': '#e8c27a', 'code': '#e0574f', 'adr': '#7fd3e6', 'qual': '#8fd18a', 'tools': '#c9a0e8'}

files = []
pages = []


def add_file(local, mt):
    name = ('Media/' if mt.startswith('video') else 'Pictures/') + Path(local).name
    if not any(f[0] == name for f in files):
        files.append((name, str(local), mt))
    return name


def frame_text(x, y, w, h, paras, gstyle='gNone'):
    """paras: Liste (Absatzstil, [(Textstil, Text), ...])"""
    out = [f'<draw:frame draw:style-name="{gstyle}" svg:x="{x}cm" svg:y="{y}cm" svg:width="{w}cm" svg:height="{h}cm">'
           '<draw:text-box>']
    for ps, runs in paras:
        inner = ''.join(f'<text:span text:style-name="{ts}">{text_runs(t)}</text:span>' for ts, t in runs)
        out.append(f'<text:p text:style-name="{ps}">{inner}</text:p>')
    out.append('</draw:text-box></draw:frame>')
    return ''.join(out)


def image(path, x, y, w, h, fit=True, gstyle='gImg'):
    name = add_file(path, 'image/png')
    if fit:
        iw, ih = png_size(path)
        s = min(w / iw, h / ih)
        nw, nh = iw * s, ih * s
        x, y, w, h = x + (w - nw) / 2, y + (h - nh) / 2, nw, nh
    return (f'<draw:frame draw:style-name="{gstyle}" svg:x="{x:.3f}cm" svg:y="{y:.3f}cm" svg:width="{w:.3f}cm" svg:height="{h:.3f}cm">'
            f'<draw:image xlink:href="{name}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad"/></draw:frame>')


def rect(x, y, w, h, gs):
    return f'<draw:rect draw:style-name="{gs}" svg:x="{x}cm" svg:y="{y}cm" svg:width="{w}cm" svg:height="{h}cm"/>'


def header(section, title):
    k = section[0]
    return (rect(1.0, 0.75, 0.18, 1.55, f'gBar_{k}')
            + frame_text(1.45, 0.45, 24.0, 0.7, [('pLeft', [(f'tKick_{k}', section[1].upper())])])
            + frame_text(1.45, 0.95, 25.5, 1.4, [('pLeft', [('tTitle', title)])])
            + frame_text(19.0, 15.0, 8.5, 0.55, [('pRight', [('tFoot', 'Immunity the last cell 2')])]))


def slide(name, body, dp='dpDark'):
    pages.append(f'<draw:page draw:name="{escape(name)}" draw:style-name="{dp}" draw:master-page-name="Default">{body}</draw:page>')


def image_slide(section, title, path):
    slide(title, header(section, title) + image(path, 1.0, 2.6, 26.0, 12.3))


def two_images(section, title, a, b, cap_a='', cap_b=''):
    body = header(section, title) + image(a, 0.8, 3.0, 12.9, 10.6) + image(b, 14.3, 3.0, 12.9, 10.6)
    for x, c in ((0.8, cap_a), (14.3, cap_b)):
        if c:
            body += frame_text(x, 13.55, 12.9, 0.8, [('pCenter', [('tCaption', c)])])
    slide(title, body)


def cards(items, y=3.3, h=4.6, cols=3, gs='gCard', big='tCardBig', small='tCardSmall'):
    out = ''
    w = (26.0 - (cols - 1) * 0.5) / cols
    for i, (a, b) in enumerate(items):
        cx = 1.0 + (i % cols) * (w + 0.5)
        cy = y + (i // cols) * (h + 0.5)
        out += frame_text(cx, cy, w, h, [('pCenter', [(big, a)]), ('pCenter', [(small, b)])], gstyle=gs)
    return out


SP = ('spiel', 'Das Spiel')
CO = ('code', 'Programmierung')
AD = ('adr', 'Architekturentscheidungen')
QA = ('qual', 'Qualität')
TO = ('tools', 'Werkzeuge & Weiterarbeit')

# 1 Titel ---------------------------------------------------------------------
slide('Titel',
      image(SHOTS / '01_titel.png', 0, 0, PW, PH, fit=False, gstyle='gImgPlain')
      + rect(0, 11.3, PW, 2.6, 'gShade')
      + frame_text(1.5, 11.5, 25, 1.1, [('pLeft', [('tSub', 'Dark Biological Action · Godot 4.8 · entwickelt mit Claude Code')])])
      + frame_text(1.55, 12.75, 25, 0.9, [('pLeft', [('tSmall', 'Browser · Windows · Linux · Android (quer)')])]),
      dp='dpPlain')

# Das Spiel -------------------------------------------------------------------
slide('Auftrag', header(SP, 'Die letzte weiße Blutzelle gegen die Sepsis')
      + cards([('10 + 1', 'Kampfräume + Bosskampf'), ('5', 'Bakterienarten, nacheinander eingeführt'),
               ('15', 'Mutationen + Immungedächtnis'),
               ('0 Schaden', 'beim Blocken – garantiert'), ('I-Frames', 'Rolle durch Gegner hindurch'),
               ('4', 'Plattformen, Maus · Tastatur · Pad · Touch')]))
image_slide(SP, 'Hauptmenü', SHOTS / '02_hauptmenue.png')
image_slide(SP, 'Zelle erschaffen: Name und Farbe', SHOTS / '03_charakter.png')
image_slide(SP, 'Einstellungen: freie Tastenbelegung', SHOTS / '04_einstellungen_tastatur.png')
two_images(SP, 'Gamepad und Maus frei belegbar', SHOTS / '04c_einstellungen_gamepad.png',
           SHOTS / '04d_einstellungen_maus.png', 'Tastenlayout Xbox / Nintendo (A rechts)', 'Jede Maustaste jeder Aktion')
image_slide(SP, 'Raum I – Nahkampf', SHOTS / '07_nahkampf.png')
two_images(SP, 'Block und Parade', SHOTS / '08_block.png', SHOTS / '09_parade.png',
           'Block: 0 Schaden, kostet Ausdauer', 'Parade: Block im letzten Moment')
image_slide(SP, 'Ausweichrolle: durch den Gegner hindurch', SHOTS / '10_ausweichrolle.png')
image_slide(SP, 'Geißel-Speier: Toxin und Antikörper', SHOTS / '11_toxin_antikoerper.png')
two_images(SP, 'Rot heißt: nicht blockbar', SHOTS / '12_koloss_warnung.png', SHOTS / '13_schockwelle_sprung.png',
           'Koloss holt zum Stampfer aus', 'Sprung über die Schockwelle')
image_slide(SP, 'Hitboxen sichtbar gemacht', SHOTS / '14_hitboxen.png')
image_slide(SP, 'Evolution: Zellteilung und Mutation', SHOTS / '16_evolution.png')
two_images(SP, 'Lunge und nekrotisches Gewebe', SHOTS / '17_lunge.png', SHOTS / '18_nekrose.png')
two_images(SP, 'Finale: Septikor', SHOTS / '19_boss.png', SHOTS / '20_boss_angriff.png')
two_images(SP, 'Zelltod und Sieg', SHOTS / '23_zelltod.png', SHOTS / '24_sieg.png')
image_slide(SP, 'Bestenliste nach Spielzeit', SHOTS / '05_bestenliste.png')
image_slide(SP, 'Touch-Steuerung (Android)', SHOTS / '22_touch.png')

# Video
if VIDEO.exists():
    vname = add_file(VIDEO, 'video/mp4')
    poster = add_file(SHOTS / '19_boss.png', 'image/png')
    vw, vh = 21.6, 12.15
    vx, vy = (PW - vw) / 2, 2.6
    slide('Video', header(SP, 'Spieldurchlauf (Video, 86 s)')
          + f'<draw:frame draw:style-name="gImg" svg:x="{vx}cm" svg:y="{vy}cm" svg:width="{vw}cm" svg:height="{vh}cm">'
            f'<draw:plugin xlink:href="{vname}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" '
            'draw:mime-type="application/vnd.sun.star.media">'
            '<draw:param draw:name="Loop" draw:value="false"/>'
            '<draw:param draw:name="MimeType" draw:value="video/mp4"/>'
            '<draw:param draw:name="Mute" draw:value="false"/>'
            '<draw:param draw:name="VolumeDB" draw:value="0"/>'
            '<draw:param draw:name="Zoom" draw:value="fit"/>'
            '</draw:plugin>'
            f'<draw:image xlink:href="{poster}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad"/>'
            '</draw:frame>'
          + frame_text(1.0, 14.95, 17.0, 0.6, [('pLeft', [('tFoot', 'Datei auch einzeln: docs/media/spieldurchlauf.mp4')])]))

# Programmierung --------------------------------------------------------------
image_slide(CO, 'Architektur', DIAG / 'architektur.png')
image_slide(CO, 'Objektorientierung', DIAG / 'klassen.png')
image_slide(CO, 'Zustandsautomat der Spielfigur', DIAG / 'zustaende.png')
image_slide(CO, 'Trefferprüfung', DIAG / 'trefferpruefung.png')
image_slide(CO, 'Eingabe, Physikschritt, Zeichnen', DIAG / 'physikschritt.png')
code = ('Attack.make({\n'
        '  "id": "slam",\n'
        '  "startup": 0.85,   # Vorlauf\n'
        '  "active": 0.1,     # Treffer-\n'
        '  "recovery": 0.85,  #   fenster\n'
        '  "damage": 20.0,\n'
        '  "box": Rect2(6, -44, 96, 44),\n'
        '  "blockable": false,\n'
        '  "parryable": false,\n'
        '  "tag": "slam",\n'
        '})')
slide('Angriffe als Daten', header(CO, 'Angriffe sind Daten, nicht Code')
      + frame_text(1.0, 3.0, 10.4, 10.9, [('pCode', [('tCode', code)])], gstyle='gCode')
      + image(SHOTS / '12_koloss_warnung.png', 11.9, 3.0, 15.1, 10.9))

# ADRs ------------------------------------------------------------------------
adrs = [('0001', 'Godot 4.8 · GL Compatibility'), ('0002', 'Prozedurale Grafik + Sound'),
        ('0003', 'Eigene Hitboxen'), ('0004', 'Kampfregeln'), ('0005', 'App-Hülle / Partie'),
        ('0006', 'Evolution + Gedächtnis'), ('0007', 'PlayerControl'), ('0008', 'ConfigFile'),
        ('0009', 'Werkzeuge außerhalb Git'), ('0010', 'Web ohne Threads'), ('0011', 'Test-Runner'),
        ('0012', 'Physik-Interpolation'), ('0013', 'Batching + Backen'), ('0014', 'Eingabe-Latch')]
grid = ''
for i, (nr, t) in enumerate(adrs):
    cx = 1.0 + (i % 5) * 5.25
    cy = 3.0 + (i // 5) * 3.95
    grid += frame_text(cx, cy, 4.95, 3.6, [('pLeft', [('tAdrNr', f'ADR {nr}')]), ('pLeft', [('tAdrTitle', t)])], gstyle='gCardAdr')
slide('ADR-Übersicht', header(AD, '14 Entscheidungen (docs/adr)') + grid)


def adr_slide(title, a, b):
    body = header(AD, title)
    for k, (nr, ttl, decision, plus) in enumerate((a, b)):
        x = 1.0 + k * 13.25
        paras = [('pLeft', [('tAdrNr', f'ADR {nr}')]), ('pLeft', [('tAdrTitle', ttl)]),
                 ('pGap', [('tAdrHead', 'Entscheidung')])]
        paras += [('pBullet', [('tAdrText', '•  ' + d)]) for d in decision]
        paras += [('pGap', [('tAdrHead', 'Konsequenz')])]
        paras += [('pBullet', [('tAdrPlus', q)]) for q in plus]
        body += frame_text(x, 3.2, 12.75, 8.2, paras, gstyle='gCardAdr')
    slide(title, body)


adr_slide('Auszüge: Treffer und Kampfregeln',
          ('0003', 'Eigene AABB-Physik und Hitboxen',
           ['Feste Reihenfolge je Schritt: bewegen → trennen → Kampf', 'Hitbox merkt sich Ziele: 1 Treffer pro Schwung'],
           ['+ deterministisch, headless testbar', '+ Sprung über und Rolle durch Gegner']),
          ('0004', 'Block, Parade, Ausweichen',
           ['I-Frames vor Block vor Treffer', 'Parade in den ersten 0,2 s', 'Deckungsbruch: 0 Schaden + 0,7 s Schonfrist'],
           ['+ „Kein Schaden beim Blocken“ gilt ausnahmslos', '+ jeder Gegnerangriff automatisch geprüft']))
adr_slide('Auszüge: Flüssig und ohne verschluckte Tasten',
          ('0013', 'Batching über Atlas, Ebenen backen',
           ['Gfx.disc / line / glow: Quads aus einer Textur', 'Statische Hintergründe einmal rendern'],
           ['+ Browser Raum IX: 12 → 57 FPS', '+ Draw Calls 843 → 147']),
          ('0014', 'Eingabe-Latch',
           ['Jeder Druck wird mit Zeitstempel gemerkt', 'genau einmal verbraucht, verfällt nach 300 ms'],
           ['+ kein Verlust bei Hitstop oder < 60 FPS', '+ 20 / 20 Drücke in echtem Chrome']))

# Qualität --------------------------------------------------------------------
slide('Tests', header(QA, 'Automatische Tests')
      + cards([('41', 'Skripte fehlerfrei geparst'), ('105', 'Kampftests: Block, Parade, Rolle je Angriff'),
               ('26', 'Eingabetests mit echten Ereignissen'), ('36', 'Oberflächen-Prüfungen, auch nur per Gamepad'),
               ('11 / 11', 'Räume: Autopilot spielt bis zum Sieg'), ('20 / 20', 'Tastendrücke in echtem Chrome')],
              gs='gCardQ', big='tStatBig', small='tCardSmall'))
image_slide(QA, 'Leistung im Browser', DIAG / 'leistung.png')
slide('Praxistest Handheld', header(QA, 'Praxistest: Android-Handheld Anbernic RG552')
      + cards([('Gerät ≠ 0', 'Tasten galten nur für Controller 0 → jetzt alle (device = -1)'),
               ('A nur einmal', 'Menü ohne Gamepad-Bestätigung → A / B ergänzt, Start / Select = Pause'),
               ('A ↔ B', 'Handheld trägt A rechts → Tastenlayout Xbox / Nintendo'),
               ('Touch-Wahl', 'per Gamepad kaum erreichbar → LB / RB wechseln Reiter')],
              y=3.1, cols=2, h=3.3, gs='gCardQ', big='tCardBig', small='tCardSmall')
      + frame_text(1.0, 10.9, 26.0, 2.0, [('pCenter', [('tCardSmall',
          'Jeder Fund bekam zuerst einen Test, der den Fehler nachstellt, dann die Korrektur. '
          'Neue APK per Dateiübertragung aufs Gerät, vom Nutzer bestätigt.')])]))

# Werkzeuge -------------------------------------------------------------------
slide('Plattformen', header(TO, 'Ein Projekt, vier Plattformen')
      + cards([('Web', 'WebGL 2, ohne Threads\nläuft auf jedem Webspace'), ('Windows', 'Tastatur + Maus, Gamepad\n106 MB, gestartet'),
               ('Linux', 'x86_64, 78 MB\ngebaut'), ('Android', 'Querformat, Touch / D-Pad\nAPK 57 MB, auf RG552 gespielt')],
              cols=4, h=6.0, gs='gCardT', big='tCardBig', small='tCardSmall'))
cmds = ('git clone https://github.com/theodorthg/immunitylastcell2.git\n'
        'cd immunitylastcell2\n'
        'powershell -File tools\\setup.ps1     # Godot 4.8 + Templates\n'
        'tools\\godot\\Godot_v4.8-stable_win64.exe --path . -e\n'
        'tools/run_tests.sh                   # alle Tests')
slide('Weiterarbeit', header(TO, 'Weiterarbeit zu Hause')
      + frame_text(1.0, 3.2, 26.0, 5.2, [('pCode', [('tCode', cmds)])], gstyle='gCode')
      + cards([('README.md', 'Schnellstart, Steuerung'), ('CLAUDE.md', 'Auftrag + Konventionen'),
               ('docs/', 'ADRs, Technik, Problem-Logbuch')], y=9.2, h=4.4, gs='gCardT'))

# ---------------------------------------------------------------------------
# Stile
# ---------------------------------------------------------------------------
STYLES = f'''<?xml version="1.0" encoding="UTF-8"?>
<office:document-styles {NS}>
<office:font-face-decls>
 <style:font-face style:name="Liberation Sans" svg:font-family="'Liberation Sans'" style:font-family-generic="swiss"/>
 <style:font-face style:name="Liberation Serif" svg:font-family="'Liberation Serif'" style:font-family-generic="roman"/>
 <style:font-face style:name="Liberation Mono" svg:font-family="'Liberation Mono'" style:font-family-generic="modern" style:font-pitch="fixed"/>
</office:font-face-decls>
<office:styles>
 <style:default-style style:family="graphic">
  <style:graphic-properties draw:stroke="none" draw:fill="none"/>
  <style:paragraph-properties fo:text-align="start"/>
  <style:text-properties style:font-name="Liberation Sans" fo:font-size="18pt" fo:color="#ffffff" fo:language="de" fo:country="DE"/>
 </style:default-style>
</office:styles>
<office:automatic-styles>
 <style:page-layout style:name="PM1">
  <style:page-layout-properties fo:margin-top="0cm" fo:margin-bottom="0cm" fo:margin-left="0cm" fo:margin-right="0cm" fo:page-width="{PW}cm" fo:page-height="{PH}cm" style:print-orientation="landscape"/>
 </style:page-layout>
 <style:style style:name="dpMaster" style:family="drawing-page">
  <style:drawing-page-properties draw:background-size="full" draw:fill="solid" draw:fill-color="{BG}"/>
 </style:style>
</office:automatic-styles>
<office:master-styles>
 <style:master-page style:name="Default" style:page-layout-name="PM1" draw:style-name="dpMaster"/>
</office:master-styles>
</office:document-styles>'''


def gstyle(name, props):
    return f'<style:style style:name="{name}" style:family="graphic"><style:graphic-properties {props}/></style:style>'


def tstyle(name, size, color, bold=False, font='Liberation Sans', italic=False):
    generic = 'modern" style:font-pitch="fixed' if 'Mono' in font else ('roman' if 'Serif' in font else 'swiss')
    return (f'<style:style style:name="{name}" style:family="text"><style:text-properties fo:font-family="\'{font}\'" '
            f'style:font-family-generic="{generic}" '
            f'fo:font-size="{size}pt" fo:color="{color}"' + (' fo:font-weight="bold"' if bold else '')
            + (' fo:font-style="italic"' if italic else '') + '/></style:style>')


def pstyle(name, align='start', extra=''):
    return f'<style:style style:name="{name}" style:family="paragraph"><style:paragraph-properties fo:text-align="{align}" {extra}/></style:style>'


def card_style(name, color, valign='middle'):
    return gstyle(name, f'draw:stroke="solid" svg:stroke-color="{color}" svg:stroke-width="0.04cm" draw:fill="solid" '
                        f'draw:fill-color="#2a1215" draw:textarea-vertical-align="{valign}" fo:padding="0.4cm" draw:auto-grow-height="false"')


TRANS = 'presentation:transition-speed="medium" smil:type="fade" smil:subtype="crossfade"'
auto = [
    f'<style:style style:name="dpDark" style:family="drawing-page"><style:drawing-page-properties draw:background-size="full" draw:fill="solid" draw:fill-color="{BG}" {TRANS}/></style:style>',
    f'<style:style style:name="dpPlain" style:family="drawing-page"><style:drawing-page-properties draw:background-size="full" draw:fill="solid" draw:fill-color="#000000" {TRANS}/></style:style>',
    gstyle('gNone', 'draw:stroke="none" draw:fill="none" draw:textarea-vertical-align="top" fo:padding="0cm" draw:auto-grow-height="false"'),
    gstyle('gImg', 'draw:stroke="solid" svg:stroke-color="#5a2a30" svg:stroke-width="0.03cm" draw:fill="none" draw:shadow="visible" draw:shadow-color="#000000" draw:shadow-opacity="60%" draw:shadow-offset-x="0.15cm" draw:shadow-offset-y="0.15cm"'),
    gstyle('gImgPlain', 'draw:stroke="none" draw:fill="none"'),
    gstyle('gShade', 'draw:stroke="none" draw:fill="solid" draw:fill-color="#0a0304" draw:opacity="70%"'),
    gstyle('gCode', 'draw:stroke="solid" svg:stroke-color="#5a2a30" svg:stroke-width="0.03cm" draw:fill="solid" draw:fill-color="#1f0f11" draw:textarea-vertical-align="top" fo:padding="0.45cm" draw:auto-grow-height="false"'),
    card_style('gCard', COLORS['spiel']),
    card_style('gCardAdr', COLORS['adr'], 'top'),
    card_style('gCardQ', COLORS['qual']),
    card_style('gCardT', COLORS['tools']),
    pstyle('pLeft'), pstyle('pRight', 'end'), pstyle('pCenter', 'center'),
    pstyle('pCode', 'start', 'fo:line-height="120%"'),
    pstyle('pGap', 'start', 'fo:margin-top="0.45cm" fo:margin-bottom="0.1cm"'),
    pstyle('pBullet', 'start', 'fo:margin-bottom="0.12cm" fo:margin-left="0.2cm"'),
    tstyle('tTitle', 30, '#f2e8e2', True, 'Liberation Serif'),
    tstyle('tSub', 22, '#e8c27a'),
    tstyle('tSmall', 15, '#d9c3bd'),
    tstyle('tFoot', 10, '#8a6a66'),
    tstyle('tCaption', 14, '#d9c3bd', italic=True),
    tstyle('tCode', 15, '#c8f7d0', font='Liberation Mono'),
    tstyle('tCardBig', 30, '#f2e8e2', True, 'Liberation Serif'),
    tstyle('tStatBig', 40, '#8fd18a', True),
    tstyle('tCardSmall', 15, '#d9c3bd'),
    tstyle('tAdrNr', 13, COLORS['adr'], True),
    tstyle('tAdrTitle', 17, '#f2e8e2', True),
    tstyle('tAdrHead', 12, '#b9a39d', True),
    tstyle('tAdrText', 15, '#f2e8e2'),
    tstyle('tAdrPlus', 15, '#8fd18a'),
]
for key, col in COLORS.items():
    auto.append(tstyle(f'tKick_{key}', 13, col, True))
    auto.append(gstyle(f'gBar_{key}', f'draw:stroke="none" draw:fill="solid" draw:fill-color="{col}"'))

if os.environ.get('PREVIEW_SLIDE'):  # nur zur Sichtprüfung: eine einzelne Folie
    pages = [pages[int(os.environ['PREVIEW_SLIDE']) - 1]]
    OUT = Path(os.environ['PREVIEW_OUT'])

CONTENT = (f'<?xml version="1.0" encoding="UTF-8"?><office:document-content {NS}>'
           '<office:automatic-styles>' + ''.join(auto) + '</office:automatic-styles>'
           '<office:body><office:presentation>' + ''.join(pages) + '</office:presentation></office:body></office:document-content>')

write_package(OUT, 'application/vnd.oasis.opendocument.presentation', STYLES, CONTENT, files,
              'Immunity the last cell 2 – Präsentation')
print('geschrieben:', OUT, f'({len(pages)} Folien)')
