# ADR 0012: Physik mit 60 Hz und Physik-Interpolation

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Kampf und Kollision laufen im festen Physiktakt (60 Hz). Bildschirme mit 75, 120 oder
144 Hz und schwankende Browser-Bildraten zeigen dann Mikroruckeln, weil Positionen nur
in Physikschritten springen.

## Entscheidung
- `physics/common/physics_interpolation=true`. Godot interpoliert Node2D-Transformationen
  zwischen zwei Physikschritten.
- Kamera mit `process_callback = PHYSICS`.
- **Teleports** (Raumaufbau, Spawns, Geschosse) rufen `reset_physics_interpolation()` auf,
  sonst „fliegt“ das Objekt sichtbar von der alten Position heran.

## Konsequenzen
- \+ Flüssige Bewegung unabhängig von Bildwiederholrate und Vollbild/Fenster.
- \+ Spiellogik bleibt deterministisch im festen Takt (wichtig für Tests).
- − Neue Spawn-Stellen müssen an `reset_physics_interpolation()` denken.
