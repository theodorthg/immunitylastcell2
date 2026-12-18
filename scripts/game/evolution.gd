class_name Evolution
extends RefCounted
## Evolutionssystem: Mutationen (nach jedem Raum 1 aus 3 wählen) und das
## Immungedächtnis (adaptive Immunität: je mehr Bakterien einer Art besiegt
## wurden, desto stärker wirkt die Zelle gegen genau diese Art).
## Siehe docs/adr/0006-evolution-und-immungedaechtnis.md.

## Mutationen: id -> {name, desc, max (Stufen), branch, color}
const MUTATIONS := {
	"membrane": {"name": "Verdickte Membran", "desc": "+25 maximale Lebenspunkte.", "max": 3, "branch": "Membran"},
	"cellwall": {"name": "Zellwand-Panzerung", "desc": "−12 % erlittener Schaden.", "max": 2, "branch": "Membran"},
	"apoptosis": {"name": "Apoptose-Resistenz", "desc": "Einmal pro Raum einen tödlichen Treffer mit 1 LP überleben.", "max": 1, "branch": "Membran"},
	"repair": {"name": "Zellreparatur+", "desc": "+1 Ladung Zellreparatur pro Raum.", "max": 2, "branch": "Membran"},
	"lysosome": {"name": "Lysosomen-Klinge", "desc": "+18 % Nahkampfschaden.", "max": 3, "branch": "Zytoskelett"},
	"pseudopod": {"name": "Pseudopodien", "desc": "+20 % Reichweite der Klinge.", "max": 2, "branch": "Zytoskelett"},
	"complement": {"name": "Komplement-Kaskade", "desc": "Der dritte Kombo-Treffer verursacht +60 % Schaden.", "max": 1, "branch": "Zytoskelett"},
	"cytoskeleton": {"name": "Zytoskelett-Reflex", "desc": "Ausweichrolle länger unverwundbar und 30 % billiger.", "max": 1, "branch": "Zytoskelett"},
	"flagellum": {"name": "Geißel", "desc": "Ermöglicht einen Doppelsprung in der Luft.", "max": 1, "branch": "Zytoskelett"},
	"mitochondria": {"name": "Mitochondrien-Schwarm", "desc": "+35 % Ausdauer-Erholung, +15 max. Ausdauer.", "max": 2, "branch": "Organellen"},
	"interferon": {"name": "Interferon", "desc": "+60 % ATP-Regeneration.", "max": 2, "branch": "Organellen"},
	"burst": {"name": "Oxidativer Burst", "desc": "Zytokin-Puls: +40 % Schaden und Radius.", "max": 2, "branch": "Organellen"},
	"opsonin": {"name": "Opsonierung", "desc": "Antikörper durchbohren Gegner, +50 % Schaden.", "max": 1, "branch": "Organellen"},
	"granules": {"name": "Granula-Entladung", "desc": "Eine perfekte Parade löst eine Zytokin-Explosion aus.", "max": 1, "branch": "Organellen"},
	"phagocytosis": {"name": "Phagozytose", "desc": "Biomasse heilt doppelt so stark.", "max": 1, "branch": "Organellen"},
}

const BRANCH_COLORS := {
	"Membran": Color(0.55, 0.85, 1.0),
	"Zytoskelett": Color(1.0, 0.55, 0.45),
	"Organellen": Color(0.75, 1.0, 0.5),
}

## Kills pro Gegnerart für Gedächtnisstufe 1..5
const MEMORY_STEPS := [2, 5, 9, 14, 20]
const MEMORY_DMG_PER_LEVEL := 0.08    ## +8 % Schaden je Stufe gegen diese Art
const MEMORY_DEF_PER_LEVEL := 0.06    ## −6 % erlittener Schaden je Stufe von dieser Art


static func memory_level(kills: int) -> int:
	var lvl := 0
	for s in MEMORY_STEPS:
		if kills >= s:
			lvl += 1
	return lvl


## Bis zu `count` zufällige Mutationen, die noch nicht ausgereizt sind.
static func roll_choices(stacks: Dictionary, count: int, rng: RandomNumberGenerator) -> Array[String]:
	var pool: Array[String] = []
	for id in MUTATIONS:
		if int(stacks.get(id, 0)) < int(MUTATIONS[id]["max"]):
			pool.append(id)
	var out: Array[String] = []
	while out.size() < count and not pool.is_empty():
		var i := rng.randi_range(0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	return out


static func title(id: String) -> String:
	return str(MUTATIONS[id]["name"]) if MUTATIONS.has(id) else id


static func branch_color(id: String) -> Color:
	if not MUTATIONS.has(id):
		return Color.WHITE
	return BRANCH_COLORS[MUTATIONS[id]["branch"]]
