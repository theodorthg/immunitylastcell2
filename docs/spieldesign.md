# Spieldesign

## Prämisse
Eine Sepsis überrollt den Körper. Du bist die **letzte weiße Blutzelle** (ein Neutrophiler
in humanoider Gestalt mit Membranumhang und Lysosomen-Klinge) und kämpfst dich vom
Eintritt in die Arterie bis ins **septische Herz**, wo der Erreger **Septikor** sitzt.

## Räume (10 + Boss)

| # | Raum | Zone | Neu / Besonderheit |
|---|---|---|---|
| I | Arterie – Der Eintritt | Arterie | Staphylokokken-Krieger, Steuerungshinweise |
| II | Arterielle Gabelung | Arterie | Bazillen-Lanzer |
| III | Kapillarnetz | Kapillaren | Spirillen-Peitscher |
| IV | Muskelfasern | Muskel | Geißel-Speier (Fernkampf) |
| V | Lymphknoten-Tor | Lymphe | Streptokokken-Koloss (nicht blockbare Schläge) |
| VI | Lymphbahn | Lymphe | erste **resistente Stämme** (Elite) |
| VII | Alveolen der Lunge | Lunge | gemischte Wellen mit Elite |
| VIII | Bronchialtiefe | Lunge | vier Gegner pro Welle |
| IX | Darmwand | Darm | zwei Kolosse gleichzeitig |
| X | Nekrotisches Gewebe | Nekrose | fast nur resistente Stämme |
| ☠ | Das septische Herz | Herz | **Septikor**, drei Phasen |

Schwierigkeit pro Raum: Gegner-Lebenspunkte und -Schaden steigen mit der Raumstufe
(+4 % Schaden je Stufe), Elite +15 % Schaden, mehr Leben und rote Aura. Dazu kommen die
Schwierigkeitsgrade Leicht, Normal und Schwer.

## Gegner

| Gegner | Aussehen | Angriffe |
|---|---|---|
| Staphylokokken-Krieger | Traube aus Kugeln, Keule | Keulenschlag, Schildstoß |
| Bazillen-Lanzer | Stäbchenkörper, Lanze | Stich, Sturmangriff |
| Spirillen-Peitscher | spiralig, flink | Peitsche, Sprungangriff, Doppelpeitsche |
| Geißel-Speier | Geißeln, Giftblasen | Toxinspucke (Geschoss), Fächer aus drei Geschossen, Geißelhieb |
| Streptokokken-Koloss | Kettenkörper, riesig | Kettenschwung, **Bodenstampfer (nicht blockbar) mit Schockwelle** |
| **Septikor** (Boss) | aufgeblähte Kolonie mit Tentakeln | Fegen, Kombo (ab Phase 2), Sturmangriff (nicht blockbar), Toxinregen, Stachelfeld (nicht blockbar), ruft Kokken (ab Phase 2) |

## Kampf
- **Nahkampf**: 3er-Kombo, der dritte Schlag stößt zurück.
- **Block** (Ausdauer): nur gegen Angriffe von vorn. Geblockte Treffer verursachen **0 Schaden**.
  Ist die Ausdauer leer, bricht die Deckung. Auch dann gibt es 0 Schaden, aber 0,7 s
  Taumeln mit Schonfrist.
- **Parade**: Block in den ersten 0,2 s. Der Gegner taumelt, Geschosse werden auf den
  nächsten Gegner zurückgelenkt.
- **Ausweichrolle**: 0,32 s unverwundbar (I-Frames), rollt durch Gegner hindurch,
  danach kann man mit einem Sprung abbrechen.
- **Sprung** über Gegner: Spieler und Gegner schieben sich nur am Boden auseinander.
- **Fähigkeiten** (kosten ATP, das sich über Treffer auflädt): Zytokin-Puls (Flächenschaden),
  Antikörper-Wurf (Geschoss), Zellreparatur (Heilung, Ladungen pro Raum).
- Rot markierte Angriffe mit Warnsymbol sind **nicht blockbar**.

## Evolution (Alleinstellungsmerkmal)
Nach jedem Raum folgt die **Zellteilung**: Wähle eine von drei zufälligen Mutationen
aus drei Ästen.

| Ast | Mutationen |
|---|---|
| Membran (Verteidigung) | Verdickte Membran, Zellwand-Panzerung, Apoptose-Resistenz, Zellreparatur+ |
| Zytoskelett (Bewegung/Nahkampf) | Lysosomen-Klinge, Pseudopodien, Komplement-Kaskade, Zytoskelett-Reflex, Geißel (Doppelsprung) |
| Organellen (Fähigkeiten) | Mitochondrien-Schwarm, Interferon, Oxidativer Burst, Opsonierung, Granula-Entladung, Phagozytose |

Viele Mutationen verändern auch das Aussehen der Zelle (Geißel, Pseudopodien, größere Membran, Granula, Zellwand-Platten).

**Immungedächtnis**: Jede Gegnerart wird gezählt. Nach 2, 5, 9, 14 und 20 Siegen steigt
die Gedächtnisstufe, und jede Stufe bringt +8 % Schaden und −6 % erlittenen Schaden gegen
diese Art (wie Gedächtnis-B-Zellen). Der Evolutionsbildschirm zeigt den Gedächtnis-Kodex.

**Biomasse**: Besiegte Gegner hinterlassen Biomasse-Orbs, die heilen und ATP auffüllen.

## Tod und Fortschritt
- Stirbt die Zelle, beginnt der aktuelle Raum neu, mit vollen Lebenspunkten und allen
  Mutationen. Der Todesbildschirm nennt den Verursacher.
- „Spiel fortsetzen“ lädt den gesicherten Lauf (Raum, Mutationen, Gedächtnis, Zeit).
- Die **Bestenliste** speichert die 10 schnellsten Siege (Spielzeit) mit Name, Farbe,
  Schwierigkeit und Toden.
