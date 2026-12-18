class_name DeathScreen
extends UiScreen
## „ZELLTOD“ – erscheint nach dem Tod. Neuversuch startet den Raum neu;
## Spielzeit, Tode und das Immungedächtnis bleiben erhalten.

signal retry
signal menu

var t := 0.0
var buttons: Control
var killer := ""   ## Name des Bakteriums mit dem tödlichen Treffer

const LINES := [
	"Die Infektion breitet sich aus …",
	"Dein Immunsystem merkt sich jeden Fehler.",
	"Aus jeder Zelle wächst eine neue.",
	"Die Bakterien teilen sich weiter …",
]


func _build() -> void:
	var v := UiTheme.vbox(16)
	var title := UiTheme.title("ZELLTOD", 92, Color(0.85, 0.08, 0.08))
	v.add_child(title)
	v.add_child(UiTheme.label(LINES[randi() % LINES.size()], 22, Gfx.TEXT_DIM, true, HORIZONTAL_ALIGNMENT_CENTER))
	if killer != "":
		v.add_child(UiTheme.label("Vernichtet von: %s" % killer, 18, Color(0.95, 0.55, 0.45), false, HORIZONTAL_ALIGNMENT_CENTER))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 24)
	v.add_child(sp)
	var b := UiTheme.vbox(12)
	first_focus = UiTheme.button("Erneut versuchen", func() -> void: retry.emit())
	b.add_child(first_focus)
	b.add_child(UiTheme.button("Hauptmenü", func() -> void: menu.emit()))
	buttons = b
	b.modulate.a = 0.0
	v.add_child(b)
	add_child(UiTheme.centered(v))
	modulate.a = 0.0


func _process(delta: float) -> void:
	t += delta
	modulate.a = clampf(t / 1.2, 0.0, 1.0)
	buttons.modulate.a = clampf((t - 1.2) / 0.6, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var a := clampf(t / 1.2, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.55 * a))
	var cy := size.y * 0.5 - 70.0
	draw_rect(Rect2(0, cy - 70, size.x, 140), Color(0, 0, 0, 0.5 * a))


func _on_cancel() -> void:
	pass
