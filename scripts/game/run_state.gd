class_name RunState
extends RefCounted
## Zustand eines Durchlaufs: Raum, Spielzeit, Tode, Mutationen, Immungedächtnis.
## Wird zu Beginn jedes Raums gespeichert (SaveData.save_run) und beim
## Fortsetzen wiederhergestellt. Reine Daten, keine Szene – dadurch testbar.

const DIFF_ENEMY_HP := [0.8, 1.0, 1.3]
const DIFF_ENEMY_DMG := [0.65, 1.0, 1.35]
const DIFF_AGGRESSION := [0.85, 1.0, 1.2]

var player_name := "Leukos"
var color_index := 0
var difficulty := 1
var room_index := 0
var time := 0.0
var deaths := 0
var kills := 0
var biomass := 0
var mutations := {}      ## id -> Stufen
var memory := {}         ## Gegnerart -> Anzahl besiegter Exemplare
var picks: Array = []    ## Reihenfolge der gewählten Mutationen
var seed_v := 0


static func create(p_name: String, p_color: int, p_diff: int) -> RunState:
	var r := RunState.new()
	r.player_name = p_name
	r.color_index = p_color
	r.difficulty = p_diff
	r.seed_v = randi()
	return r


func stacks(id: String) -> int:
	return int(mutations.get(id, 0))


func add_mutation(id: String) -> void:
	mutations[id] = stacks(id) + 1
	picks.append(id)


func memory_level(kind: String) -> int:
	return Evolution.memory_level(int(memory.get(kind, 0)))


func add_kill(kind: String) -> void:
	kills += 1
	memory[kind] = int(memory.get(kind, 0)) + 1


func enemy_hp_mul() -> float:
	return DIFF_ENEMY_HP[difficulty]


func enemy_dmg_mul() -> float:
	return DIFF_ENEMY_DMG[difficulty]


func aggression() -> float:
	return DIFF_AGGRESSION[difficulty]


func color() -> Color:
	return Settings.CELL_COLORS[clampi(color_index, 0, Settings.CELL_COLORS.size() - 1)]


func to_dict() -> Dictionary:
	return {
		"v": 1, "name": player_name, "color": color_index, "difficulty": difficulty,
		"room": room_index, "time": time, "deaths": deaths, "kills": kills, "biomass": biomass,
		"mutations": mutations.duplicate(), "memory": memory.duplicate(), "picks": picks.duplicate(),
		"seed": seed_v,
	}


static func from_dict(d: Dictionary) -> RunState:
	var r := RunState.new()
	r.player_name = str(d.get("name", "Leukos"))
	r.color_index = int(d.get("color", 0))
	r.difficulty = clampi(int(d.get("difficulty", 1)), 0, 2)
	r.room_index = int(d.get("room", 0))
	r.time = float(d.get("time", 0.0))
	r.deaths = int(d.get("deaths", 0))
	r.kills = int(d.get("kills", 0))
	r.biomass = int(d.get("biomass", 0))
	var m = d.get("mutations", {})
	r.mutations = (m as Dictionary).duplicate() if m is Dictionary else {}
	var mem = d.get("memory", {})
	r.memory = (mem as Dictionary).duplicate() if mem is Dictionary else {}
	var p = d.get("picks", [])
	r.picks = (p as Array).duplicate() if p is Array else []
	r.seed_v = int(d.get("seed", 0))
	return r
