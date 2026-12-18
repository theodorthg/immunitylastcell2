class_name EvolutionScreen
extends UiScreen
## Zwischen den Räumen: Die Zelle teilt sich und mutiert – 1 aus 3 Mutationen
## wählen. Darunter der Kodex des Immungedächtnisses (Stufen je Bakterienart).

signal chosen(id: String)

var run: RunState
var choices: Array[String] = []
var t := 0.0


class MutationIcon:
	extends Control
	var branch := ""
	var color := Color.WHITE
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		Gfx.glow(self, c, 46.0, Color(color.r, color.g, color.b, 0.35))
		match branch:
			"Membran":
				for i in 3:
					draw_arc(c, 12.0 + i * 8.0, 0, TAU, 32, Color(color.r, color.g, color.b, 1.0 - i * 0.25), 3.0)
			"Zytoskelett":
				for i in 3:
					var a := i * PI / 3.0 + t * 0.4
					var d := Vector2(cos(a), sin(a)) * 26.0
					Gfx.line(self, c - d, c + d, color, 4.0)
				Gfx.disc(self, c, 6.0, color)
			_:
				Gfx.blob(self, c, Vector2(28, 15), Color(color.r, color.g, color.b, 0.35), 0.05, t, color, 2.0)
				for i in 4:
					var x := -16.0 + i * 10.0
					Gfx.line(self, c + Vector2(x, -9), c + Vector2(x + 4, 9), color, 2.5)


func _init() -> void:
	dim_alpha = 0.0


func _build() -> void:
	var v := UiTheme.vbox(14)
	v.add_child(UiTheme.title("EVOLUTION", 64, Color(0.75, 1.0, 0.7)))
	v.add_child(UiTheme.label("Raum %s überstanden – die Zelle teilt sich und mutiert. Wähle eine Mutation:" % UiTheme.roman(run.room_index + 1),
		20, Gfx.TEXT, false, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UiTheme.hbox(22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in choices:
		var card := _card(id)
		row.add_child(card)
		if first_focus == null:
			first_focus = card
	v.add_child(row)
	v.add_child(_codex())
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_child(v)
	add_child(UiTheme.centered(margin))


func _card(id: String) -> Button:
	var m: Dictionary = Evolution.MUTATIONS[id]
	var bc := Evolution.branch_color(id)
	var b := UiTheme.button("", func() -> void: chosen.emit(id), 300.0)
	b.custom_minimum_size = Vector2(300, 300)
	var v := UiTheme.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_right = -16
	v.offset_top = 14
	v.offset_bottom = -12
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UiTheme.label(str(m["branch"]).to_upper(), 14, bc, true, HORIZONTAL_ALIGNMENT_CENTER))
	var icon := MutationIcon.new()
	icon.branch = str(m["branch"])
	icon.color = bc
	icon.custom_minimum_size = Vector2(0, 86)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon)
	var name_l := UiTheme.label(str(m["name"]), 22, Gfx.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_l)
	var d := UiTheme.label(str(m["desc"]), 17, Gfx.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(260, 0)
	v.add_child(d)
	var have := run.stacks(id)
	var lvl := UiTheme.label("Stufe %d / %d" % [have + 1, int(m["max"])], 15, bc, false, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(lvl)
	for c in v.get_children():
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	return b


func _codex() -> Control:
	var panel := PanelContainer.new()
	var v := UiTheme.vbox(6)
	v.add_child(UiTheme.label("IMMUNGEDÄCHTNIS  –  +%d %% Schaden und −%d %% erlittener Schaden je Stufe" % [
		int(Evolution.MEMORY_DMG_PER_LEVEL * 100), int(Evolution.MEMORY_DEF_PER_LEVEL * 100)], 16, Color(0.6, 0.9, 1.0), true))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 2)
	for k in ["coccus", "bacillus", "spirillum", "flagellate", "brute"]:
		var kills := int(run.memory.get(k, 0))
		var lvl := Evolution.memory_level(kills)
		var known := kills > 0
		grid.add_child(UiTheme.label(Enemy.NAMES[k] if known else "??? (unbekannt)", 16, Gfx.TEXT if known else Gfx.TEXT_DIM))
		grid.add_child(UiTheme.label("Stufe %d / 5" % lvl, 16, Color(0.6, 0.9, 1.0)))
		grid.add_child(UiTheme.label("%d besiegt" % kills, 15, Gfx.TEXT_DIM))
	v.add_child(grid)
	panel.add_child(v)
	return panel


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.005, 0.01, 0.94))
	# Zellteilung im Hintergrund
	var c := Vector2(size.x * 0.5, size.y * 0.42)
	var split := (sin(t * 0.8) * 0.5 + 0.5) * 120.0
	for s in [-1.0, 1.0]:
		var p := c + Vector2(s * split, 0)
		Gfx.glow(self, p, 260.0, Color(0.4, 0.9, 0.5, 0.07))
		Gfx.blob(self, p, Vector2(200, 180), Color(0.5, 0.9, 0.6, 0.05), 0.05, t + s)
		draw_arc(p, 190.0, 0, TAU, 48, Color(0.5, 1.0, 0.6, 0.12), 3.0)


func _on_cancel() -> void:
	pass
