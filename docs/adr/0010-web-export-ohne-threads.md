# ADR 0010: Web-Export ohne Threads

**Status:** angenommen · **Datum:** 2026-12-18

## Kontext
Godot-Web-Exporte mit Threads brauchen `SharedArrayBuffer` und damit die HTTP-Header
COOP/COEP. Viele einfache Webspaces (z. B. GitHub Pages) setzen diese nicht.

## Entscheidung
- Web-Preset mit `variant/thread_support=false`.
- Lokaler Test-Server `tools/serve_web.js` (Node, ohne Abhängigkeiten).

## Konsequenzen
- \+ Läuft auf jedem statischen Hosting und in eingebetteten Browsern.
- − Audio läuft im Haupt-Thread. Bei sehr niedriger Bildrate kann es knacksen, durch
  ADR 0013 praktisch kein Thema mehr.
