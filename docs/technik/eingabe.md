# Eingabe ohne verschluckte Tastendrücke

## Problem

Die Spielfigur las Tastendrücke anfangs per `Input.is_action_just_pressed()` in
ihrem Physik-Schritt. Dabei gingen Eingaben verloren:

1. **Treffer-Stopp (Hitstop)**: Bei jedem Treffer friert der Raum 0,04–0,13 s ein,
   und der Schritt der Figur entfällt. Ein Druck genau in diesem Moment (typisch
   mitten in einer Kombo) war danach nicht mehr „just pressed“, er ging verloren.
2. **Sehr kurzes Antippen**: Drücken und Loslassen zwischen zwei Physik-Frames,
   etwa bei schnellen Spielern, Touch oder Browser-Ereignissen.

Beim Umbau zeigte der Dauerfeuer-Test eine zweite Fehlerklasse: Die Kombination
aus eigenem Puffer und `is_action_just_pressed` meldete denselben Druck teils in
**zwei** Frames. Das hätte Doppelsprünge oder doppelte Angriffe ausgelöst.

## Lösung (`scripts/game/actors/player_control.gd`)

- `Game._input()` reicht **jedes** Eingabeereignis an `PlayerControl.feed()` weiter,
  bevor UI oder Physik es sehen. Ein Druck (Taste, Maus als Aktion, Touch-Overlay als
  Aktion, Gamepad) wird mit Zeitstempel vorgemerkt.
- `poll()` verbraucht vorgemerkte Drücke beim nächsten Schritt der Figur, auch nach
  einem Treffer-Stopp. Drücke, die älter als 300 ms sind und nie verbraucht wurden,
  verfallen (z. B. während Überblendungen).
- Analoge Trigger (RT = Heilen) erzeugen viele Bewegungsereignisse. Als Druck zählt
  nur das Überschreiten der Schwelle.
- Ein im selben Frame gedrückter und losgelassener Sprung gilt als kurzer Sprung.
- Gehaltene Eingaben (Laufen, Block, Sprunghöhe) werden weiter als Zustand gelesen.
- Fokusverlust (Tab-Wechsel, App im Hintergrund): alle Aktionen werden gelöst und das
  Spiel pausiert, damit keine „hängende“ Taste die Figur weiterlaufen lässt.
- Tastenbelegung über physische Tastencodes: funktioniert gleich auf QWERTZ und QWERTY.

## Tests (`tests/input_test.gd`, echte InputEvents über `Input.parse_input_event`)

Kurzes Antippen (Angriff, Sprung), Ausweichen während eines Treffer-Stopps,
vollständige Dreier-Kombo mit Treffer-Stopps dazwischen, gehaltenes Laufen,
Block halten und loslassen, Linksklick, Heilen, Gamepad-Taste, Analog-Trigger
(genau ein Druck), Touch-Aktion und **Dauerfeuer: 200 zufällig getaktete Drücke,
teils im Treffer-Stopp, jeder kommt genau einmal an**.

```
tools/run_tests.sh input
```
