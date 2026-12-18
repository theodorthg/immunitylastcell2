# ADR 0006: Evolution (Mutationen) und Immungedächtnis als Fortschrittssystem

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Gewünscht war ein zur Zellbiologie passendes System, das das Spiel abhebt. Klassische
Erfahrungspunkte passen thematisch nicht.

## Entscheidung
- Nach jedem Raum: **Zellteilung** mit Wahl aus drei zufälligen **Mutationen**
  (15 Stück, drei Äste: Membran, Zytoskelett, Organellen, teils stapelbar).
- **Immungedächtnis**: besiegte Gegner je Art werden gezählt. Bei 2, 5, 9, 14 und 20
  Siegen steigt die Stufe (+8 % Schaden, −6 % erlittener Schaden je Stufe gegen diese Art).
- Alle Daten stehen in `Evolution` (Konstanten) und `RunState` (Zustand). Der Spieler
  liest daraus seine Werte in `apply_run()`.
- Mutationen sind sichtbar (Geißel, Pseudopodien, größere Membran, Granula, Zellwand-Platten).

## Konsequenzen
- \+ Jeder Lauf unterscheidet sich, Fortschritt ist thematisch erklärbar.
- \+ Neue Mutation = ein Eintrag in `Evolution.MUTATIONS` + Wirkung in `Player.apply_run`.
- − Das Balancing hängt von Zufallsangeboten ab. Der Autopilot-Gesamtlauf prüft, dass
  das Spiel auch mit ungünstigen Angeboten schaffbar bleibt.
