extends Node
## Gesamtdurchlauf: startet die echte Hauptszene, beginnt ein neues Spiel und
## lässt den Autopiloten alle zehn Kampfräume und den Bosskampf spielen –
## inklusive Evolutionsauswahl, Zelltod/Neuversuch, Siegbildschirm und
## Bestenlisteneintrag. Nach drei Toden in einem Raum hilft der Test mit
## Unverwundbarkeit nach (damit der Lauf endet), meldet das aber.
##
##   Godot --headless --fixed-fps 60 --path . --script res://tests/runner.gd -- res://tests/full_run_test.gd 900

const Autopilot := preload("res://tests/autopilot.gd")

var main: Node
var ap = Autopilot.new(7)
var frames := 0
var room_frames := 0
var last_room := -1
var deaths_in_room := 0
var report: Array[String] = []
var fails := 0
var finished := false
var assisted := false
var room_obj: Room = null
var room_stats: Dictionary = {}
var taken: Dictionary = {}        ## Treffer am Spieler je Raum, nach Angreifer/Angriff


func _ready() -> void:
	SaveData.scores = []
	SaveData.clear_run()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	_go.call_deferred()


func _go() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	# Titel -> Menü -> Neues Spiel (über die App-Hülle, wie ein Spieler)
	main.show_menu()
	await get_tree().process_frame
	var run := RunState.create("Testzelle", 2, 1)
	main.start_game(run)
	main.game.autopilot = ap.drive


func _physics_process(_delta: float) -> void:
	if finished or main == null or main.game == null:
		return
	var g: Game = main.game
	frames += 1
	if g.run == null:
		return
	if g.run.room_index != last_room:
		if last_room >= 0:
			_merge_stats()
			room_stats = {}
			report.append("Raum %2d: %5.1f s, Tode %d%s  Treffer: %s" % [last_room + 1, room_frames / 60.0, deaths_in_room, " (mit Hilfe)" if assisted else "", taken])
			taken = {}
		last_room = g.run.room_index
		room_frames = 0
		deaths_in_room = 0
		assisted = false
	room_frames += 1
	if g.room != room_obj:
		_merge_stats()
		room_obj = g.room
		room_stats = g.room.stats if g.room else {}
	if g.player and deaths_in_room >= 3:
		g.player.god_mode = true
		assisted = true
	# Überlagerungen bedienen
	if g.overlay is EvolutionScreen and room_frames % 30 == 0:
		var ev := g.overlay as EvolutionScreen
		print("  Evolution nach Raum %d: Auswahl %s -> %s" % [g.run.room_index + 1, ev.choices, ev.choices[0]])
		ev.chosen.emit(ev.choices[0])
	elif g.overlay is DeathScreen and room_frames % 30 == 0:
		deaths_in_room += 1
		print("  Zelltod in Raum %d (Tod Nr. %d)" % [g.run.room_index + 1, deaths_in_room])
		(g.overlay as DeathScreen).retry.emit()
	elif g.state == "victory":
		_merge_stats()
		room_stats = {}
		report.append("Raum %2d: %5.1f s, Tode %d%s  Treffer: %s" % [last_room + 1, room_frames / 60.0, deaths_in_room, " (mit Hilfe)" if assisted else "", taken])
		_finish(g)
		return
	if room_frames > 60 * 60 * 6:
		printerr("  FEHLER Raum %d nach 6 Minuten nicht geschafft (Gegner übrig: %d)" % [g.run.room_index + 1, g.room.alive_enemies()])
		fails += 1
		_finish(g)


func _merge_stats() -> void:
	var tb: Dictionary = room_stats.get("taken_by", {})
	for k in tb:
		taken[k] = int(taken.get(k, 0)) + int(tb[k])
	if room_stats.has("taken_by"):
		room_stats["taken_by"] = {}


func _finish(g: Game) -> void:
	finished = true
	print("== Gesamtdurchlauf ==")
	for l in report:
		print("  ", l)
	print("  Spielzeit %s, Tode %d, Siege: %s, Mutationen %s" % [SaveData.format_time(g.run.time), g.run.deaths, g.state == "victory", g.run.mutations])
	print("  Immungedächtnis ", g.run.memory)
	var ok := g.state == "victory" and SaveData.scores.size() == 1 and not SaveData.has_run()
	if not ok:
		fails += 1
		printerr("  FEHLER Sieg/Bestenliste/Spielstand nicht wie erwartet (Zustand %s, Einträge %d)" % [g.state, SaveData.scores.size()])
	else:
		print("  ok    Sieg erreicht, Bestenlisteneintrag gespeichert, Spielstand gelöscht")
	print("Ergebnis: %s" % ("bestanden" if fails == 0 else "%d Fehler" % fails))
	get_tree().quit(0 if fails == 0 else 1)
