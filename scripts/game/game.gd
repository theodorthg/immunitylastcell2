class_name Game
extends Node
## Ein Durchlauf (Partie): steuert Räume, Überblendungen, Spielzeit, Tod und
## Neuversuch, Evolution zwischen den Räumen, Pause, Sieg und Bestenliste.
## main.gd (App-Hülle) erzeugt Game und reagiert nur auf seine Signale.

signal quit_to_menu
signal open_leaderboard

var run: RunState
var room: Room
var player: Player
var state := "transition"     ## play, pause, evolution, dead, victory, transition
var world: Node2D
var ui: CanvasLayer
var hud: Hud
var touch: TouchControls
var overlay_layer: CanvasLayer
var overlay: Control
var fade: ColorRect
var last_device := "kb"
var autopilot: Callable       ## Tests/Aufnahmen: wird vor jedem Raum-Schritt aufgerufen
var persist := true           ## false im Messmodus: weder Spielstand noch Bestenliste schreiben
var victory_t := -1.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = Node2D.new()
	add_child(world)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud = Hud.new()
	hud.game = self
	hud.theme = UiTheme.get_theme()
	hud.pause_pressed.connect(toggle_pause)
	ui.add_child(hud)
	var tl := CanvasLayer.new()
	tl.layer = 11
	add_child(tl)
	touch = TouchControls.new()
	touch.pause_pressed.connect(toggle_pause)
	tl.add_child(touch)
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 20
	add_child(overlay_layer)
	var fl := CanvasLayer.new()
	fl.layer = 30
	add_child(fl)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(fade)
	if DisplayServer.is_touchscreen_available():
		last_device = "touch"
	_update_touch_visibility()


func start(p_run: RunState) -> void:
	run = p_run
	rng.seed = run.seed_v + run.room_index * 101
	_enter_room(run.room_index)


# ---------------------------------------------------------------------------
# Räume
# ---------------------------------------------------------------------------
func _enter_room(i: int) -> void:
	state = "transition"
	run.room_index = i
	_save_run()
	if room:
		room.queue_free()
		room = null
	player = Player.new()
	player.apply_run(run)
	player.reset_for_room()
	room = Room.new()
	world.add_child(room)
	room.build(i, run, player)
	room.exited.connect(_on_room_exited)
	room.player_died.connect(_on_player_died)
	room.boss_awake.connect(func(b: Enemy) -> void:
		hud.boss = b
		hud.boss_lag = 1.0
		Audio.play_music("boss"))
	room.boss_defeated.connect(_on_boss_defeated)
	room.message.connect(func(t: String, c: Color) -> void: hud.show_message(t, c))
	hud.boss = null
	var def := room.def
	hud.show_title(UiTheme.roman(i + 1) if i != RoomData.BOSS_ROOM else "Finale", str(def["name"]))
	var hint := _hint_text(str(def.get("hint", "")))
	if hint != "":
		hud.show_hint(hint, 11.0)
	if i == RoomData.BOSS_ROOM:
		Audio.stop_music(1.5)
	else:
		Audio.play_music("level")
	_fade_in()
	state = "play"


func _on_room_exited() -> void:
	state = "transition"
	_fade_out(func() -> void:
		_show_evolution())


func _on_player_died() -> void:
	run.deaths += 1
	state = "dead"
	_save_run()
	var ds := DeathScreen.new()
	ds.killer = room.last_hit_by
	_show_overlay(ds, func(o: Control) -> void:
		(o as DeathScreen).retry.connect(func() -> void:
			_close_overlay()
			_fade_out(func() -> void: _enter_room(run.room_index)))
		(o as DeathScreen).menu.connect(_quit))


func _on_boss_defeated() -> void:
	victory_t = 3.2
	Audio.stop_music(2.0)


func _show_evolution() -> void:
	state = "evolution"
	var ev := EvolutionScreen.new()
	ev.run = run
	ev.choices = Evolution.roll_choices(run.mutations, 3, rng)
	_show_overlay(ev, func(o: Control) -> void:
		(o as EvolutionScreen).chosen.connect(func(id: String) -> void:
			run.add_mutation(id)
			Audio.play("evolve")
			_close_overlay()
			_enter_room(run.room_index + 1)))
	fade.color.a = 0.0


func _victory() -> void:
	state = "victory"
	Audio.play("victory")
	var entry := {
		"name": run.player_name, "color": run.color_index, "time": run.time, "deaths": run.deaths,
		"difficulty": run.difficulty, "kills": run.kills, "date": Time.get_date_string_from_system(),
	}
	var rank := 0
	if persist:
		rank = SaveData.add_score(entry)
		SaveData.clear_run()
	var v := VictoryScreen.new()
	v.run = run
	v.rank = rank
	_show_overlay(v, func(o: Control) -> void:
		(o as VictoryScreen).leaderboard.connect(func() -> void: open_leaderboard.emit())
		(o as VictoryScreen).menu.connect(func() -> void: quit_to_menu.emit()))
	Audio.play_music("menu")


# ---------------------------------------------------------------------------
# Schleife
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if room == null:
		return
	if state == "play" or state == "dead":
		if autopilot.is_valid():
			autopilot.call(self)
		room.step(delta)
		if state == "play" and not player.dead:
			run.time += delta
	if victory_t > 0.0:
		victory_t -= delta
		if victory_t <= 0.0:
			_victory()


## Alle Eingaben (auch solche, die später als Aktion weitergereicht werden)
## landen im Ereignis-Puffer der Figur, bevor UI oder Physik sie sehen.
func _input(event: InputEvent) -> void:
	if state == "play" and player != null:
		player.ctrl.feed(event)


func _unhandled_input(event: InputEvent) -> void:
	# Eingabegerät merken (für Hinweistexte und Touch-Overlay)
	if event is InputEventScreenTouch:
		_set_device("touch")
	elif event is InputEventKey and event.is_pressed():
		_set_device("kb")
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_set_device("pad")
	# Maus -> Aktionen (nur echte Maus, nicht vom Touch emulierte Ereignisse)
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and state == "play":
		var mb := event as InputEventMouseButton
		var action := ""
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				action = "attack"
			MOUSE_BUTTON_RIGHT:
				action = "block"
			MOUSE_BUTTON_MIDDLE:
				action = "dodge"
			MOUSE_BUTTON_XBUTTON1:
				action = "skill1"
			MOUSE_BUTTON_XBUTTON2:
				action = "skill2"
		if action != "":
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = mb.pressed
			ev.strength = 1.0 if mb.pressed else 0.0
			Input.parse_input_event(ev)
			_set_device("kb")
			get_viewport().set_input_as_handled()
	if event.is_action_pressed("pause") and (state == "play" or state == "pause"):
		get_viewport().set_input_as_handled()
		toggle_pause()


func _set_device(d: String) -> void:
	if d != last_device:
		last_device = d
		_update_touch_visibility()


func _update_touch_visibility() -> void:
	var show := false
	match Settings.touch_mode:
		0:
			show = last_device == "touch"
		1:
			show = true
	touch.visible = show and state == "play"
	hud.pause_btn.visible = not touch.visible and state == "play"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and run != null and state != "victory":
		_save_run()
	# Fokusverlust (Tab gewechselt, App im Hintergrund): Tasten lösen und
	# pausieren, damit keine „hängende“ Taste die Figur weiterlaufen lässt.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and autopilot.is_null():
		for a in Settings.ACTIONS:
			Input.action_release(a)
		if player:
			player.ctrl.reset()
		toggle_pause()


# ---------------------------------------------------------------------------
# Pause / Overlays
# ---------------------------------------------------------------------------
func toggle_pause() -> void:
	if state == "play":
		state = "pause"
		touch.release_all()
		var pm := PauseMenu.new()
		_show_overlay(pm, func(o: Control) -> void:
			var p := o as PauseMenu
			p.resume.connect(toggle_pause)
			p.restart.connect(func() -> void:
				_close_overlay()
				_fade_out(func() -> void: _enter_room(run.room_index)))
			p.menu.connect(_quit))
	elif state == "pause":
		_close_overlay()
		state = "play"
	_update_touch_visibility()


func _quit() -> void:
	_save_run()
	quit_to_menu.emit()


func _show_overlay(o: Control, setup: Callable) -> void:
	_close_overlay()
	overlay = o
	o.theme = UiTheme.get_theme()
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_layer.add_child(o)
	setup.call(o)
	touch.release_all()
	_update_touch_visibility()


func _close_overlay() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null
	_update_touch_visibility()


func _fade_out(then: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.45)
	tw.tween_callback(then)


func _fade_in() -> void:
	fade.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.6)
	_update_touch_visibility()


# ---------------------------------------------------------------------------
# Hinweistexte (passend zum zuletzt benutzten Eingabegerät)
# ---------------------------------------------------------------------------
func key_label(action: String) -> String:
	match last_device:
		"touch":
			return {"move": "Stick links", "jump": "Sprung", "attack": "Hieb", "block": "Block", "dodge": "Rolle",
				"skill1": "Puls", "skill2": "Anti", "heal": "Heil"}.get(action, action)
		"pad":
			return {"move": "D-Pad/Stick", "jump": "A", "attack": "X", "block": "LB/L2", "dodge": "B",
				"skill1": "Y", "skill2": "RB", "heal": "Select/R2"}.get(action, action)
	match action:
		"move":
			return "%s/%s" % [Settings.hint("move_left"), Settings.hint("move_right")]
		"attack":
			return Settings.hint("attack") + " / Linksklick"
		"block":
			return Settings.hint("block") + " / Rechtsklick"
		"dodge":
			return Settings.hint("dodge") + " / Mittelklick"
	return Settings.hint(action)


func _hint_text(id: String) -> String:
	match id:
		"intro":
			return "Bewegen: %s   ·   Springen: %s   ·   Angriff: %s (3er-Kombo)\nAusweichrolle: %s – unverwundbar, rollt sogar durch Bakterien hindurch" % [
				key_label("move"), key_label("jump"), key_label("attack"), key_label("dodge")]
		"block":
			return "Blocken: %s – hält jeden blockbaren Angriff von vorn ab (kostet Ausdauer)\nIm letzten Moment blocken = Parade: Der Gegner taumelt, dein nächster Hieb ist kritisch" % key_label("block")
		"dodge":
			return "Spirillen sind flink: Springe über Bakterien hinweg (%s)\noder rolle mit %s durch sie hindurch." % [key_label("jump"), key_label("dodge")]
		"skills":
			return "Fähigkeiten kosten ATP: Zytokin-Puls %s  ·  Antikörper-Wurf %s\nZellreparatur %s heilt 40 %% – die Ladungen füllen sich in jedem Raum neu." % [
				key_label("skill1"), key_label("skill2"), key_label("heal")]
		"brute":
			return "ROT leuchtende Angriffe (!) sind nicht blockbar – ausweichen oder springen!\nDer Koloss stampft Schockwellen über den Boden."
		"elite":
			return "Resistente Stämme (violette Aura) sind zäher.\nDein Immungedächtnis wächst mit jedem besiegten Bakterium derselben Art."
		"boss":
			return "Prallt Septikors Sturmangriff gegen die Wand, ist er benommen – greif an!"
	return ""


func _save_run() -> void:
	if persist:
		SaveData.save_run(run.to_dict())
