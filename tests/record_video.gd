extends Node
## Nimmt mit Godots Movie Writer ein kurzes Video der wichtigsten Spielsituationen
## auf (Menü, Nahkampf, Parade, Ausweichrolle, Koloss, Evolution, Boss, Sieg).
## Gespielt wird vom Autopilot, für Parade und Rolle von kleinen Skript-Steuerungen.
##
##   Godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie build/video.avi \
##         --script res://tests/runner.gd -- res://tests/record_video.gd 900
##   ffmpeg -i build/video.avi -c:v libx264 -crf 24 -c:a aac docs/media/spieldurchlauf.mp4

const Autopilot := preload("res://tests/autopilot.gd")
const Capture := preload("res://tests/capture_screens.gd")

var main: Node
var ap = Autopilot.new(7)
var cap: Node          ## nur für die Skript-Steuerungen (Parade/Rolle) aus capture_screens.gd
var caption: Label


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	Settings.touch_mode = 2
	Settings.show_fps = false
	cap = Capture.new()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var layer := CanvasLayer.new()
	layer.layer = 120
	caption = Label.new()
	caption.add_theme_font_override("font", Gfx.font_title(true))
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Gfx.GOLD)
	caption.add_theme_constant_override("outline_size", 8)
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	caption.position = Vector2(36, 586)
	layer.add_child(caption)
	get_tree().root.add_child.call_deferred(layer)
	_go.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func until(cond: Callable, max_frames := 900) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


## Bildunterschrift; im Bosskampf höher, damit sie die Boss-Leiste nicht verdeckt.
func say(text: String, y := 672.0) -> void:
	caption.text = text
	caption.position.y = y


func run_at(room: int, muts: Array = [], pilot: Callable = Callable()) -> Game:
	var r := RunState.create("Leukos", 0, 1)
	r.room_index = room
	for m in muts:
		r.add_mutation(m)
	for k in ["coccus", "bacillus", "spirillum"]:
		r.memory[k] = 3 + room
	main._end_game()
	main.start_game(r, false)
	var g: Game = main.game
	g.autopilot = pilot if pilot.is_valid() else ap.drive
	return g


func _go() -> void:
	await frames(20)
	say("")
	await frames(110)
	main.show_menu()
	await frames(60)
	main.show_character()
	say("Zelle erschaffen: Name und Membranfarbe")
	await frames(90)

	say("Raum I – Nahkampf mit 3er-Kombo")
	var g := run_at(0)
	g.player.god_mode = true
	await frames(330)

	say("Parade – Block im letzten Moment")
	g = run_at(1, [], cap._drive_parry)
	g.player.god_mode = true
	if await until(func() -> bool: return g.player.parry_flash > 0.28, 600):
		await frames(45)
	say("Block – kein Schaden, nur Ausdauer")
	g.autopilot = ap.drive
	ap.parry_bias = 0.0
	await frames(150)
	ap.parry_bias = 0.35

	say("Ausweichrolle – unverwundbar durch den Gegner hindurch")
	g = run_at(2, ["burst", "mitochondria"], cap._drive_dodge)
	g.player.god_mode = true
	if await until(func() -> bool: return g.player.state == "dodge" and cap._overlaps_enemy(g), 900):
		await frames(40)
	g.autopilot = ap.drive
	await frames(60)

	say("Geißel-Speier – Toxin parieren, Antikörper werfen")
	g = run_at(3, ["burst", "mitochondria", "repair"])
	g.player.god_mode = true
	await frames(240)

	say("Streptokokken-Koloss – roter Angriff: springen statt blocken")
	g = run_at(4, ["burst", "mitochondria", "repair", "cellwall"])
	g.player.god_mode = true
	if await until(func() -> bool: return cap._has_proj(g, "shockwave") and not g.player.on_floor, 1200):
		await frames(45)
	await frames(60)

	say("Evolution – die Zelle teilt sich und mutiert")
	g._show_evolution()
	await frames(150)

	say("Bronchialtiefe – resistente Stämme")
	g = run_at(7, ["burst", "mitochondria", "repair", "cellwall", "flagellum", "lysosome", "opsonin"])
	g.player.god_mode = true
	await frames(270)

	say("Finale: Septikor, die resistente Mutterkolonie", 586.0)
	g = run_at(10, ["burst", "mitochondria", "repair", "cellwall", "flagellum", "lysosome", "opsonin", "complement", "interferon", "membrane"])
	g.player.god_mode = true
	await until(func() -> bool: return g.room.boss != null and g.room.boss.awake, 600)
	await frames(240)
	say("")
	await until(func() -> bool: return cap._has_proj(g, "rain") or cap._has_proj(g, "spike"), 900)
	await frames(240)
	g._victory()
	await frames(150)
	get_tree().quit()
