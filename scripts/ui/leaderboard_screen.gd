class_name LeaderboardScreen
extends UiScreen
## Bestenliste: die zehn schnellsten Siege über Septikor (nach Spielzeit).
## Lokal gespeichert (Browser: IndexedDB, Desktop/Android: Benutzerordner).


func _init() -> void:
	dim_alpha = 0.78


func _build() -> void:
	var v := UiTheme.vbox(12)
	v.add_child(UiTheme.title("BESTENLISTE", 52, Gfx.GOLD))
	v.add_child(UiTheme.label("Die schnellsten Siege über Septikor", 20, Gfx.TEXT_DIM, true, HORIZONTAL_ALIGNMENT_CENTER))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 0)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	for h in ["Platz", "Zelle", "Spielzeit", "Tode", "Schwierigkeit", "Datum"]:
		grid.add_child(UiTheme.label(h, 16, Gfx.TEXT_DIM, true))
	if SaveData.scores.is_empty():
		panel.add_child(UiTheme.label("Noch kein Sieg verzeichnet – besiege Septikor, um dich einzutragen.", 20, Gfx.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		for i in SaveData.scores.size():
			var e: Dictionary = SaveData.scores[i]
			var col := Gfx.GOLD if i == 0 else Gfx.TEXT
			grid.add_child(UiTheme.label("%d." % (i + 1), 22, col, true))
			var name_box := UiTheme.hbox(8)
			var dot := ColorRect.new()
			dot.color = Settings.CELL_COLORS[clampi(int(e.get("color", 0)), 0, Settings.CELL_COLORS.size() - 1)]
			dot.custom_minimum_size = Vector2(14, 14)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			name_box.add_child(dot)
			name_box.add_child(UiTheme.label(str(e.get("name", "?")), 22, col))
			grid.add_child(name_box)
			grid.add_child(UiTheme.label(SaveData.format_time(float(e.get("time", 0.0))), 22, col, true))
			grid.add_child(UiTheme.label(str(e.get("deaths", 0)), 20, Gfx.TEXT_DIM))
			grid.add_child(UiTheme.label(Settings.DIFFICULTIES[clampi(int(e.get("difficulty", 1)), 0, 2)], 20, Gfx.TEXT_DIM))
			grid.add_child(UiTheme.label(str(e.get("date", "")), 18, Gfx.TEXT_DIM))
		panel.add_child(grid)
	v.add_child(panel)
	first_focus = UiTheme.button("Zurück", func() -> void: _on_cancel(), 260)
	v.add_child(UiTheme.centered(first_focus))
	first_focus.get_parent().custom_minimum_size = Vector2(0, 64)
	add_child(UiTheme.centered(v))
