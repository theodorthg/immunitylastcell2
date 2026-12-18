# ADR 0014: Eingabe-Latch gegen verschluckte Tastendrücke

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Der Auftraggeber hat nachgefragt, ob Tastendrücke verschluckt werden. Die Prüfung ergab:
**Ja**. `Input.is_action_just_pressed` gilt nur für genau einen Physikschritt. Während
eines Treffer-Stopps (Hitstop), bei Bildraten unter 60 FPS (mehrere Physikschritte pro
Bild) oder bei sehr kurzem Antippen innerhalb eines Bildes gingen Drücke verloren.
Details: docs/technik/eingabe.md.

## Entscheidung
- `Game._input` reicht jedes Ereignis an `PlayerControl.feed()`. Gedrückte Aktionen
  werden mit Zeitstempel **gelatcht**.
- `poll()` verbraucht einen Latch genau einmal (`_take`). Latches verfallen nach 300 ms.
  Es gibt kein zusätzliches ODER mit `is_action_just_pressed`, das hatte Drücke doppelt
  gezählt.
- Analoge Trigger zählen nur beim Überschreiten der Schwelle. Antippen und Loslassen im
  selben Bild setzt `jump_held` trotzdem kurz (Sprunghöhe).
- Bei Fokusverlust (Alt+Tab, Tab-Wechsel) werden alle Aktionen losgelassen und das Spiel
  pausiert.

## Konsequenzen
- \+ Tests `input` (12 Prüfungen, auch während Hitstop) und `tools/browser_input_check.js`
  (20 von 20 kurzen Tastendrücken in echtem Chrome) bestehen.
- − Ein Druck, der länger als 300 ms nicht verarbeitet werden kann (z. B. während einer
  Animation), verfällt absichtlich, sonst gäbe es verzögerte Geisteraktionen.
