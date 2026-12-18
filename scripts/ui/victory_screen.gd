class_name VictoryScreen
extends UiScreen
## Sieg über Septikor: Statistik des Durchlaufs und Platz in der Bestenliste.

signal leaderboard
signal menu

var run: RunState
var rank := 0
var t := 0.0


func _build() -> void:
	var v := UiTheme.vbox(12)
	v.add_child(UiTheme.title("PATHOGEN ELIMINIERT", 62, Gfx.GOLD))
	v.add_child(UiTheme.label("Septikor ist gefallen. Der Körper beginnt zu heilen.", 22, Gfx.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER))
	var panel := PanelContainer.new()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	var rows := [
		["Zelle", run.player_name],
		["Spielzeit", SaveData.format_time(run.time)],
		["Tode", str(run.deaths)],
		["Besiegte Bakterien", str(run.kills)],
		["Biomasse", str(run.biomass)],
		["Mutationen", str(run.picks.size())],
		["Schwierigkeit", Settings.DIFFICULTIES[run.difficulty]],
	]
	for r in rows:
		grid.add_child(UiTheme.label(str(r[0]), 22, Gfx.TEXT_DIM))
		grid.add_child(UiTheme.label(str(r[1]), 22, Gfx.TEXT, true))
	panel.add_child(grid)
	v.add_child(UiTheme.centered(panel))
	var rank_text := "Platz %d der Bestenliste!" % rank if rank > 0 else "Diesmal nicht unter den besten zehn."
	v.add_child(UiTheme.label(rank_text, 26, Color(0.7, 1.0, 0.7) if rank > 0 else Gfx.TEXT_DIM, true, HORIZONTAL_ALIGNMENT_CENTER))
	var h := UiTheme.hbox(20)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	first_focus = UiTheme.button("Bestenliste", func() -> void: leaderboard.emit(), 260)
	h.add_child(first_focus)
	h.add_child(UiTheme.button("Hauptmenü", func() -> void: menu.emit(), 260))
	v.add_child(h)
	add_child(UiTheme.centered(v))


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, minf(0.9, t * 0.8)))
	Gfx.glow(self, Vector2(size.x * 0.5, size.y * 0.3), 600.0, Color(1.0, 0.8, 0.4, 0.12 + 0.04 * sin(t * 2.0)))
	for i in 30:
		var x := Gfx.hash01(i * 3.3) * size.x
		var y := fposmod(Gfx.hash01(i * 7.1) * size.y - t * (20.0 + i), size.y)
		Gfx.disc(self, Vector2(x, y), 2.0 + Gfx.hash01(i) * 2.0, Color(1.0, 0.9, 0.6, 0.4))


func _on_cancel() -> void:
	pass
