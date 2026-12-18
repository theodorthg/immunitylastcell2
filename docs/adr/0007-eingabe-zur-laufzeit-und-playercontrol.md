# ADR 0007: Eingabe über Aktionen zur Laufzeit und die Abstraktion PlayerControl

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Tastatur, Maus, Gamepad, Bluetooth-D-Pad und Touch sollen gleichwertig funktionieren,
Tasten sollen frei belegbar sein, und Tests und der Autopilot sollen den Spieler steuern
können.

## Entscheidung
- `Settings` legt die Aktionen der InputMap **zur Laufzeit** an und speichert Änderungen.
  Tastatur und Gamepad haben je zwei frei belegbare Plätze pro Aktion, die Maus einen
  (Nachtrag 18.12.2026). Nur der linke Stick zum Laufen ist fest. Gamepad-Ereignisse
  gelten für alle Geräte (`device = -1`).
- Gamepad-Tasten zählt Godot nach Position (`JOY_BUTTON_A` = untere Taste). Ein
  Tastenlayout „Xbox / Nintendo“ tauscht A↔B und X↔Y in Beschriftung,
  Standardbelegung und Menü-Bestätigung (`ui_accept`/`ui_cancel`), weil Handhelds wie
  das Anbernic RG552 „A“ rechts tragen.
- Spieler (und testweise Gegner) lesen Eingaben **nur** über `PlayerControl`
  (`poll()` füllt `move_x`, `jump_pressed`, `attack_pressed` …). Varianten: Mensch,
  Test-Skript, Autopilot.
- Touch-Steuerung (`TouchControls`) löst dieselben Aktionen aus. Maus-Klicks im Spiel
  werden in `Game._unhandled_input` über `Settings.mouse_action()` auf Aktionen
  abgebildet (nicht in die InputMap, damit vom Touch emulierte Klicks nicht zählen).

## Konsequenzen
- \+ Eine Eingabequelle, beliebig austauschbar; Tests brauchen keine echten Tasten.
- \+ Neue Eingabegeräte betreffen nur `Settings` bzw. `PlayerControl`.
- Ergänzt durch ADR 0014 (Eingabe-Latch gegen verschluckte Tastendrücke).
