extends Node
## UI-Rauchtest: öffnet über die echte Hauptszene nacheinander Titel, Menü,
## Einstellungen (alle Reiter), Bestenliste, Charaktererstellung, eine Partie
## mit Pause, Todes-, Evolutions- und Siegbildschirm. Fehler im Log
## (SCRIPT ERROR) lassen den Aufrufer (tools/run_tests) scheitern.

var main: Node
var fails := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	_go.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Simuliert einen Gamepad-Tastendruck (Gerät 1 wie ein eingebautes Handheld-Pad).
func pad(b: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 1
	e.button_index = b
	e.pressed = true
	Input.parse_input_event(e)
	await frames(3)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await frames(8)


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		fails += 1
		printerr("  FEHLER ", msg)


func _go() -> void:
	await frames(5)
	check(main.on_title, "Titelbild erscheint beim Start")
	main.show_menu()
	await frames(5)
	var menu: Control = main.screen
	check(menu is MainMenu, "Hauptmenü wird angezeigt")
	var texts: Array[String] = []
	for b in menu.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	for t in ["Spiel fortsetzen", "Neues Spiel", "Einstellungen", "Bestenliste"]:
		check(texts.has(t), "Menüpunkt „%s“ vorhanden" % t)
	var all_text := " ".join(texts)
	check(all_text.to_lower().find("demo") < 0, "Kein „Demo“ im Hauptmenü")
	check(texts.has("Beenden"), "Menüpunkt „Beenden“ vorhanden (außer im Browser)")

	# Nur mit dem Gamepad: A bestätigt, B geht zurück (Fehler auf dem RG552:
	# A wirkte nur auf dem Titelbild, weil ui_accept keine Gamepad-Taste hatte).
	for b in menu.find_children("*", "Button", true, false):
		if (b as Button).text == "Einstellungen":
			(b as Button).grab_focus()
	await pad(JOY_BUTTON_A)
	check(main.screen is SettingsScreen, "Gamepad A öffnet den fokussierten Menüpunkt")
	# Touch-Steuerung nur mit dem Gamepad abschalten: RB bis zum Reiter „Touch“,
	# A öffnet die Auswahl, D-Pad runter, A wählt.
	var st := main.screen as SettingsScreen
	var mode0 := Settings.touch_mode
	for i in 3:
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(st.tabs.get_tab_title(st.tabs.current_tab) == "Touch", "RB wechselt die Reiter (jetzt „%s“)" % st.tabs.get_tab_title(st.tabs.current_tab))
	var fo := get_viewport().gui_get_focus_owner()
	check(fo is OptionButton, "Nach dem Reiterwechsel hat die Touch-Auswahl den Fokus")
	if fo is OptionButton:
		(fo as OptionButton).select(0)
		await pad(JOY_BUTTON_A)
		await pad(JOY_BUTTON_DPAD_DOWN)
		await pad(JOY_BUTTON_DPAD_DOWN)
		await pad(JOY_BUTTON_A)
		check(Settings.touch_mode == 2, "Touch-Steuerung per Gamepad auf „Aus“ gestellt (Modus %d)" % Settings.touch_mode)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check(st.tabs.current_tab == 2, "LB wechselt zurück")
	# Gamepad-Umbelegung über die Oberfläche: Feld „Angriff/Taste 1“ wählen,
	# A startet die Erfassung, RB wird übernommen (A selbst darf nicht zählen).
	for i in 2:
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(st.tabs.get_tab_title(st.tabs.current_tab) == "Gamepad", "Reiter „Gamepad“ erreichbar")
	(st.key_buttons["pad:attack:0"] as Button).grab_focus()
	await pad(JOY_BUTTON_A)
	check(st.capture_action == "attack", "A startet die Erfassung für „Angriff“")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(int(Settings.pad["attack"][0]) == JOY_BUTTON_RIGHT_SHOULDER and st.capture_action == "", "Neue Gamepad-Taste übernommen (RB)")
	check((st.key_buttons["pad:attack:0"] as Button).text == "RB / R1", "Feld zeigt die neue Taste")
	(st.key_buttons["pad:skill1:0"] as Button).grab_focus()
	await pad(JOY_BUTTON_A)
	await get_tree().create_timer(SettingsScreen.CAPTURE_TIMEOUT_MS / 1000.0 + 0.5).timeout
	await frames(3)
	check(st.capture_action == "" and int(Settings.pad["skill1"][0]) == JOY_BUTTON_Y, "Erfassung bricht nach Wartezeit ohne Änderung ab")
	Settings.reset_pad()
	# Maus: Erfassung per Seitentaste
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(st.tabs.get_tab_title(st.tabs.current_tab) == "Maus", "Reiter „Maus“ erreichbar")
	(st.key_buttons["mouse:jump:0"] as Button).pressed.emit()
	var mev := InputEventMouseButton.new()
	mev.button_index = MOUSE_BUTTON_XBUTTON1
	mev.pressed = true
	mev.position = Vector2(5, 5)
	Input.parse_input_event(mev)
	await frames(3)
	check(int(Settings.mouse["jump"]) == MOUSE_BUTTON_XBUTTON1 and int(Settings.mouse["skill1"]) == MOUSE_BUTTON_NONE,
		"Maustaste übernommen, alte Belegung getauscht")
	Settings.reset_mouse()
	Settings.touch_mode = mode0
	Settings.save_settings()
	await pad(JOY_BUTTON_B)
	check(main.screen is MainMenu, "Gamepad B führt zurück ins Hauptmenü")
	for b in main.screen.find_children("*", "Button", true, false):
		if (b as Button).text == "Bestenliste":
			(b as Button).grab_focus()
	await pad(JOY_BUTTON_A)
	check(main.screen is LeaderboardScreen, "Gamepad A wirkt auch beim zweiten Mal")
	await pad(JOY_BUTTON_B)
	check(main.screen is MainMenu, "… und B wieder zurück")

	main.show_settings()
	await frames(5)
	var tabs: TabContainer = main.screen.find_children("*", "TabContainer", true, false)[0]
	for i in tabs.get_tab_count():
		tabs.current_tab = i
		await frames(3)
	check(tabs.get_tab_count() >= 4, "Einstellungen mit %d Reitern" % tabs.get_tab_count())

	SaveData.scores = [{"name": "Leukos", "color": 1, "time": 912.4, "deaths": 2, "difficulty": 1, "kills": 80, "date": "2026-12-18"}]
	main.show_leaderboard()
	await frames(5)
	var labels := ""
	for l in main.screen.find_children("*", "Label", true, false):
		labels += (l as Label).text + " "
	check(labels.find("Leukos") >= 0, "Bestenliste zeigt Einträge")

	main.show_character()
	await frames(10)
	check(main.screen is CharacterScreen, "Charaktererstellung wird angezeigt")

	main.start_game(RunState.create("Smoke", 3, 1))
	await frames(30)
	var g: Game = main.game
	check(g != null and g.state == "play", "Partie läuft")
	await pad(JOY_BUTTON_START)
	check(g.state == "pause" and g.overlay is PauseMenu, "Gamepad Start öffnet das Pausenmenü")
	await pad(JOY_BUTTON_START)
	check(g.state == "play", "Start beendet die Pause wieder")
	await pad(JOY_BUTTON_BACK)
	check(g.state == "pause", "Gamepad Select öffnet das Pausenmenü")
	await pad(JOY_BUTTON_B)
	check(g.state == "play", "B im Pausenmenü setzt das Spiel fort")
	await frames(20)
	g.player.hp = 0.0
	g.player.die()
	await frames(200)
	check(g.overlay is DeathScreen, "Todesbildschirm nach dem Zelltod")
	(g.overlay as DeathScreen).retry.emit()
	await frames(90)
	check(g.state == "play", "Neuversuch startet den Raum")
	g._show_evolution()
	await frames(10)
	check(g.overlay is EvolutionScreen, "Evolutionsbildschirm")
	(g.overlay as EvolutionScreen).chosen.emit((g.overlay as EvolutionScreen).choices[0])
	await frames(60)
	check(g.run.room_index == 1, "Nach der Evolution folgt Raum II")
	g._victory()
	await frames(10)
	check(g.overlay is VictoryScreen, "Siegbildschirm")
	print("Ergebnis: %s" % ("bestanden" if fails == 0 else "%d Fehler" % fails))
	get_tree().quit(0 if fails == 0 else 1)
