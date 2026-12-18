class_name UiScreen
extends Control
## Basis für alle Menübildschirme: Fokus für Tastatur/Gamepad/D-Pad,
## Zurück mit Esc / B / Zurück-Taste (ui_cancel).

signal back

var first_focus: Control
var dim_alpha := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if theme == null:
		theme = UiTheme.get_theme()
	if dim_alpha > 0.0:
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.0, 0.005, dim_alpha)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		move_child(bg, 0)
	_build()
	focus_default.call_deferred()


func _build() -> void:
	pass


func focus_default() -> void:
	if first_focus and is_instance_valid(first_focus) and first_focus.is_visible_in_tree():
		first_focus.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_cancel()
	elif get_viewport().gui_get_focus_owner() == null and (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")):
		focus_default()


func _on_cancel() -> void:
	Audio.play("ui_back")
	back.emit()
