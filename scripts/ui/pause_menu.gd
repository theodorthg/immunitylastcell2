class_name PauseMenu
extends UiScreen
## Pausenmenü im Spiel: Fortsetzen, Einstellungen, Raum neu beginnen, Hauptmenü.

signal resume
signal restart
signal menu

var settings_screen: SettingsScreen
var box: Control


func _init() -> void:
	dim_alpha = 0.6


func _build() -> void:
	var v := UiTheme.vbox(14)
	v.add_child(UiTheme.title("PAUSE", 60))
	v.add_child(UiTheme.label("Die Infektion wartet …", 18, Gfx.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	v.add_child(sp)
	first_focus = UiTheme.button("Fortsetzen", func() -> void: resume.emit())
	v.add_child(first_focus)
	v.add_child(UiTheme.button("Einstellungen", _open_settings))
	v.add_child(UiTheme.button("Raum neu beginnen", func() -> void: restart.emit()))
	v.add_child(UiTheme.button("Hauptmenü (Fortschritt sichern)", func() -> void: menu.emit()))
	box = UiTheme.centered(v)
	add_child(box)


func _open_settings() -> void:
	box.visible = false
	settings_screen = SettingsScreen.new()
	settings_screen.dim_alpha = 0.0
	settings_screen.back.connect(func() -> void:
		settings_screen.queue_free()
		settings_screen = null
		box.visible = true
		focus_default())
	add_child(settings_screen)


func _on_cancel() -> void:
	if settings_screen == null:
		resume.emit()
