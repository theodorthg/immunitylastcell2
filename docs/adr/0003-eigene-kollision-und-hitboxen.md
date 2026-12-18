# ADR 0003: Eigene AABB-Physik und Hitboxen statt Godot-Physik

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Gefordert ist eine **zuverlässige Schadenserkennung**: kein Schaden beim Blocken,
I-Frames beim Ausweichen, Durchrollen durch Gegner, Sprung über Gegner. Godot-Physik
(CharacterBody2D/Area2D) meldet Überlappungen mit einem Frame Verzögerung und in
schwer testbarer Reihenfolge.

## Entscheidung
- Akteure sind `Node2D` mit eigener Achsen-Bewegung gegen Rechteck-Terrain (AABB).
- Jeder Physik-Schritt des Raums läuft in fester Reihenfolge: **Akteure bewegen →
  Körper trennen → Kampf auflösen → Orbs → Wellen → Tor → Kamera**.
- Angriffe sind reine Daten (`Attack`: Vorlauf/aktiv/Erholung, Box relativ zu den Füßen,
  blockbar, parierbar, Wucht, Vorstoß). Während der aktiven Phase entsteht eine `Hitbox`,
  die sich getroffene Ziele merkt: **ein Treffer pro Schwung**.
- Körpertrennung nur, wenn beide am Boden stehen und der Spieler nicht rollt. So kann man
  über Gegner springen und durch sie hindurchrollen.
- Die Option „Trefferzonen (Hitboxen) zeigen“ (Einstellungen → Spiel) blendet alle Boxen ein:
  grün = verwundbare Zone, rot = aktiver Angriff.

## Konsequenzen
- \+ Deterministisch und headless testbar: Die Kampftests stellen Situationen exakt nach.
- \+ Volle Kontrolle über Prioritäten (I-Frames vor Block vor Treffer).
- − Kein Godot-Physik-Komfort (Schrägen, Rotation). Für ein Side-Scroller-Brawler-Spiel
  nicht nötig.
