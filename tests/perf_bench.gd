extends Node
## Leistungsmessung mit echter Grafik (nicht headless, VSync aus): spielt
## ausgewählte Räume per Autopilot und misst Frame-Zeiten (Mittel, 95-%- und
## 99-%-Wert, Maximum), Skriptzeit und Draw-Calls. Vorher/Nachher-Vergleich
## für Optimierungen, Ergebnisse in docs/technik/leistung.md.
##
##   Godot --path . --resolution 1280x720 --script res://tests/runner.gd -- res://tests/perf_bench.gd 300

const Autopilot := preload("res://tests/autopilot.gd")
const ROOMS := [0, 4, 8, 9, 10]
const FRAMES := 600

var main: Node
var ap = Autopilot.new(5)


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Settings.touch_mode = 2
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	_go.call_deferred()


func _go() -> void:
	await get_tree().process_frame
	print("Gerät: ", RenderingServer.get_video_adapter_name(), " | ", OS.get_processor_name())
	print("Raum | Mittel ms | p95 ms | p99 ms | max ms | Draw-Calls | Gegner")
	for room in ROOMS:
		var r := RunState.create("Bench", 0, 1)
		r.room_index = room
		main._end_game()
		main.start_game(r)
		var g: Game = main.game
		g.autopilot = ap.drive
		for i in 90:
			await get_tree().process_frame
		g.player.god_mode = true
		var times: Array[float] = []
		var draws := 0.0
		var enemies := 0
		var last := Time.get_ticks_usec()
		for i in FRAMES:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			enemies = maxi(enemies, g.room.enemies.size())
		var sorted := times.duplicate()
		sorted.sort()
		var avg := 0.0
		for t in times:
			avg += t
		avg /= times.size()
		print("%4d | %9.2f | %6.2f | %6.2f | %6.2f | %10.0f | %d" % [room + 1, avg,
			sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)], sorted[-1],
			draws / FRAMES, enemies])
	get_tree().quit(0)
