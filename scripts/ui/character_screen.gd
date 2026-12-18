class_name CharacterScreen
extends UiScreen
## Neues Spiel: eigene Zelle benennen, Farbe und Schwierigkeit wählen.
## Die Vorschau zeigt die echte Spielfigur in der gewählten Farbe.

signal start(run: RunState)

const NAMES := ["Leukos", "Neutra", "Phago", "Granula", "Lympho", "Makra", "Kyto", "Zytra", "Immuna", "Albus"]

var name_edit: LineEdit
var preview: Player
var preview_holder: Control
var color_buttons: Array[Button] = []
var diff_buttons: Array[Button] = []
var color_index := 0
var difficulty := 1


func _init() -> void:
	dim_alpha = 0.72


func _build() -> void:
	color_index = Settings.player_color_index
	difficulty = Settings.difficulty
	var v := UiTheme.vbox(14)
	v.add_child(UiTheme.title("ZELLE ERSCHAFFEN", 50))
	var row := UiTheme.hbox(40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	# Vorschau
	preview_holder = Control.new()
	preview_holder.custom_minimum_size = Vector2(300, 360)
	preview = Player.new()
	preview.on_floor = true
	preview.scale = Vector2(3.0, 3.0)
	preview.position = Vector2(150, 340)
	preview_holder.add_child(preview)
	row.add_child(preview_holder)
	# Formular
	var form := UiTheme.vbox(12)
	form.alignment = BoxContainer.ALIGNMENT_BEGIN
	form.add_child(UiTheme.label("Name deiner Zelle", 18, Gfx.TEXT_DIM, true))
	var name_row := UiTheme.hbox(10)
	name_edit = LineEdit.new()
	name_edit.text = Settings.player_name
	name_edit.max_length = 14
	name_edit.custom_minimum_size = Vector2(300, 50)
	name_edit.select_all_on_focus = true
	name_edit.text_changed.connect(func(_t: String) -> void: _update_preview())
	name_edit.text_submitted.connect(func(_t: String) -> void: color_buttons[color_index].grab_focus())
	name_row.add_child(name_edit)
	name_row.add_child(UiTheme.button("Zufällig", func() -> void:
		name_edit.text = NAMES[randi() % NAMES.size()]
		_update_preview(), 170))
	form.add_child(name_row)
	form.add_child(UiTheme.label("Farbe der Membran", 18, Gfx.TEXT_DIM, true))
	var colors := UiTheme.hbox(8)
	for i in Settings.CELL_COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(48, 48)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Settings.CELL_COLORS[i]
		sb.set_corner_radius_all(24)
		sb.set_border_width_all(3)
		sb.border_color = Color(0.1, 0.02, 0.03)
		b.add_theme_stylebox_override("normal", sb)
		var sbh := sb.duplicate() as StyleBoxFlat
		sbh.border_color = Gfx.GOLD
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("pressed", sbh)
		b.pressed.connect(func() -> void:
			color_index = i
			Audio.play("ui_select")
			_update_preview())
		b.mouse_entered.connect(b.grab_focus)
		colors.add_child(b)
		color_buttons.append(b)
	form.add_child(colors)
	form.add_child(UiTheme.label("Schwierigkeit", 18, Gfx.TEXT_DIM, true))
	var diffs := UiTheme.hbox(8)
	for i in Settings.DIFFICULTIES.size():
		var db := UiTheme.button(Settings.DIFFICULTIES[i], func() -> void:
			difficulty = i
			_update_preview(), 150)
		diffs.add_child(db)
		diff_buttons.append(db)
	form.add_child(diffs)
	var desc := UiTheme.label("", 16, Gfx.TEXT_DIM)
	desc.name = "DiffDesc"
	desc.custom_minimum_size = Vector2(520, 0)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(desc)
	row.add_child(form)
	v.add_child(row)
	var btns := UiTheme.hbox(20)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	first_focus = UiTheme.button("Infektion bekämpfen", _start, 340)
	btns.add_child(first_focus)
	btns.add_child(UiTheme.button("Zurück", func() -> void: _on_cancel(), 200))
	v.add_child(btns)
	add_child(UiTheme.centered(v))
	_update_preview()


func _update_preview() -> void:
	preview.color = Settings.CELL_COLORS[color_index]
	preview.display_name = name_edit.text
	for i in color_buttons.size():
		var sb := color_buttons[i].get_theme_stylebox("normal") as StyleBoxFlat
		sb.border_color = Gfx.GOLD if i == color_index else Color(0.1, 0.02, 0.03)
		sb.set_border_width_all(5 if i == color_index else 3)
	for i in diff_buttons.size():
		diff_buttons[i].add_theme_color_override("font_color", Gfx.GOLD if i == difficulty else Gfx.TEXT)
	var d := find_child("DiffDesc", true, false) as Label
	if d:
		d.text = ["Leicht: Bakterien richten 35 % weniger Schaden an und haben weniger Lebenspunkte.",
			"Normal: Das vorgesehene Erlebnis – fordernd, aber fair.",
			"Schwer: Mehr Schaden, mehr Lebenspunkte, aggressivere Bakterien."][difficulty]


func _process(delta: float) -> void:
	if preview:
		preview.anim_t += delta
		preview.cape_wave += delta * 2.0
		preview.queue_redraw()


func _start() -> void:
	var n := name_edit.text.strip_edges()
	if n == "":
		n = NAMES[0]
	Settings.player_name = n
	Settings.player_color_index = color_index
	Settings.difficulty = difficulty
	Settings.save_settings()
	start.emit(RunState.create(n, color_index, difficulty))
