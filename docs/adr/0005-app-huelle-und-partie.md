# ADR 0005: Trennung von App-Hülle (Main) und Partie (Game), Kommunikation über Signale

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Menüs, Einstellungen, Bestenliste und das eigentliche Spiel haben unterschiedliche
Lebensdauern. Eine Partie soll sich sauber beenden und neu starten lassen, ohne
Zustand zu vererben.

## Entscheidung
- `Main` (`scripts/main.gd`) verwaltet Titelbild und Menübildschirme (`UiScreen`-Unterklassen).
- `Game` (`scripts/game/game.gd`) ist **eine Partie**: Räume, Evolution, Tod, Pause, Sieg.
  Sie wird bei Spielstart erzeugt und beim Verlassen komplett freigegeben.
- `Room` baut einen Raum aus `RoomData` auf und meldet über Signale (`exited`,
  `player_died`, `boss_awake`, `boss_defeated`, `message`) nach oben. Untergeordnete Knoten kennen ihre Eltern
  nicht direkt.
- Laufzustand (`RunState`) ist ein reines Datenobjekt und serialisierbar.

## Konsequenzen
- \+ Klare Zuständigkeiten, einfache Tests (eine Partie lässt sich ohne Menü starten).
- \+ „Spiel fortsetzen“ heißt nur: `RunState` laden und `Game` neu erzeugen.
