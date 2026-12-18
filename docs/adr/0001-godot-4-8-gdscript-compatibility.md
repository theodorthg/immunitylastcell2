# ADR 0001: Godot 4.8 stable, GDScript und Renderer „GL Compatibility“

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Das Spiel soll im Browser, auf Android (quer, Touch oder Bluetooth-D-Pad), unter Windows
und Linux laufen. Gefordert war eine stabile Godot-Version, die im Projekt dokumentiert
und in einem Unterordner entpackt ist. Godot bietet drei Renderer: Forward+, Mobile und
Compatibility (OpenGL 3.3 / OpenGL ES 3 / WebGL 2).

## Entscheidung
- **Godot 4.8 stable** (neueste stabile Version zum Projektbeginn), entpackt nach
  `tools/godot/`. Die Setup-Skripte `tools/setup.ps1` und `tools/setup.sh` laden genau
  diese Version samt Export-Templates.
- Skriptsprache **GDScript** mit statischen Typen (C# kann nicht ins Web exportiert werden).
- Renderer **GL Compatibility** auf allen Plattformen.

## Konsequenzen
- \+ Ein Renderpfad für alle vier Plattformen, auch für ältere Android-Geräte und WebGL 2.
- \+ Kein .NET-SDK nötig, kleinere Exporte.
- − Kein 2D-HDR-Glow und kein MSAA in 2D. Leuchten entsteht durch additive Glow-Sprites
  (`Gfx.glow`), Kanten durch Konturen.
- − Das MCP-Plugin meldet „Godot 4.8 detected – latest tested 4.7.0“ (harmlos).
