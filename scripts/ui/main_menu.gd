class_name MainMenu
extends UiScreen
## Hauptmenü: Spiel fortsetzen, Neues Spiel, Einstellungen, Bestenliste (+ Beenden, außer im Browser).

signal continue_game
signal new_game
signal open_settings
signal open_leaderboard
signal quit_game


func _build() -> void:
	var v := UiTheme.vbox(12)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 230)
	v.add_child(sp)
	var cont := UiTheme.button("Spiel fortsetzen", func() -> void: continue_game.emit())
	var info := ""
	if SaveData.has_run():
		var d := SaveData.load_run()
		info = "Raum %s · %s · %s" % [UiTheme.roman(int(d.get("room", 0)) + 1), str(d.get("name", "")), SaveData.format_time(float(d.get("time", 0.0)))]
	else:
		cont.disabled = true
		cont.focus_mode = Control.FOCUS_NONE
	v.add_child(cont)
	if info != "":
		v.add_child(UiTheme.label(info, 16, Gfx.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))
	var ng := UiTheme.button("Neues Spiel", func() -> void: new_game.emit())
	v.add_child(ng)
	v.add_child(UiTheme.button("Einstellungen", func() -> void: open_settings.emit()))
	v.add_child(UiTheme.button("Bestenliste", func() -> void: open_leaderboard.emit()))
	if Settings.can_quit():
		v.add_child(UiTheme.button("Beenden", func() -> void: quit_game.emit()))
	first_focus = cont if not cont.disabled else ng
	var c := UiTheme.centered(v)
	add_child(c)
	var ver := UiTheme.label("Version %s" % ProjectSettings.get_setting("application/config/version", "1.0.0"), 14, Gfx.TEXT_DIM)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-150, -32)
	add_child(ver)


func _on_cancel() -> void:
	pass
