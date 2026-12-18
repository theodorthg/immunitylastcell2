# ADR 0002: Prozedurale Vektorgrafik und synthetisierte Sounds

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Ein einzelner Entwickler (bzw. eine KI) ohne Grafiker soll einen eigenständigen, düsteren
Biologie-Stil liefern. Zugekaufte Assets passen selten zusammen und bringen
Lizenzfragen mit.

## Entscheidung
- **Alle Figuren, Umgebungen und Effekte werden zur Laufzeit gezeichnet** (`_draw`):
  Figuren als Gelenk-Skelett (`Rig`) mit Kapseln, Kreisen und Polygonen (`Gfx`).
  Das Titelbild (`IntroArt`) ist ebenfalls prozedural.
- **Sounds** werden mit `tools/gen_audio.py` synthetisiert (WAV für Effekte, OGG für
  Musik über ffmpeg) und liegen fertig in `assets/audio/`.
- Einzige Fremd-Ressource: die Schrift Cinzel (SIL OFL).

## Konsequenzen
- \+ Einheitlicher Stil, frei skalierbar (kein Pixelbrei bei 4K oder kleinen Handys).
- \+ Spielerfarbe, Mutationen und Elite-Auren lassen sich direkt einzeichnen.
- \+ Repository klein, keine Lizenzprobleme.
- − Viele kleine Zeichenbefehle kosten CPU und Draw Calls, vor allem im Browser.
  Gelöst durch ADR 0013 (Batching und Backen).
