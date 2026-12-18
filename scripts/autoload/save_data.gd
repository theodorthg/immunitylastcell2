extends Node
## Autoload "SaveData": Bestenliste (nach Spielzeit) und Spielstand zum Fortsetzen.
##
## Gleiche Datei wie die Einstellungen (user://immunity2.cfg), eigene Abschnitte
## [scores] und [run]. Im Browser liegt user:// in der IndexedDB des Browsers,
## unter Windows/Linux im Benutzerordner von Godot, auf Android im App-Speicher.

## Speicherdatei; Tests leiten sie auf eine eigene Datei um (tests/runner.gd).
var save_path := "user://immunity2.cfg"
const MAX_SCORES := 10

var scores: Array = []   # Array[Dictionary]: name, color, time, deaths, difficulty, date


func _ready() -> void:
	load_scores()


func load_scores() -> void:
	scores = []
	var cf := ConfigFile.new()
	if cf.load(save_path) != OK:
		return
	var v = cf.get_value("scores", "list", [])
	if v is Array:
		for e in v:
			if e is Dictionary and e.has("time"):
				scores.append(e)
	_sort()


func _sort() -> void:
	scores.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))


## Trägt einen Sieg ein. Gibt den Rang (1-basiert) zurück, 0 = nicht in den Top 10.
func add_score(entry: Dictionary) -> int:
	scores.append(entry)
	_sort()
	var rank := scores.find(entry) + 1
	if scores.size() > MAX_SCORES:
		scores.resize(MAX_SCORES)
	_write("scores", "list", scores)
	return rank if rank <= MAX_SCORES else 0


func clear_scores() -> void:
	scores = []
	_write("scores", "list", scores)


# ---------------------------------------------------------------------------
# Spielstand (wird zu Beginn jedes Raums geschrieben)
# ---------------------------------------------------------------------------
func has_run() -> bool:
	var cf := ConfigFile.new()
	return cf.load(save_path) == OK and cf.has_section_key("run", "data") and cf.get_value("run", "data") is Dictionary


func load_run() -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(save_path) != OK:
		return {}
	var v = cf.get_value("run", "data", null)
	return v if v is Dictionary else {}


func save_run(data: Dictionary) -> void:
	_write("run", "data", data)


func clear_run() -> void:
	var cf := ConfigFile.new()
	if cf.load(save_path) == OK and cf.has_section("run"):
		cf.erase_section("run")
		cf.save(save_path)


func _write(section: String, key: String, value) -> void:
	var cf := ConfigFile.new()
	cf.load(save_path)
	cf.set_value(section, key, value)
	cf.save(save_path)


static func format_time(t: float) -> String:
	var total := int(t)
	var h := total / 3600
	var m := (total / 60) % 60
	var s := total % 60
	var cs := int((t - floorf(t)) * 100.0)
	if h > 0:
		return "%d:%02d:%02d" % [h, m, s]
	return "%02d:%02d.%02d" % [m, s, cs]
