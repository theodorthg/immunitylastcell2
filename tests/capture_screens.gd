extends Node
## Erstellt die Screenshots für Doku und Präsentation aus echten Spielszenen
## (mit Grafik, nicht headless). Der Autopilot spielt, das Skript wartet auf
## passende Momente (Block, Rolle, Schockwelle, Boss …) und speichert PNGs.
##
##   Godot --path . --resolution 1280x720 --script res://tests/runner.gd -- res://tests/capture_screens.gd 600
##   (CAPTURE_ONLY=einstellungen: nur Titel, Menü und Einstellungs-Reiter)

const Autopilot := preload("res://tests/autopilot.gd")
const OUT := "res://docs/media/screens"

var main: Node
var ap = Autopilot.new(3)


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Settings.touch_mode = 2
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	_go.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Wartet, bis cond() wahr ist (höchstens max_frames). Gibt zurück, ob es klappte.
func until(cond: Callable, max_frames := 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return false


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT).path_join(name + ".png")
	img.save_png(path)
	print("  Bild ", name, "  ", img.get_size())


func run_at(room: int, muts: Array = []) -> Game:
	var r := RunState.create("Leukos", 0, 1)
	r.room_index = room
	for m in muts:
		r.add_mutation(m)
	for k in ["coccus", "bacillus", "spirillum"]:
		r.memory[k] = 3 + room
	main._end_game()
	main.start_game(r)
	var g: Game = main.game
	g.autopilot = ap.drive
	return g


func _go() -> void:
	await frames(100)
	await shot("01_titel")
	main.show_menu()
	await frames(40)
	await shot("02_hauptmenue")
	main.show_character()
	await frames(40)
	await shot("03_charakter")
	main.show_settings()
	await frames(10)
	var tabs: TabContainer = main.screen.find_children("*", "TabContainer", true, false)[0]
	tabs.current_tab = 2
	await frames(20)
	await shot("04_einstellungen_tastatur")
	tabs.current_tab = 0
	await frames(10)
	await shot("04b_einstellungen_audio")
	# Gamepad im Nintendo-Layout (wie auf dem Anbernic RG552), danach Maus
	Settings.set_pad_layout(1)
	main.show_settings()
	await frames(10)
	tabs = main.screen.find_children("*", "TabContainer", true, false)[0]
	tabs.current_tab = 4
	await frames(20)
	await shot("04c_einstellungen_gamepad")
	tabs.current_tab = 5
	await frames(20)
	await shot("04d_einstellungen_maus")
	Settings.set_pad_layout(0)
	if OS.get_environment("CAPTURE_ONLY") == "einstellungen":
		get_tree().quit()
		return
	SaveData.scores = [
		{"name": "Leukos", "color": 0, "time": 1462.3, "deaths": 4, "difficulty": 1, "kills": 96, "date": "2026-12-18"},
		{"name": "Phago", "color": 3, "time": 1580.9, "deaths": 7, "difficulty": 1, "kills": 101, "date": "2026-12-17"},
		{"name": "Monozyt", "color": 6, "time": 1720.4, "deaths": 2, "difficulty": 2, "kills": 92, "date": "2026-12-16"},
		{"name": "Granula", "color": 1, "time": 2104.0, "deaths": 11, "difficulty": 0, "kills": 99, "date": "2026-12-15"},
	]
	main.show_leaderboard()
	await frames(30)
	await shot("05_bestenliste")

	# Raum I: erste Begegnung
	var g := run_at(0)
	await frames(150)
	await shot("06_raum1_titel")
	await until(func() -> bool: return g.player.cur_attack != null and g.player.attack_phase() == "active", 900)
	await shot("07_nahkampf")

	# Raum II: Block und Parade
	g = run_at(1, ["burst"])
	await frames(30)
	ap.parry_bias = 0.0
	if await until(func() -> bool: return g.player.blocking and g.room.stats["blocks"] > 0 or _enemy_attacking(g) and g.player.blocking, 1500):
		await shot("08_block")
	# Parade gezielt herbeiführen: stehen bleiben, Deckung erst kurz vor dem Treffer heben
	g = run_at(1)
	g.autopilot = _drive_parry
	if await until(func() -> bool: return g.player.parry_flash > 0.28, 2400):
		await frames(2)
		await shot("09_parade")

	# Raum III: Spirillen – Rolle durch Gegner
	g = run_at(2, ["burst", "mitochondria"])
	g.autopilot = _drive_dodge
	await frames(30)
	if await until(func() -> bool: return g.player.state == "dodge" and _overlaps_enemy(g), 2400):
		await shot("10_ausweichrolle")
	g.autopilot = ap.drive

	# Raum IV: Geißel-Speier – Fernkampf
	g = run_at(3, ["burst", "mitochondria", "repair"])
	await frames(30)
	if await until(func() -> bool: return _has_proj(g, "toxin") or _has_proj(g, "antibody"), 2400):
		await frames(6)
		await shot("11_toxin_antikoerper")

	# Raum V: Koloss – roter, nicht blockbarer Angriff und Schockwelle
	g = run_at(4, ["burst", "mitochondria", "repair", "cellwall"])
	await frames(30)
	if await until(func() -> bool: return _telegraph(g, "slam"), 3000):
		await shot("12_koloss_warnung")
	if await until(func() -> bool: return _has_proj(g, "shockwave") and not g.player.on_floor, 1200):
		await shot("13_schockwelle_sprung")
	Settings.show_hitboxes = true
	await frames(20)
	if await until(func() -> bool: return g.player.cur_attack != null and g.player.attack_phase() == "active", 600):
		await shot("14_hitboxen")
	Settings.show_hitboxes = false

	# Pause
	g.toggle_pause()
	await frames(20)
	await shot("15_pause")
	g.toggle_pause()

	# Evolution
	g._show_evolution()
	await frames(40)
	await shot("16_evolution")

	# späte Räume
	g = run_at(7, ["burst", "mitochondria", "repair", "cellwall", "flagellum", "lysosome", "opsonin"])
	await frames(400)
	await shot("17_lunge")
	g = run_at(9, ["burst", "mitochondria", "repair", "cellwall", "flagellum", "lysosome", "opsonin", "complement", "interferon"])
	await frames(420)
	await shot("18_nekrose")

	# Boss
	g = run_at(10, ["burst", "mitochondria", "repair", "cellwall", "flagellum", "lysosome", "opsonin", "complement", "interferon", "membrane"])
	await until(func() -> bool: return g.room.boss != null and g.room.boss.awake, 900)
	await frames(120)
	await shot("19_boss")
	if await until(func() -> bool: return _has_proj(g, "rain") or _has_proj(g, "spike"), 2400):
		await frames(20)
		await shot("20_boss_angriff")
	if await until(func() -> bool: return _telegraph(g, "charge"), 2400):
		await shot("21_boss_ansturm")

	# Touch-Steuerung
	Settings.touch_mode = 1
	g._update_touch_visibility()
	await frames(20)
	await shot("22_touch")
	Settings.touch_mode = 2
	g._update_touch_visibility()

	# Zelltod
	g.player.god_mode = false
	g.player.hp = 0.0
	g.player.die()
	await until(func() -> bool: return g.overlay is DeathScreen, 400)
	await frames(120)
	await shot("23_zelltod")
	(g.overlay as DeathScreen).retry.emit()
	await frames(60)
	g._victory()
	await frames(150)
	await shot("24_sieg")
	print("Fertig.")
	get_tree().quit(0)


## Scripted: zum nächsten Gegner laufen, nicht angreifen, Deckung erst
## 0,1 s vor dem Treffer heben (Paradefenster 0,2 s).
func _drive_parry(g: Game) -> void:
	var p := g.player
	var c := p.ctrl
	c.human = false
	c.move = 0.0
	c.block_held = false
	var e := _nearest_enemy(g)
	if e == null:
		c.move = 1.0
		return
	var dx := e.position.x - p.position.x
	if e.cur_attack != null and e.cur_attack.blockable and e.cur_attack.parryable:
		var left := e.cur_attack.startup - e.atk_t
		if int(signf(dx)) != p.facing:
			c.move = signf(dx) * 0.05
		c.block_held = left < 0.1
		return
	if absf(dx) > 110.0:
		c.move = signf(dx)


## Scripted: Abstand halten und kurz vor dem Treffer durch den Gegner rollen.
func _drive_dodge(g: Game) -> void:
	var p := g.player
	var c := p.ctrl
	c.human = false
	c.move = 0.0
	c.block_held = false
	var e := _nearest_enemy(g)
	if e == null:
		c.move = 1.0
		return
	var dx := e.position.x - p.position.x
	if e.cur_attack != null:
		var left := e.cur_attack.startup - e.atk_t
		if left < 0.15 and p.state == "free" and absf(dx) < 200.0:
			c.move = signf(dx)
			c.dodge_pressed = true
		return
	if absf(dx) > 130.0:
		c.move = signf(dx)


func _nearest_enemy(g: Game) -> Enemy:
	var best: Enemy = null
	for e in g.room.enemies:
		if not e.dead and (best == null or absf(e.position.x - g.player.position.x) < absf(best.position.x - g.player.position.x)):
			best = e
	return best


func _enemy_attacking(g: Game) -> bool:
	for e in g.room.enemies:
		if not e.dead and e.cur_attack != null and e.attack_phase() == "active":
			return true
	return false


func _overlaps_enemy(g: Game) -> bool:
	for e in g.room.enemies:
		if not e.dead and e.body_rect().intersects(g.player.body_rect()):
			return true
	return false


func _has_proj(g: Game, kind: String) -> bool:
	for p in g.room.projectiles:
		if p.kind == kind and not p.dead:
			return true
	return false


func _telegraph(g: Game, tag: String) -> bool:
	for e in g.room.enemies:
		if not e.dead and e.cur_attack != null and e.cur_attack.tag == tag and e.attack_phase() == "startup" and e.phase_progress() > 0.55:
			return true
	return false
