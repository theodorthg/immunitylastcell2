class_name Attack
extends RefCounted
## Datenbeschreibung eines Angriffs (Nahkampf, Fähigkeit oder Projektil).
##
## Zeitlicher Ablauf: startup (Ausholen, Telegraph) -> active (Hitbox aktiv)
## -> recovery (Erholung, verwundbar). Die Hitbox `box` ist relativ zu den Füßen
## des Angreifers und gilt für Blickrichtung rechts; sie wird bei Bedarf gespiegelt.
## Siehe docs/adr/0003-eigene-hitboxen.md.

var id := ""
var startup := 0.2
var active := 0.1
var recovery := 0.3
var damage := 10.0
var knockback := Vector2(260, -140)
var box := Rect2(10, -80, 60, 50)
var blockable := true        ## false = rot markiert, nur Ausweichen/Springen hilft
var parryable := true
var stamina := 0.0           ## Ausdauerkosten für den Angreifer (Spieler)
var poise := 20.0            ## Haltungsschaden (Gegner geraten ins Taumeln)
var lunge := 0.0             ## Vorwärtsgeschwindigkeit während des Angriffs
var lunge_from := 0.6        ## ab welchem Anteil des Startups der Vorstoß beginnt
var hitstop := 0.05
var sfx := "swing"
var hit_sfx := "hit"
var tag := ""                ## Sonderlogik, z. B. "slam" (Schockwelle), "spit" (Projektil)
var range_hint := 80.0       ## KI: ab dieser Distanz wird der Angriff gewählt
var weight := 1.0            ## KI: Auswahlgewicht
var cooldown := 0.0          ## KI: eigene Abklingzeit dieses Angriffs


static func make(cfg: Dictionary) -> Attack:
	var a := Attack.new()
	for k in cfg:
		a.set(k, cfg[k])
	return a


func total() -> float:
	return startup + active + recovery


## Hitbox in Weltkoordinaten für einen Angreifer an `feet` mit Blickrichtung `facing`.
func world_box(feet: Vector2, facing: int, reach_mul := 1.0) -> Rect2:
	var r := box
	if reach_mul != 1.0:
		r = Rect2(r.position.x, r.position.y, r.size.x * reach_mul, r.size.y)
	if facing < 0:
		r = Rect2(-r.position.x - r.size.x, r.position.y, r.size.x, r.size.y)
	return Rect2(feet + r.position, r.size)
