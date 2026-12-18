# ADR 0007: Eingabe über Aktionen zur Laufzeit und die Abstraktion PlayerControl

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Tastatur, Maus, Gamepad, Bluetooth-D-Pad und Touch sollen gleichwertig funktionieren,
Tasten sollen frei belegbar sein, und Tests und der Autopilot sollen den Spieler steuern
können.

## Entscheidung
- `Settings` legt die Aktionen der InputMap **zur Laufzeit** an (Tastatur doppelt belegbar,
  Gamepad-Knöpfe und -Achsen fest) und speichert Änderungen.
- Spieler (und testweise Gegner) lesen Eingaben **nur** über `PlayerControl`
  (`poll()` füllt `move_x`, `jump_pressed`, `attack_pressed` …). Varianten: Mensch,
  Test-Skript, Autopilot.
- Touch-Steuerung (`TouchControls`) löst dieselben Aktionen aus. Maus-Klicks im Spiel
  werden in `Game._input` auf Aktionen abgebildet.

## Konsequenzen
- \+ Eine Eingabequelle, beliebig austauschbar; Tests brauchen keine echten Tasten.
- \+ Neue Eingabegeräte betreffen nur `Settings` bzw. `PlayerControl`.
- Ergänzt durch ADR 0014 (Eingabe-Latch gegen verschluckte Tastendrücke).
