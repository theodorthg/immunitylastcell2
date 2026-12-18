extends Node
## Eingabetest mit ECHTEN Ereignissen (InputEventKey / InputEventMouseButton
## über Input.parse_input_event), also derselbe Weg wie Tastatur und Maus im
## Spiel. Prüft, dass keine Tastendrücke verschluckt werden:
##  - Tippen kürzer als ein Frame (Drücken und Loslassen im selben Frame)
##  - Drücken während eines Treffer-Stopps (Hitstop)
##  - schnelle Kombo-Folgen, Sprung-Tippen, gehaltene Tasten, Maustasten
##  - Dauerfeuer: 200 zufällig getaktete Drücke, jeder muss ankommen

var main: Node
var g: Game
var fails := 0
var passes := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	_go.call_deferred()


func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  ok    ", msg)
	else:
		fails += 1
		printerr("  FEHLER ", msg)


func phys(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame


func key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


## Drücken und Loslassen ohne Frame dazwischen (sehr kurzes Antippen).
func tap(code: Key) -> void:
	key(code, true)
	key(code, false)


func click(button: MouseButton) -> void:
	for p in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = p
		ev.device = 0
		Input.parse_input_event(ev)


## Gamepad-Taste drücken, `hold` Physikschritte halten, loslassen.
func pad_tap(b: JoyButton, hold := 1) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 1
	e.button_index = b
	e.pressed = true
	Input.parse_input_event(e)
	await phys(hold)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await phys(2)


func fresh_room() -> Player:
	var r := RunState.create("Eingabe", 0, 1)
	main._end_game()
	main.start_game(r)
	g = main.game
	await phys(30)
	# Gegner aus dem Weg, damit nichts dazwischenkommt
	for e in g.room.enemies:
		e.position.x = g.room.width - 200.0
		e.awake = false
	g.player.position.x = 400.0
	g.player.stamina = g.player.max_stamina
	await phys(5)
	return g.player


func _go() -> void:
	await get_tree().process_frame
	Input.use_accumulated_input = false
	# Standardbelegung erzwingen (die Testdatei könnte Reste früherer Läufe enthalten)
	Settings.pad_layout = 0
	Settings.reset_keys()
	Settings.reset_pad()
	Settings.reset_mouse()
	print("== Eingabe ohne Verluste ==")
	var p := await fresh_room()

	# 1) Angriff kürzer als ein Frame
	tap(KEY_J)
	await phys(2)
	check(p.state == "attack", "Kurzes Antippen von J (kürzer als 1 Frame) startet den Angriff")
	await phys(60)

	# 2) Sprung antippen
	var y0 := p.position.y
	tap(KEY_SPACE)
	await phys(8)
	check(p.position.y < y0 - 20.0, "Kurzes Antippen der Leertaste springt (%.0f px)" % (y0 - p.position.y))
	await phys(60)

	# 3) Ausweichen während eines Treffer-Stopps
	g.room.hitstop(0.15)
	await phys(2)
	tap(KEY_L)
	await phys(12)
	check(p.state == "dodge", "Ausweichen, gedrückt während des Treffer-Stopps, wird danach ausgeführt")
	await phys(50)

	# 4) Kombo: drei Drücke im Abstand von 14 Frames, mit Hitstop dazwischen
	var seen := {}
	for i in 3:
		tap(KEY_J)
		for f in 14:
			await phys()
			if p.cur_attack:
				seen[p.cur_attack.id] = true
			if f == 3:
				g.room.hitstop(0.08)  # simuliert Treffer-Stopp mitten in der Kombo
	for f in 40:
		await phys()
		if p.cur_attack:
			seen[p.cur_attack.id] = true
	check(seen.size() == 3, "Dreier-Kombo trotz Treffer-Stopps vollständig %s" % [seen.keys()])
	await phys(40)

	# 5) Gehaltene Taste: Laufen
	var x0 := p.position.x
	key(KEY_D, true)
	await phys(40)
	key(KEY_D, false)
	await phys(2)
	check(p.position.x - x0 > 150.0, "Gehaltenes D läuft nach rechts (%.0f px in 40 Frames)" % (p.position.x - x0))

	# 6) Block halten und loslassen
	key(KEY_K, true)
	await phys(3)
	var b1 := p.blocking
	key(KEY_K, false)
	await phys(2)
	check(b1 and not p.blocking, "K hält die Deckung und lässt sie beim Loslassen fallen")

	# 7) Maus: Linksklick = Angriff, Rechts gehalten = Block
	await phys(30)
	click(MOUSE_BUTTON_LEFT)
	await phys(2)
	check(p.state == "attack", "Linksklick greift an (auch als kurzer Klick)")
	await phys(60)

	# 8) Heilen per Taste H
	p.hp = 40.0
	tap(KEY_H)
	await phys(40)
	check(p.hp > 40.0, "H heilt (LP %.0f)" % p.hp)
	await phys(40)

	# 9) Gamepad: Taste X greift an, Trigger RT (analog, viele Ereignisse) = genau ein Druck
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_X
	jb.pressed = true
	Input.parse_input_event(jb)
	jb = jb.duplicate()
	jb.pressed = false
	Input.parse_input_event(jb)
	await phys(2)
	check(p.state == "attack", "Gamepad-Taste X greift an")
	await phys(60)
	var c0 := p.ctrl.presses_taken
	for v in [0.3, 0.6, 0.8, 1.0, 0.9, 1.0, 0.0]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = JOY_AXIS_TRIGGER_RIGHT
		jm.axis_value = v
		Input.parse_input_event(jm)
		await phys()
	await phys(3)
	check(p.ctrl.presses_taken - c0 == 1, "Analog-Trigger RT zählt als genau ein Druck (%d)" % (p.ctrl.presses_taken - c0))
	await phys(60)

	# 9b) Controller mit Gerätenummer ≠ 0 (eingebautes Pad eines Android-Handhelds,
	#     zweiter Controller): Tasten und Stick müssen genauso wirken.
	for dev in [1, 5]:
		jb = InputEventJoypadButton.new()
		jb.device = dev
		jb.button_index = JOY_BUTTON_B
		jb.pressed = true
		Input.parse_input_event(jb)
		jb = jb.duplicate()
		jb.pressed = false
		Input.parse_input_event(jb)
		await phys(2)
		check(p.state == "dodge", "Gamepad-Taste B von Gerät %d löst die Rolle aus" % dev)
		await phys(50)
	var y1 := p.position.y
	jb = InputEventJoypadButton.new()
	jb.device = 2
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	Input.parse_input_event(jb)
	await phys(6)
	jb = jb.duplicate()
	jb.pressed = false
	Input.parse_input_event(jb)
	check(p.position.y < y1 - 20.0, "Gamepad-Taste A von Gerät 2 springt")
	await phys(60)
	var x1 := p.position.x
	var st := InputEventJoypadMotion.new()
	st.device = 3
	st.axis = JOY_AXIS_LEFT_X
	st.axis_value = 1.0
	Input.parse_input_event(st)
	await phys(30)
	st = st.duplicate()
	st.axis_value = 0.0
	Input.parse_input_event(st)
	check(p.position.x - x1 > 100.0, "Linker Stick von Gerät 3 läuft (%.0f px)" % (p.position.x - x1))
	await phys(30)

	# 10) Touch-Overlay speist Aktionen ein (wie touch_controls.gd)
	for pr in [true, false]:
		var ae := InputEventAction.new()
		ae.action = "dodge"
		ae.pressed = pr
		Input.parse_input_event(ae)
	await phys(3)
	check(p.state == "dodge", "Touch-Taste Ausweichen (Aktionsereignis) löst die Rolle aus")
	await phys(60)

	# 11) Dauerfeuer: 200 Drücke zu zufälligen Zeitpunkten, teils im Hitstop,
	#    teils mehrere Drücke ohne Frame dazwischen. Jeder Druck muss die
	#    Figur erreichen (gezählt über den Puffer bzw. ausgelöste Aktionen).
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var sent := 0
	var start := p.ctrl.presses_taken
	for i in 200:
		var wait := rng.randi_range(0, 3)
		if rng.randf() < 0.3:
			g.room.hitstop(rng.randf_range(0.03, 0.12))
		tap(KEY_L if rng.randf() < 0.5 else KEY_J)
		sent += 1
		await phys(1 + wait)
		# Ein Treffer-Stopp darf den Druck nur verzögern, nicht verschlucken
		while g.room.hitstop_t > 0.0:
			await phys()
		await phys()
	var got := p.ctrl.presses_taken - start
	check(got == sent, "Dauerfeuer: %d von %d Drücken angekommen (keiner hängt im Puffer)" % [got, sent])

	# 11) Frei belegbares Gamepad: X und RB tauschen, Tausch statt Doppelbelegung
	print("== Umbelegung Gamepad / Maus ==")
	p = await fresh_room()
	Settings.rebind_pad("attack", 0, JOY_BUTTON_RIGHT_SHOULDER)
	check(int(Settings.pad["skill2"][0]) == JOY_BUTTON_X, "Doppelt belegte Gamepad-Taste wird getauscht (RB ↔ X)")
	await pad_tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(p.state == "attack", "Umbelegt: RB greift an")
	await phys(60)
	Settings.reset_pad()

	# 12) Layout Nintendo/Handheld: rechte Taste (Code 1, Aufdruck „A“) springt und bestätigt
	Settings.set_pad_layout(1)
	check(Settings.pad_name(JOY_BUTTON_B) == "A" and Settings.pad_name(JOY_BUTTON_A) == "B", "Nintendo-Layout beschriftet A rechts, B unten")
	var ok_accept := false
	for ev in InputMap.action_get_events("ui_accept"):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			ok_accept = true
	check(ok_accept, "Nintendo-Layout: Menü bestätigt mit der rechten Taste (Aufdruck A)")
	var y2 := p.position.y
	await pad_tap(JOY_BUTTON_B, 6)
	check(p.position.y < y2 - 20.0, "Nintendo-Layout: Aufdruck A (rechte Taste) springt")
	await phys(60)
	await pad_tap(JOY_BUTTON_A)
	check(p.state == "dodge", "Nintendo-Layout: Aufdruck B (untere Taste) rollt")
	await phys(60)
	Settings.set_pad_layout(0)
	check(int(Settings.pad["jump"][0]) == JOY_BUTTON_A, "Zurück auf Xbox-Layout: A unten springt wieder")

	# 13) Maus frei belegbar: Linksklick auf Ausweichen legt Angriff auf Mittelklick
	Settings.rebind_mouse("dodge", MOUSE_BUTTON_LEFT)
	check(int(Settings.mouse["attack"]) == MOUSE_BUTTON_MIDDLE, "Doppelt belegte Maustaste wird getauscht")
	click(MOUSE_BUTTON_LEFT)
	await phys(2)
	check(p.state == "dodge", "Umbelegt: Linksklick rollt")
	await phys(60)
	click(MOUSE_BUTTON_MIDDLE)
	await phys(2)
	check(p.state == "attack", "Umbelegt: Mittelklick greift an")
	await phys(60)
	Settings.reset_mouse()

	print("Ergebnis: %d bestanden, %d fehlgeschlagen" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)

