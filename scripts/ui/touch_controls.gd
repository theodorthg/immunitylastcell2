class_name TouchControls
extends Control
## Bildschirm-Steuerung für Smartphones/Tablets (quer).
## Links: frei platzierbarer Stick (bewegen, nach unten = ducken/durchfallen).
## Rechts: Hieb, Sprung, Rolle, Block, Puls, Antikörper, Reparatur; oben Pause.
## Die Tasten speisen InputEventAction-Ereignisse ein – das Spiel unterscheidet
## also nicht zwischen Tastatur, Gamepad und Touch (siehe PlayerControl).

signal pause_pressed

const STICK_DEAD := 22.0

var buttons := []          # [{action, label, pos, r}]
var fingers := {}          # Touch-Index -> Aktion
var stick_finger := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var stick_state := {"move_left": false, "move_right": false, "move_down": false}
var pressed_actions := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var w := size.x if size.x > 10.0 else 1280.0
	var h := size.y if size.y > 10.0 else 720.0
	buttons = [
		{"action": "attack", "label": "Hieb", "pos": Vector2(w - 120, h - 130), "r": 64.0},
		{"action": "jump", "label": "Sprung", "pos": Vector2(w - 260, h - 78), "r": 52.0},
		{"action": "dodge", "label": "Rolle", "pos": Vector2(w - 105, h - 285), "r": 48.0},
		{"action": "block", "label": "Block", "pos": Vector2(w - 250, h - 210), "r": 48.0},
		{"action": "skill1", "label": "Puls", "pos": Vector2(w - 385, h - 68), "r": 38.0},
		{"action": "skill2", "label": "Anti", "pos": Vector2(w - 380, h - 168), "r": 38.0},
		{"action": "heal", "label": "Heil", "pos": Vector2(w - 62, h - 410), "r": 36.0},
		{"action": "pause", "label": "II", "pos": Vector2(w - 52, 140), "r": 30.0},
	]
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_down(st.index, st.position)
		else:
			_touch_up(st.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == stick_finger:
			stick_pos = sd.position
			_update_stick()
		elif fingers.has(sd.index):
			var b := _button_at(sd.position)
			if b != "" and b != fingers[sd.index] and b != "pause":
				_set_action(fingers[sd.index], false)
				fingers[sd.index] = b
				_set_action(b, true)
		queue_redraw()


func _touch_down(idx: int, pos: Vector2) -> void:
	var b := _button_at(pos)
	if b == "pause":
		pause_pressed.emit()
		return
	if b != "":
		fingers[idx] = b
		_set_action(b, true)
		return
	if pos.x < size.x * 0.45 and stick_finger == -1:
		stick_finger = idx
		stick_origin = pos
		stick_pos = pos
		_update_stick()


func _touch_up(idx: int) -> void:
	if idx == stick_finger:
		stick_finger = -1
		for a in stick_state:
			if stick_state[a]:
				stick_state[a] = false
				_set_action(a, false)
	elif fingers.has(idx):
		_set_action(fingers[idx], false)
		fingers.erase(idx)


func _update_stick() -> void:
	var d := stick_pos - stick_origin
	if d.length() > 90.0:
		stick_origin = stick_pos - d.normalized() * 90.0   # Stick wandert mit
		d = stick_pos - stick_origin
	var want := {"move_left": d.x < -STICK_DEAD, "move_right": d.x > STICK_DEAD, "move_down": d.y > 48.0}
	for a in want:
		if want[a] != stick_state[a]:
			stick_state[a] = want[a]
			_set_action(a, want[a])


func _button_at(pos: Vector2) -> String:
	var best := ""
	var best_d := 1e9
	for b in buttons:
		var d: float = pos.distance_to(b["pos"])
		if d < float(b["r"]) * 1.2 and d < best_d:
			best_d = d
			best = b["action"]
	return best


func _set_action(action: String, on: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	ev.strength = 1.0 if on else 0.0
	Input.parse_input_event(ev)
	if on:
		pressed_actions[action] = true
	else:
		pressed_actions.erase(action)


## Alle gedrückten virtuellen Tasten lösen (z. B. beim Öffnen eines Menüs).
func release_all() -> void:
	for a in pressed_actions.keys():
		_set_action(a, false)
	fingers.clear()
	stick_finger = -1
	for a in stick_state:
		stick_state[a] = false
	queue_redraw()


func _draw() -> void:
	var alpha := Settings.touch_opacity
	var font := Gfx.font_body()
	# Stick
	var base := stick_origin if stick_finger != -1 else Vector2(170, size.y - 150)
	var knob := stick_pos if stick_finger != -1 else base
	Gfx.disc(self, base, 80, Color(0, 0, 0, 0.25 * alpha))
	draw_arc(base, 80, 0, TAU, 40, Color(1, 0.8, 0.75, 0.5 * alpha), 3.0)
	Gfx.disc(self, knob, 34, Color(1, 0.85, 0.8, 0.45 * alpha))
	for b in buttons:
		var p: Vector2 = b["pos"]
		var r: float = b["r"]
		var on := pressed_actions.has(b["action"])
		Gfx.disc(self, p, r, Color(0.3, 0.04, 0.06, (0.6 if on else 0.35) * alpha))
		draw_arc(p, r, 0, TAU, 40, Color(1, 0.82, 0.45, (1.0 if on else 0.6) * alpha), 3.0)
		var label: String = b["label"]
		var fs := 18 if r > 40.0 else 15
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, p + Vector2(-w * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.9, alpha))
