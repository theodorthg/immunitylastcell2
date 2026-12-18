# Leistung und flüssige Darstellung

Stand: 18.12.2026 · Godot 4.8 · Renderer „GL Compatibility“ (Desktop: OpenGL 3.3, Web: WebGL 2)

Messgerät: Intel Core i5‑13400 mit **Intel UHD Graphics 730** (Onboard-Grafik, also eher
schwache Hardware). Browser: Google Chrome, WebGL über ANGLE/Direct3D 11 (Hardware).

## Problem

Alle Figuren und Umgebungen werden prozedural per `_draw()` gezeichnet (ADR 0002).
Die erste Browser-Messung zeigte in Raum IX (Darmwand) nur **12 FPS**, während der
Desktop-Build über 150 FPS lief. Das Spiel hätte im Browser stark geruckelt.

## Ursache (gemessen, nicht geraten)

Messmodus im Web-Build: `index.html?perf&room=9&off=bg,hud,…` schaltet einzelne
Zeichenbereiche ab (`scripts/ui/perf_overlay.gd`). Die Konsolenwerte liest
`tools/browser_perf.js` automatisiert über das DevTools-Protokoll aus.

| abgeschaltet | Frame-Zeit Raum IX | Draw-Calls |
|---|---|---|
| nichts | 81 ms (12 FPS) | 843 |
| Hintergrund | 43 ms | 405 |
| alles Gezeichnete | 37 ms | 323 |

Die Frame-Zeit stieg fast linear mit der Zahl der **Draw-Calls**, etwa 0,1 ms pro
Draw-Call in WebGL. In Godots 2D-Renderer ist jeder `draw_circle`,
`draw_colored_polygon`, `draw_polyline` und `draw_arc` ein **eigener** Draw-Call.
Nur Rechtecke und 4‑Punkt-Primitive mit gleicher Textur werden gebündelt. Dazu
zeichneten der Hintergrund und der Boden jedes Frame die **komplette Raumbreite**,
auch alles außerhalb des Bildes.

## Maßnahmen

1. **Gebündelte Primitive** (`Gfx.disc`, `Gfx.line`, `Gfx.glow`): Kreise, Linien und
   Leuchten sind texturierte Vierecke aus *einer* zur Laufzeit erzeugten Atlas-Textur
   (Scheibe + Leuchtverlauf). Aufeinanderfolgende Vierecke werden zu einem Draw-Call
   zusammengefasst. Nebeneffekt: Kreise sind jetzt kantengeglättet.
2. **Gebackene Hintergrundebenen**: Statische Parallax-Ebenen werden beim Raumaufbau
   einmal per `SubViewport` (UPDATE_ONCE) in Texturkacheln von höchstens 2048 px
   gezeichnet (ferne Ebene halbe, mittlere ¾ Auflösung, Blending mit
   vormultipliertem Alpha). Danach sind es nur noch wenige Bild-Draw-Calls.
3. **Sichtbarkeits-Prüfung**: Treibende Blutkörperchen, Zilien, Plattform-Fäden und
   die Schleuse werden nur gezeichnet, wenn sie im Bild sind.
4. **Statisches Terrain**: Boden, Wände und Plattformen werden nur einmal gezeichnet,
   nur bewegte Details sitzen in einem kleinen Kind-Node, der jedes Frame neu zeichnet.
5. **Physik-Interpolation** (`physics/common/physics_interpolation=true`): Die
   Spiellogik läuft fest mit 60 Hz. Ohne Interpolation zeigen 120/144‑Hz-Bildschirme
   dieselbe Position mehrmals, das wirkt wie Ruckeln. Mit Interpolation gleitet das
   Bild zwischen den Physik-Schritten. Kamera im Physik-Takt, Teleports (Raumstart,
   Spawns) per `reset_physics_interpolation()`.

## Ergebnis

Browser (Chrome, 60‑Hz-Monitor, VSync durch den Browser):

| Szene | vorher | nachher | Draw-Calls vorher → nachher | Skriptzeit nachher |
|---|---|---|---|---|
| Titelbild | – | 57 FPS | – → 66 | 8,0 ms |
| Raum I | 28 FPS | 57 FPS | 432 → 123 | 6,6 ms |
| Raum IX | 12 FPS | 57 FPS | 843 → 147 | 6,3 ms |
| Boss (XI) | – | 57 FPS | – → 119 | 6,7 ms |

Schlechtester Einzel-Frame im Browser jetzt unter 20 ms, also keine Hänger.
(57 statt 60 FPS ist ein Messartefakt der 1‑Sekunden-Fenster am VSync-Takt.)

Desktop (VSync aus, `tests/perf_bench.gd`, Mittel / schlechtester Frame):

| Raum | Ausgangslage | nach Terrain-Umbau | nach Bündeln + Backen |
|---|---|---|---|
| I | 5,45 / 12,7 ms | 4,09 / 6,6 ms | 1,08 / 2,2 ms |
| V | 6,14 / 8,5 ms | 4,58 / 7,4 ms | 1,10 / 2,0 ms |
| IX | 8,63 / 14,6 ms | 6,26 / 10,5 ms | 1,26 / 2,9 ms |
| X | 5,57 / 8,8 ms | 3,12 / 6,2 ms | 1,12 / 2,6 ms |
| XI | 5,51 / 9,0 ms | 4,48 / 8,1 ms | 1,21 / 3,8 ms |

## Selbst nachmessen

```
node tools/serve_web.js 8061                 # Web-Build ausliefern
node tools/browser_perf.js 9 20              # Raum IX, 20 s, Chrome/Edge
PERF_OFF=bg node tools/browser_perf.js 9 20  # Anteil des Hintergrunds
```

Im Spiel: Einstellungen → Spiel → „Bildrate (FPS) anzeigen“.
Desktop-Benchmark: `Godot --path . --resolution 1280x720 --script res://tests/runner.gd -- res://tests/perf_bench.gd 300`

## Regeln für neuen Zeichencode

- `Gfx.disc`, `Gfx.line` und `Gfx.glow` statt `draw_circle`, `draw_line` und Leucht-Texturen.
- Polygone (`Gfx.blob`, `draw_colored_polygon`, `draw_polyline`, `draw_arc`) sparsam
  einsetzen: jedes ist ein eigener Draw-Call.
- Große, unbewegte Flächen backen oder nur einmal zeichnen, nie pro Frame.
- Nur zeichnen, was im Bild ist.
- Nach Grafik-Änderungen messen: `tools/browser_perf.js`.
