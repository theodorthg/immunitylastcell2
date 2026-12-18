extends Node
## App-Hülle: Titelbild, Hauptmenü, Einstellungen, Bestenliste, Zellerschaffung
## und Start/Ende einer Partie (Game). Kennt keine Spielregeln (docs/adr/0005).

var ui: CanvasLayer
var art: IntroArt
var art_overlay: Control
var screen: Control
var game: Game
var prompt: Label
var on_title := false
var title_t := 0.0


func _ready() -> void:
	get_tree().root.theme = UiTheme.get_theme()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	art = IntroArt.new()
	ui.add_child(art)
	art_overlay = art.make_overlay()
	ui.add_child(art_overlay)
	var perf := PerfOverlay.new()
	add_child(perf)
	get_tree().set_auto_accept_quit(false)
	show_title()
	if perf.start_room >= 0:
		var r := RunState.create("Messung", 0, 1)
		r.room_index = perf.start_room
		start_game(r, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if game:
			game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
		Settings.save_settings()
		get_tree().quit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and (event as InputEventKey).keycode == KEY_F11:
		if not OS.has_feature("web") and not Settings.is_mobile():
			Settings.fullscreen = not Settings.fullscreen
			Settings.apply_window()
			Settings.save_settings()
	if on_title and title_t > 0.4 and _is_any_press(event):
		get_viewport().set_input_as_handled()
		on_title = false
		Audio.play("ui_select")
		show_menu()


func _is_any_press(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch:
		return event.is_pressed()
	return false


func _process(delta: float) -> void:
	if on_title:
		title_t += delta
		if prompt:
			prompt.modulate.a = 0.45 + 0.55 * absf(sin(title_t * 2.2))


func _set_screen(s: Control) -> void:
	# Jeder Bildschirmwechsel beendet den Titelmodus („beliebige Taste“),
	# sonst baut ein Druck auf A das Menü neu auf, statt zu bestätigen.
	on_title = false
	if screen and is_instance_valid(screen):
		screen.queue_free()
	screen = s
	if prompt:
		prompt.queue_free()
		prompt = null
	if s:
		ui.add_child(s)


func _show_art(dim: float, title: bool) -> void:
	art.visible = true
	art_overlay.visible = true
	art.dim = dim
	art.show_title = title
	art.set_hero_color(Settings.player_color())


# ---------------------------------------------------------------------------
# Bildschirme
# ---------------------------------------------------------------------------
func show_title() -> void:
	_set_screen(null)
	_show_art(0.0, true)
	on_title = true
	title_t = 0.0
	prompt = UiTheme.label("Tippe oder drücke eine Taste", 26, Gfx.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.position = Vector2(-300, -50)
	prompt.size = Vector2(600, 40)
	prompt.add_theme_constant_override("outline_size", 8)
	ui.add_child(prompt)
	Audio.play_music("menu")


func show_menu() -> void:
	_show_art(0.35, true)
	var m := MainMenu.new()
	m.continue_game.connect(continue_game)
	m.new_game.connect(show_character)
	m.open_settings.connect(show_settings)
	m.open_leaderboard.connect(show_leaderboard)
	m.quit_game.connect(func() -> void:
		Settings.save_settings()
		get_tree().quit())
	_set_screen(m)
	Audio.play_music("menu")


func show_settings() -> void:
	_show_art(0.35, false)
	var s := SettingsScreen.new()
	s.back.connect(show_menu)
	_set_screen(s)


func show_leaderboard() -> void:
	if game:
		_end_game()
	_show_art(0.35, false)
	var l := LeaderboardScreen.new()
	l.back.connect(show_menu)
	_set_screen(l)


func show_character() -> void:
	_show_art(0.5, false)
	var c := CharacterScreen.new()
	c.back.connect(show_menu)
	c.start.connect(start_game)
	_set_screen(c)


func continue_game() -> void:
	var d := SaveData.load_run()
	if d.is_empty():
		show_menu()
		return
	start_game(RunState.from_dict(d))


func start_game(run: RunState, persist := true) -> void:
	_set_screen(null)
	art.visible = false
	art_overlay.visible = false
	game = Game.new()
	game.persist = persist
	add_child(game)
	game.quit_to_menu.connect(func() -> void:
		_end_game()
		show_menu())
	game.open_leaderboard.connect(show_leaderboard)
	game.start(run)


func _end_game() -> void:
	if game:
		game.queue_free()
		game = null
