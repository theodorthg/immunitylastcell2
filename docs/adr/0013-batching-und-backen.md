# ADR 0013: Zeichen-Primitive über einen Atlas bündeln und statische Ebenen backen

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Messung im Browser (Chrome, Intel UHD 730): Raum IX lief mit **12 FPS** und 843 Draw Calls
pro Bild. Jeder `draw_circle`/`draw_line` und jedes Polygon ist im Compatibility-Renderer
ein eigener Draw Call, und WebGL hat pro Aufruf hohe Kosten. Details: docs/technik/leistung.md.

## Entscheidung
1. **`Gfx.disc`, `Gfx.line`, `Gfx.glow`** zeichnen texturierte Vierecke mit
   `draw_primitive` aus **einem** zur Laufzeit erzeugten Atlas (Scheibe, weicher Glow,
   einfarbiger Bereich). Aufeinanderfolgende Primitive teilen Textur und Material, und
   Godot bündelt sie zu einem Draw Call. Regel: **nie** `draw_circle`/`draw_line` direkt.
2. **Statische Hintergrundebenen** (fern, mittel) werden einmal per SubViewport
   (`UPDATE_ONCE`) in Kacheln bis 2048 px gebacken und als Sprite2D (vormultipliziertes
   Alpha) angezeigt, mit halber bzw. Dreiviertel-Auflösung.
3. **Terrain**: statischer Teil einmal zeichnen, nur Bewegtes (Zilien, Fäden, Tor) in
   einem inneren `Live`-Knoten jedes Bild, und das nur im sichtbaren Bereich.
4. Ein **Messmodus** (`?perf&room=N&off=…`) und `tools/browser_perf.js` machen
   Regressionen messbar.

## Konsequenzen
- \+ Raum IX im Browser: **12 → 57 FPS** (VSync-Grenze), Draw Calls 843 → 147.
  Desktop: 8,6 ms → 1,3 ms pro Bild.
- − Etwas mehr Code in `Gfx` und `Background`, und Backen kostet beim Raumstart einmalig
  wenige Millisekunden.
