# ADR 0004: Kampfregeln für Block, Parade, Ausweichen und nicht blockbare Angriffe

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Der Auftraggeber verlangt ausdrücklich, dass Blocken **niemals** Schaden durchlässt.
Gleichzeitig braucht ein Souls-artiges Spiel Gegenspiel: Ausdauer, Deckungsbruch und
Angriffe, die man nicht blocken kann.

## Entscheidung
Ein Treffer wird in `Actor.receive_hit` in dieser Reihenfolge geprüft:
1. **Unverwundbar** (Rolle 0,32 s, Schonfrist nach Treffer/Deckungsbruch): ignorieren.
2. **Block von vorn** und Angriff blockbar:
   - innerhalb von **0,2 s** nach Blockbeginn: **Parade**, Angreifer taumelt, Geschosse
     werden auf den nächsten Gegner zurückgelenkt;
   - sonst Ausdauer abziehen; reicht sie nicht, **Deckungsbruch mit 0 Schaden** und 0,7 s
     Schonfrist.
3. Sonst voller Treffer.

Nicht blockbare Angriffe sind **rot markiert und tragen ein Warndreieck**. Block von
hinten zählt nicht.

## Konsequenzen
- \+ Die Zusage „kein Schaden beim Blocken“ gilt ausnahmslos, auch bei leerer Ausdauer.
  Die Kampftests prüfen das automatisch für **jeden** Gegnerangriff.
- \+ Deckungsbruch bleibt trotzdem eine Strafe (Taumeln, kein Gegenangriff).
- − Ein ursprünglicher Entwurf mit Restschaden bei Deckungsbruch wurde verworfen.
