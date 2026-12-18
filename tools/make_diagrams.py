"""Erzeugt die Diagramme für Doku und Präsentation als SVG (und per Chrome als PNG).

    python tools/make_diagrams.py            # SVG + PNG nach docs/media/diagrams/
    python tools/make_diagrams.py --svg-only

Nur Python-Standardbibliothek. Für PNG wird Chrome oder Edge headless benutzt.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'docs' / 'media' / 'diagrams'
W, H = 1600, 900

BG = '#1a0c0e'
BOX = '#2b1316'
BOX2 = '#3a1a1e'
LINE = '#8a3a40'
TEXT = '#f2e8e2'
DIM = '#b9a39d'
GOLD = '#e8c27a'
RED = '#e0574f'
CYAN = '#7fd3e6'
GREEN = '#8fd18a'
FONT = "'Segoe UI', 'DejaVu Sans', Arial, sans-serif"


class Svg:
    def __init__(self, title):
        self.parts = []
        self.title = title

    def add(self, s):
        self.parts.append(s)

    def text(self, x, y, s, size=20, color=TEXT, anchor='middle', weight='normal', italic=False):
        st = ' font-style="italic"' if italic else ''
        self.add(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" text-anchor="{anchor}" '
                 f'font-weight="{weight}"{st}>{escape(s)}</text>')

    def box(self, x, y, w, h, title, lines=(), fill=BOX, stroke=LINE, tcolor=GOLD, size=21, lsize=16, rx=10):
        self.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="2"/>')
        ty = y + 30 if lines else y + h / 2 + size * 0.35
        self.text(x + w / 2, ty, title, size, tcolor, weight='bold')
        for i, ln in enumerate(lines):
            self.text(x + w / 2, y + 30 + 24 + i * (lsize + 6), ln, lsize, DIM)
        return (x, y, w, h)

    def arrow(self, x1, y1, x2, y2, label='', color=DIM, dash=False, head='arr', lx=None, ly=None, lsize=15):
        d = ' stroke-dasharray="7 6"' if dash else ''
        self.add(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="2.2"{d} '
                 f'marker-end="url(#{head})"/>')
        if label:
            self.text(lx if lx is not None else (x1 + x2) / 2, ly if ly is not None else (y1 + y2) / 2 - 8,
                      label, lsize, color)

    def path(self, d, color=DIM, label='', lx=0, ly=0, dash=False, head='arr', lsize=15):
        dd = ' stroke-dasharray="7 6"' if dash else ''
        self.add(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="2.2"{dd} marker-end="url(#{head})"/>')
        if label:
            self.text(lx, ly, label, lsize, color)

    def render(self):
        defs = (
            '<defs>'
            f'<marker id="arr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="9" markerHeight="9" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{DIM}"/></marker>'
            f'<marker id="tri" viewBox="0 0 12 12" refX="11" refY="6" markerWidth="16" markerHeight="16" orient="auto"><path d="M0,0 L12,6 L0,12 z" fill="{BG}" stroke="{TEXT}" stroke-width="1.3"/></marker>'
            f'<marker id="gold" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="9" markerHeight="9" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{GOLD}"/></marker>'
            f'<marker id="red" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="9" markerHeight="9" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{RED}"/></marker>'
            f'<marker id="green" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="9" markerHeight="9" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{GREEN}"/></marker>'
            '</defs>')
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
                f'font-family="{FONT}">{defs}<rect width="{W}" height="{H}" fill="{BG}"/>'
                + ''.join(self.parts) + '</svg>')


# ---------------------------------------------------------------------------
def architektur():
    s = Svg('Architektur')
    s.text(800, 60, 'Architektur: App-Hülle, Partie, Raum', 34, TEXT, weight='bold')
    # Autoloads
    s.add(f'<rect x="40" y="100" width="1520" height="96" rx="12" fill="none" stroke="{LINE}" stroke-dasharray="6 6"/>')
    s.text(60, 128, 'Autoloads (global)', 16, DIM, anchor='start', italic=True)
    s.box(300, 118, 300, 64, 'Settings', ['Tasten, Audio, Optionen'], lsize=14)
    s.box(650, 118, 300, 64, 'SaveData', ['Spielstand, Bestenliste'], lsize=14)
    s.box(1000, 118, 300, 64, 'Audio', ['Sounds, Musik'], lsize=14)
    # Main
    s.box(80, 250, 330, 110, 'Main (App-Hülle)', ['Titel, Menüs, Spielstart'], fill=BOX2)
    s.box(80, 420, 330, 250, 'UiScreen-Bildschirme', ['Hauptmenü', 'Zelle erschaffen', 'Einstellungen', 'Bestenliste', 'IntroArt (Titelbild)', 'PerfOverlay'])
    s.arrow(245, 360, 245, 418, 'zeigt')
    # Game
    s.box(560, 250, 380, 110, 'Game (eine Partie)', ['RunState, Evolution, Tod, Pause, Sieg'], fill=BOX2)
    s.arrow(410, 305, 558, 305, 'erzeugt')
    s.arrow(558, 330, 410, 330, 'Signale: quit, leaderboard', lx=484, ly=378, lsize=13)
    s.box(560, 420, 380, 200, 'Overlays & HUD', ['Hud, TouchControls', 'PauseMenu, EvolutionScreen', 'DeathScreen, VictoryScreen'])
    s.arrow(750, 360, 750, 418)
    # Room
    s.box(1090, 250, 430, 110, 'Room (ein Raum)', ['aus RoomData aufgebaut, step() 60 Hz'], fill=BOX2)
    s.arrow(940, 290, 1088, 290, 'baut')
    s.arrow(1088, 330, 940, 330, 'Signale: exited, player_died, boss_defeated', lx=1015, ly=395, lsize=13)
    s.box(1090, 420, 205, 90, 'Player', ['PlayerControl'], lsize=15)
    s.box(1315, 420, 205, 90, 'Enemy ×n', ['5 Arten + Boss'], lsize=15)
    s.box(1090, 530, 205, 90, 'Projectile', ['Toxin, Welle …'], lsize=15)
    s.box(1315, 530, 205, 90, 'Effects', ['Partikel, Orbs'], lsize=15)
    s.box(1090, 640, 205, 90, 'Terrain', ['statisch + Live'], lsize=15)
    s.box(1315, 640, 205, 90, 'RoomBackground', ['gebackene Ebenen'], lsize=15)
    s.arrow(1305, 360, 1305, 418)
    # Kern
    s.add(f'<rect x="40" y="770" width="1520" height="96" rx="12" fill="none" stroke="{LINE}" stroke-dasharray="6 6"/>')
    s.text(60, 798, 'Kern / Daten (RefCounted)', 16, DIM, anchor='start', italic=True)
    for i, (n, d) in enumerate([('Gfx', 'gebündeltes Zeichnen'), ('Rig', 'Gelenk-Animation'), ('Attack', 'Angriffsdaten'),
                                ('Hitbox', 'Trefferfläche'), ('RunState', 'Laufzustand'), ('Evolution', 'Mutationen')]):
        s.box(260 + i * 210, 786, 190, 64, n, [d], lsize=13, size=19)
    return s


def klassen():
    s = Svg('Klassen')
    s.text(800, 60, 'Objektorientierung: Vererbung und Komposition', 34, TEXT, weight='bold')
    # Actor-Hierarchie
    s.box(90, 110, 260, 60, 'Node2D', fill=BG, tcolor=DIM)
    s.box(70, 230, 300, 150, 'Actor', ['pos, vel, hp, facing', 'step(), receive_hit()', '_try_block() / Hook', '_damage_taken_mul()'], fill=BOX2)
    s.arrow(220, 228, 220, 172, head='tri', color=TEXT)
    s.box(20, 470, 220, 140, 'Player', ['Kombo, Block, Parade', 'Rolle (I-Frames)', 'Fähigkeiten'])
    s.box(270, 470, 220, 140, 'Enemy', ['KI, Attack-Liste', 'Elite, Gedächtnis', 'make(kind)'])
    s.path('M130,468 L130,420 L220,420 L220,382', TEXT, head='tri')
    s.path('M380,468 L380,420 L220,420', TEXT, head='')
    names = ['Coccus', 'Bacillus', 'Spirillum', 'Flagellate', 'Brute', 'Boss']
    for i, n in enumerate(names):
        x = 40 + i * 120 if i < 3 else 40 + i * 120
        s.box(x + (0 if i < 6 else 0), 690, 108, 50, n, size=16, fill=BOX)
        s.path(f'M{x + 54},688 L{x + 54},660 L380,660', TEXT, head='')
    s.path('M380,660 L380,612', TEXT, head='tri')
    # Komposition
    s.box(800, 140, 300, 120, 'PlayerControl', ['move_x, *_pressed', 'feed() / poll() / Latch'])
    s.arrow(240, 520, 798, 220, 'liest Eingaben über', lx=690, ly=250)
    s.box(800, 330, 300, 130, 'Attack', ['startup / active / recovery', 'box, blockable, parryable', 'damage, lunge, hitstop'])
    s.box(800, 520, 300, 110, 'Hitbox', ['rect + Menge getroffener', 'Ziele (1 Treffer/Schwung)'])
    s.arrow(370, 330, 798, 395, 'hat 1..n', lx=730, ly=372)
    s.arrow(950, 460, 950, 518, 'erzeugt in aktiver Phase', lx=1080, ly=495, lsize=14)
    s.box(1200, 330, 340, 130, 'Room', ['bewegt, trennt Körper,', 'löst Kampf auf', '(Hitbox ∩ Hurtbox)'], fill=BOX2)
    s.arrow(1100, 575, 1270, 462, 'prüft', lx=1210, ly=540)
    # UI
    s.box(1200, 110, 160, 56, 'Control', fill=BG, tcolor=DIM, size=18)
    s.box(1200, 200, 340, 70, 'UiScreen', ['Fokus, D-Pad, Zurück (ui_cancel)'], fill=BOX2, lsize=14)
    s.arrow(1280, 198, 1280, 168, head='tri', color=TEXT)
    ui = ['MainMenu', 'SettingsScreen', 'LeaderboardScreen', 'CharacterScreen', 'PauseMenu', 'EvolutionScreen', 'DeathScreen', 'VictoryScreen']
    for i, n in enumerate(ui):
        col, row = i % 2, i // 2
        x, y = 1180 + col * 200, 560 + row * 72
        s.box(x, y, 185, 52, n, size=15)
    for col in range(2):
        cx = 1180 + col * 200 + 92
        s.path(f'M{cx},558 L{cx},540', TEXT, head='')
    s.path('M1272,540 L1472,540', TEXT, head='')
    s.path('M1560,235 L1580,235 L1580,520 L1472,520 L1472,540', TEXT, head='')
    s.path('M1580,300 L1580,236 L1542,236', TEXT, head='tri')
    s.text(1430, 512, 'erben von UiScreen', 14, DIM)
    s.text(800, 860, 'Leere Dreiecke = Vererbung · Pfeile = Benutzung / Komposition', 17, DIM, italic=True)
    return s


def trefferpruefung():
    s = Svg('Trefferprüfung')
    s.text(800, 60, 'Trefferprüfung: Actor.receive_hit(hitbox)', 34, TEXT, weight='bold')
    s.box(640, 95, 320, 60, 'Hitbox ∩ Hurtbox', fill=BOX2)

    def q(y, t):
        return s.box(590, y, 420, 64, t, fill=BOX, tcolor=TEXT, size=20)

    def res(x, y, t, sub, c):
        s.box(x, y, 330, 70, t, [sub], tcolor=c, lsize=15)

    q(190, 'Unverwundbar? (Rolle 0,32 s)')
    s.arrow(800, 155, 800, 188)
    s.arrow(1010, 222, 1158, 222, 'ja', color=GREEN, head='green')
    res(1160, 187, 'AUSGEWICHEN', 'kein Schaden', GREEN)
    q(300, 'Schonfrist? (nach Deckungsbruch)')
    s.arrow(800, 254, 800, 298, 'nein', lx=830)
    s.arrow(1010, 332, 1158, 332, 'ja', color=GREEN, head='green')
    res(1160, 297, 'IMMUN', 'kein Schaden', GREEN)
    q(410, 'Block gehalten, von vorn, blockbar?')
    s.arrow(800, 364, 800, 408, 'nein', lx=830)
    q(530, 'Block jünger als 0,2 s?')
    s.arrow(800, 474, 800, 528, 'ja', color=GREEN, lx=825)
    s.arrow(1010, 562, 1158, 562, 'ja', color=GOLD, head='gold')
    res(1160, 527, 'PARADE', 'Gegner taumelt, Geschoss zurück', GOLD)
    q(650, 'Ausdauer reicht?')
    s.arrow(800, 594, 800, 648, 'nein', lx=830)
    s.arrow(1010, 682, 1158, 682, 'ja', color=GREEN, head='green')
    res(1160, 647, 'GEBLOCKT', '0 Schaden, Ausdauer sinkt', GREEN)
    s.arrow(800, 714, 800, 768, 'nein', lx=830)
    res(635, 770, 'DECKUNGSBRUCH', '0 Schaden, Taumeln, 0,7 s Schonfrist', GOLD)
    s.path('M590,442 L380,442 L380,520', RED, label='nein (z. B. rot markiert,', lx=470, ly=432, head='red')
    s.text(470, 470, 'von hinten, kein Block)', 15, RED)
    res(215, 522, 'TREFFER', 'Schaden × Mutation × Gedächtnis', RED)
    s.text(380, 640, 'Garantie: Blocken lässt', 18, TEXT, weight='bold')
    s.text(380, 666, 'nie Schaden durch.', 18, TEXT, weight='bold')
    s.text(380, 700, '105 automatische Kampftests', 16, DIM)
    s.text(380, 724, 'prüfen jeden Gegnerangriff', 16, DIM)
    return s


def zustaende():
    s = Svg('Zustände')
    s.text(800, 60, 'Zustandsautomat der Spielfigur', 34, TEXT, weight='bold')
    pos = {
        'free': (650, 360, 300, 120),
        'attack': (180, 170, 280, 110),
        'dodge': (1140, 170, 280, 110),
        'heal': (180, 560, 280, 100),
        'hurt': (650, 640, 300, 100),
        'stagger': (1140, 560, 280, 100),
    }
    sub = {
        'free': ['laufen, springen, blocken', 'Doppelsprung (Geißel)'],
        'attack': ['Kombo 1 → 2 → 3', 'Vorlauf · aktiv · Erholung'],
        'dodge': ['0,4 s, I-Frames 0,32 s', 'durch Gegner hindurch'],
        'heal': ['Zellreparatur', 'Ladungen pro Raum'],
        'hurt': ['kurzer Rückstoß'],
        'stagger': ['Deckungsbruch', 'Schonfrist 0,7 s'],
    }
    for k, (x, y, w, h) in pos.items():
        s.box(x, y, w, h, k, sub[k], fill=BOX2 if k == 'free' else BOX, size=24)
    s.arrow(650, 380, 462, 260, 'Angriff', lx=540, ly=300)
    s.arrow(400, 282, 660, 420, 'Ende / Abbruch', lx=470, ly=360)
    s.arrow(950, 380, 1138, 260, 'Rolle', lx=1060, ly=300)
    s.arrow(1200, 282, 940, 420, 'Ende oder Sprung nach I-Frames', lx=1100, ly=375, lsize=14)
    s.arrow(650, 450, 462, 590, 'Heilen', lx=520, ly=500)
    s.arrow(400, 558, 660, 470, '', )
    s.arrow(800, 482, 800, 638, 'Treffer', lx=840, ly=560)
    s.path('M760,638 L760,484', DIM)
    s.arrow(950, 450, 1138, 590, 'Deckung bricht', lx=1110, ly=495)
    s.arrow(1200, 558, 940, 470)
    s.box(650, 780, 300, 70, 'dead', ['Zelltod → Raum neu'], tcolor=RED, size=22, lsize=15)
    s.text(1000, 820, '← aus jedem Zustand bei LP 0', 16, DIM, anchor='start')
    s.text(800, 140, 'Eingaben kommen nur über PlayerControl (Mensch, Test oder Autopilot)', 17, DIM, italic=True)
    return s


def physikschritt():
    s = Svg('Physikschritt')
    s.text(800, 60, 'Ein Bild: Eingabe → fester Physikschritt (60 Hz) → Interpolation', 32, TEXT, weight='bold')
    s.box(50, 120, 330, 150, 'Eingabe-Ereignis', ['Taste / Maus / Pad / Touch', 'Game._input()', '→ PlayerControl.feed()'], fill=BOX2)
    s.box(50, 320, 330, 150, 'Latch', ['Druck mit Zeitstempel merken', 'verbrauchen genau 1×', 'verfällt nach 300 ms'], tcolor=CYAN)
    s.arrow(215, 270, 215, 318)
    s.box(50, 520, 330, 120, 'poll()', ['vor jedem Schritt:', 'move_x, *_pressed setzen'])
    s.arrow(215, 470, 215, 518)
    steps = [('Hitstop?', 'nur Kamera, Eingaben bleiben gelatcht'), ('Akteure bewegen', 'Player, Enemies, Projektile'),
             ('Körper trennen', 'nur am Boden, nicht beim Rollen'), ('Kampf auflösen', 'Hitbox ∩ Hurtbox → receive_hit'),
             ('Orbs einsammeln', 'Biomasse: LP + ATP'), ('Wellen & Tor', 'nächste Welle, Ausgang'), ('Kamera', 'folgt im Physiktakt')]
    x0, y0 = 520, 120
    s.text(x0 + 220, y0 - 14, 'Room.step(1/60 s)', 20, GOLD, weight='bold')
    for i, (t, d) in enumerate(steps):
        y = y0 + i * 92
        s.box(x0, y, 440, 74, f'{i + 1}. {t}', [d], tcolor=TEXT, size=19, lsize=14)
        if i:
            s.arrow(x0 + 220, y - 18, x0 + 220, y - 2)
    s.arrow(380, 580, 518, 200, '', )
    s.box(1100, 300, 440, 150, 'Physik-Interpolation', ['Darstellung zwischen zwei Schritten', 'glatt bei 75/120/144 Hz', 'und schwankender Browser-Rate'], tcolor=CYAN)
    s.arrow(962, 520, 1098, 400)
    s.box(1100, 520, 440, 150, 'Zeichnen', ['Gfx.disc / line / glow → 1 Atlas', 'Hintergründe gebacken', 'Raum IX: 147 Draw Calls'], tcolor=CYAN)
    s.arrow(1320, 452, 1320, 518)
    return s


def leistung():
    """Zwei getrennte Balkendiagramme (unterschiedliche Größen → kein Doppel-Achsen-Diagramm)."""
    s = Svg('Leistung')
    BEFORE, AFTER = '#338ced', '#e76624'      # validiert: dataviz-Validator, dunkle Fläche
    s.text(800, 60, 'Browser-Leistung vorher / nachher (Chrome, Intel UHD 730)', 32, TEXT, weight='bold')
    # Legende
    for i, (c, n) in enumerate([(BEFORE, 'vorher'), (AFTER, 'nachher (Batching + Backen)')]):
        x = 560 + i * 200
        s.add(f'<rect x="{x}" y="92" width="18" height="18" rx="4" fill="{c}"/>')
        s.text(x + 28, 107, n, 17, TEXT, anchor='start')

    def chart(x0, title, unit, data, vmax, ticks):
        top, base, ph = 190, 780, 590
        s.text(x0 + 300, 165, title, 22, TEXT, weight='bold')
        for t in ticks:
            y = base - ph * t / vmax
            s.add(f'<line x1="{x0}" y1="{y}" x2="{x0 + 600}" y2="{y}" stroke="#3b2427" stroke-width="1"/>')
            s.text(x0 - 10, y + 5, str(t), 14, DIM, anchor='end')
        s.add(f'<line x1="{x0}" y1="{base}" x2="{x0 + 600}" y2="{base}" stroke="{DIM}" stroke-width="1.5"/>')
        gw = 600 / len(data)
        for gi, (label, vals) in enumerate(data):
            gx = x0 + gi * gw + gw / 2
            bw = 64
            for bi, (v, c) in enumerate(zip(vals, (BEFORE, AFTER))):
                if v is None:
                    continue
                bx = gx - bw - 1 + bi * (bw + 2)
                h = ph * v / vmax
                y = base - h
                # Datenende abgerundet, an der Basis gerade
                s.add(f'<path d="M{bx},{base} L{bx},{y + 4} Q{bx},{y} {bx + 4},{y} L{bx + bw - 4},{y} '
                      f'Q{bx + bw},{y} {bx + bw},{y + 4} L{bx + bw},{base} z" fill="{c}"/>')
                s.text(bx + bw / 2, y - 10, f'{v}', 18, TEXT, weight='bold')
            s.text(gx, base + 30, label, 17, TEXT)
        s.text(x0 + 300, base + 62, unit, 15, DIM, italic=True)

    chart(120, 'Bilder pro Sekunde (höher = besser)', 'FPS, 60 = VSync-Grenze',
          [('Raum I', (28, 57)), ('Raum IX', (12, 57))], 60, [0, 15, 30, 45, 60])
    chart(900, 'Draw Calls pro Bild (niedriger = besser)', 'Raum IX, gleiche Szene',
          [('Raum IX', (843, 147))], 900, [0, 300, 600, 900])
    return s


DIAGRAMS = {
    'architektur': architektur,
    'klassen': klassen,
    'trefferpruefung': trefferpruefung,
    'zustaende': zustaende,
    'physikschritt': physikschritt,
    'leistung': leistung,
}


def find_browser():
    for p in [r'C:\Program Files\Google\Chrome\Application\chrome.exe',
              r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
              shutil.which('google-chrome') or '', shutil.which('chromium') or '']:
        if p and os.path.exists(p):
            return p
    return None


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    browser = None if '--svg-only' in sys.argv else find_browser()
    for name, fn in DIAGRAMS.items():
        svg = OUT / f'{name}.svg'
        svg.write_text(fn().render(), encoding='utf-8')
        if browser:
            png = OUT / f'{name}.png'
            subprocess.run([browser, '--headless=new', '--disable-gpu', '--hide-scrollbars',
                            f'--window-size={W},{H}', f'--screenshot={png}', svg.as_uri()],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print('Diagramm', name)


if __name__ == '__main__':
    main()
