extends SceneTree
## Test-Runner. Lädt das eigentliche Testskript erst zur Laufzeit, damit die
## Autoloads (Settings, SaveData, Audio) beim Kompilieren bekannt sind.
## (Ein direkt per --script gestartetes Skript wird vor den Autoloads kompiliert.)
##
##   Godot --headless --path . --script res://tests/runner.gd -- res://tests/combat_test.gd

func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var path := "res://tests/combat_test.gd" if args.is_empty() else args[0]
	# Tests schreiben nie in die echte Spieler-Datei (Bestenliste, Spielstand)
	for n in ["Settings", "SaveData"]:
		var al := root.get_node_or_null(n)
		if al:
			al.set("save_path", "user://immunity2_test.cfg")
	var scr: GDScript = load(path)
	if scr == null:
		printerr("Testskript nicht ladbar: ", path)
		quit(2)
		return
	var node: Node = scr.new()
	root.add_child(node)
	# Wächter: bricht ab, falls ein Laufzeitfehler das Testskript anhält
	var limit := 600.0 if args.size() < 2 else float(args[1])
	create_timer(limit, true, false, true).timeout.connect(func() -> void:
		printerr("Zeitlimit erreicht – Test abgebrochen")
		quit(3))
