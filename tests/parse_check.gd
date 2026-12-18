extends SceneTree
## Lädt alle Spielskripte und meldet Parse-/Kompilierfehler.
##   Godot --headless --path . --script res://tests/parse_check.gd

func _initialize() -> void:
	var bad := 0
	var files: Array[String] = []
	_collect("res://scripts", files)
	for f in files:
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			printerr("FEHLER in ", f)
			bad += 1
	print("Skripte geprüft: ", files.size(), "  Fehler: ", bad)
	quit(1 if bad > 0 else 0)


func _collect(dir: String, out: Array[String]) -> void:
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d), out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
