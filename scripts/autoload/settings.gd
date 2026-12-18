extends Node
## Autoload "Settings": Benutzereinstellungen und Eingabebelegung.
##
## Alle Werte liegen in user://immunity2.cfg (Abschnitt [settings] und [keys]).
## Die InputMap wird zur Laufzeit gebaut (apply_input), nicht in project.godot –
## so sind Tasten frei belegbar (siehe docs/adr/0005-eingabe-zur-laufzeit.md).

signal changed

## Speicherdatei; Tests leiten sie auf eine eigene Datei um (tests/runner.gd).
var save_path := "user://immunity2.cfg"

## Aktionen des Spiels in Anzeige-Reihenfolge: [Name, Anzeigetext]
const ACTIONS := [
	["move_left", "Links"],
	["move_right", "Rechts"],
	["move_down", "Ducken / Durchfallen"],
	["jump", "Springen"],
	["attack", "Angriff"],
	["block", "Blocken / Parieren"],
	["dodge", "Ausweichrolle"],
	["skill1", "Zytokin-Puls"],
	["skill2", "Antikörper-Wurf"],
	["heal", "Zellreparatur"],
	["pause", "Pause"],
]

## Zwei Tastatur-Slots pro Aktion (Keycodes, physisch).
const DEFAULT_KEYS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_down": [KEY_S, KEY_DOWN],
	"jump": [KEY_SPACE, KEY_W],
	"attack": [KEY_J, KEY_ENTER],
	"block": [KEY_K, KEY_CTRL],
	"dodge": [KEY_L, KEY_SHIFT],
	"skill1": [KEY_U, KEY_Q],
	"skill2": [KEY_I, KEY_E],
	"heal": [KEY_H, KEY_R],
	"pause": [KEY_ESCAPE, KEY_P],
}

## Gamepad-Codes: Tastennummer (JOY_BUTTON_*) oder AXIS_BASE + Achse für
## Analog-Trigger (nur positive Richtung). PAD_NONE = Slot leer.
const PAD_NONE := -1
const AXIS_BASE := 100
const LT := AXIS_BASE + JOY_AXIS_TRIGGER_LEFT
const RT := AXIS_BASE + JOY_AXIS_TRIGGER_RIGHT

## Zwei frei belegbare Gamepad-Slots pro Aktion (Layout „Xbox“: A unten).
const DEFAULT_PAD := {
	"move_left": [JOY_BUTTON_DPAD_LEFT, PAD_NONE],
	"move_right": [JOY_BUTTON_DPAD_RIGHT, PAD_NONE],
	"move_down": [JOY_BUTTON_DPAD_DOWN, PAD_NONE],
	"jump": [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP],
	"attack": [JOY_BUTTON_X, PAD_NONE],
	"block": [JOY_BUTTON_LEFT_SHOULDER, LT],
	"dodge": [JOY_BUTTON_B, PAD_NONE],
	"skill1": [JOY_BUTTON_Y, PAD_NONE],
	"skill2": [JOY_BUTTON_RIGHT_SHOULDER, PAD_NONE],
	"heal": [RT, JOY_BUTTON_RIGHT_STICK],
	"pause": [JOY_BUTTON_START, JOY_BUTTON_BACK],
}
## Linker Stick läuft immer (fest, nicht umbelegbar): [Achse, Richtung].
const STICK_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
}
## Tastenlayouts. Godot zählt Gamepad-Tasten nach Position (JOY_BUTTON_A =
## untere Taste). Bei Nintendo-Layout und vielen Handhelds (Anbernic RG552)
## steht „A“ rechts und „B“ unten – das Layout tauscht A↔B und X↔Y in
## Beschriftung, Standardbelegung und Menü-Bestätigung.
const PAD_LAYOUTS := ["Xbox (A unten)", "Nintendo / Handheld (A rechts)"]

## Maustasten pro Aktion (0 = keine). Touch-Emulation zählt nicht (game.gd).
const MOUSE_ACTIONS := ["jump", "attack", "block", "dodge", "skill1", "skill2", "heal"]
const DEFAULT_MOUSE := {
	"jump": MOUSE_BUTTON_NONE, "attack": MOUSE_BUTTON_LEFT, "block": MOUSE_BUTTON_RIGHT,
	"dodge": MOUSE_BUTTON_MIDDLE, "skill1": MOUSE_BUTTON_XBUTTON1, "skill2": MOUSE_BUTTON_XBUTTON2,
	"heal": MOUSE_BUTTON_NONE,
}

const DIFFICULTIES := ["Leicht", "Normal", "Schwer"]
## Farbauswahl für die eigene Zelle (Membran-Leuchten).
const CELL_COLORS := [
	Color(0.55, 0.9, 1.0), Color(0.75, 1.0, 0.6), Color(1.0, 0.85, 0.45), Color(0.95, 0.6, 1.0),
	Color(0.5, 0.65, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 0.6, 0.55), Color(0.45, 1.0, 0.85),
]

var master_volume := 0.9
var music_volume := 0.7
var sfx_volume := 0.9
var fullscreen := false
var screen_shake := true
var damage_numbers := true
var show_hitboxes := false
var show_fps := false
var difficulty := 1
var touch_mode := 0          # 0 = automatisch, 1 = immer an, 2 = aus
var touch_opacity := 0.55
var player_name := "Leukos"
var player_color_index := 0
var keys := {}               # action -> [keycode, keycode]
var pad := {}                # action -> [Gamepad-Code, Gamepad-Code]
var mouse := {}              # action -> Maustaste
var pad_layout := 0          # Index in PAD_LAYOUTS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reset_keys()
	load_settings()
	apply_all()


func _reset_keys() -> void:
	keys = {}
	for a in DEFAULT_KEYS:
		keys[a] = (DEFAULT_KEYS[a] as Array).duplicate()
	_reset_pad()
	_reset_mouse()


func _reset_pad() -> void:
	pad = {}
	for a in DEFAULT_PAD:
		pad[a] = [layout_code(int(DEFAULT_PAD[a][0])), layout_code(int(DEFAULT_PAD[a][1]))]


func _reset_mouse() -> void:
	mouse = DEFAULT_MOUSE.duplicate()


## Übersetzt eine Xbox-Position ins gewählte Layout (Nintendo: A↔B, X↔Y).
func layout_code(code: int) -> int:
	if pad_layout == 1:
		match code:
			JOY_BUTTON_A:
				return JOY_BUTTON_B
			JOY_BUTTON_B:
				return JOY_BUTTON_A
			JOY_BUTTON_X:
				return JOY_BUTTON_Y
			JOY_BUTTON_Y:
				return JOY_BUTTON_X
	return code


func player_color() -> Color:
	return CELL_COLORS[clampi(player_color_index, 0, CELL_COLORS.size() - 1)]


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


## Beenden gibt es überall außer im Browser (dort schließt man den Tab).
func can_quit() -> bool:
	return not OS.has_feature("web")


# ---------------------------------------------------------------------------
# Laden / Speichern
# ---------------------------------------------------------------------------
func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(save_path) != OK:
		return
	master_volume = float(cf.get_value("settings", "master_volume", master_volume))
	music_volume = float(cf.get_value("settings", "music_volume", music_volume))
	sfx_volume = float(cf.get_value("settings", "sfx_volume", sfx_volume))
	fullscreen = bool(cf.get_value("settings", "fullscreen", fullscreen))
	screen_shake = bool(cf.get_value("settings", "screen_shake", screen_shake))
	damage_numbers = bool(cf.get_value("settings", "damage_numbers", damage_numbers))
	show_hitboxes = bool(cf.get_value("settings", "show_hitboxes", show_hitboxes))
	show_fps = bool(cf.get_value("settings", "show_fps", show_fps))
	difficulty = clampi(int(cf.get_value("settings", "difficulty", difficulty)), 0, 2)
	touch_mode = clampi(int(cf.get_value("settings", "touch_mode", touch_mode)), 0, 2)
	touch_opacity = clampf(float(cf.get_value("settings", "touch_opacity", touch_opacity)), 0.2, 1.0)
	player_name = str(cf.get_value("settings", "player_name", player_name)).left(14)
	player_color_index = int(cf.get_value("settings", "player_color_index", player_color_index))
	for a in DEFAULT_KEYS:
		if not cf.has_section_key("keys", a):
			continue
		var v = cf.get_value("keys", a)
		if v is Array and (v as Array).size() == 2:
			keys[a] = [int(v[0]), int(v[1])]
	if cf.has_section_key("settings", "pad_layout"):
		pad_layout = clampi(int(cf.get_value("settings", "pad_layout")), 0, PAD_LAYOUTS.size() - 1)
	_reset_pad()
	for a in DEFAULT_PAD:
		if cf.has_section_key("pad", a):
			var pv = cf.get_value("pad", a)
			if pv is Array and (pv as Array).size() == 2:
				pad[a] = [int(pv[0]), int(pv[1])]
	for a in DEFAULT_MOUSE:
		if cf.has_section_key("mouse", a):
			mouse[a] = int(cf.get_value("mouse", a))


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(save_path)  # andere Abschnitte (Bestenliste, Spielstand) erhalten
	cf.set_value("settings", "master_volume", master_volume)
	cf.set_value("settings", "music_volume", music_volume)
	cf.set_value("settings", "sfx_volume", sfx_volume)
	cf.set_value("settings", "fullscreen", fullscreen)
	cf.set_value("settings", "screen_shake", screen_shake)
	cf.set_value("settings", "damage_numbers", damage_numbers)
	cf.set_value("settings", "show_hitboxes", show_hitboxes)
	cf.set_value("settings", "show_fps", show_fps)
	cf.set_value("settings", "difficulty", difficulty)
	cf.set_value("settings", "touch_mode", touch_mode)
	cf.set_value("settings", "touch_opacity", touch_opacity)
	cf.set_value("settings", "player_name", player_name)
	cf.set_value("settings", "player_color_index", player_color_index)
	for a in keys:
		cf.set_value("keys", a, keys[a])
	cf.set_value("settings", "pad_layout", pad_layout)
	for a in pad:
		cf.set_value("pad", a, pad[a])
	for a in mouse:
		cf.set_value("mouse", a, mouse[a])
	cf.save(save_path)
	changed.emit()


func apply_all() -> void:
	apply_audio()
	apply_window()
	apply_input()


func apply_audio() -> void:
	_ensure_buses()
	_set_bus("Master", master_volume)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)


## Busse "Music" und "SFX" werden zur Laufzeit angelegt (keine Bus-Layout-Datei nötig).
func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")


func _set_bus(bus_name: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(idx, v <= 0.001)


func apply_window() -> void:
	if OS.has_feature("web") or is_mobile() or DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


# ---------------------------------------------------------------------------
# Eingabe
# ---------------------------------------------------------------------------
## Geräte-ID „alle Geräte“ für InputMap-Ereignisse (wie in den Projekteinstellungen).
const ALL_DEVICES := -1


func apply_input() -> void:
	for pair in ACTIONS:
		var a: String = pair[0]
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
		else:
			InputMap.add_action(a, 0.4)
		for kc in keys[a]:
			if int(kc) != KEY_NONE:
				var ev := InputEventKey.new()
				ev.physical_keycode = int(kc) as Key
				InputMap.action_add_event(a, ev)
		# Gamepad-Ereignisse gelten für ALLE Controller (device -1). Ohne das
		# setzt Godot Gerät 0, und eingebaute Pads von Android-Handhelds
		# (z. B. Anbernic RG552) mit anderer Gerätenummer bleiben stumm.
		for code in pad.get(a, []):
			var pe := pad_event(int(code))
			if pe:
				InputMap.action_add_event(a, pe)
		if STICK_AXES.has(a):
			var jm := InputEventJoypadMotion.new()
			jm.device = ALL_DEVICES
			jm.axis = STICK_AXES[a][0]
			jm.axis_value = STICK_AXES[a][1]
			InputMap.action_add_event(a, jm)
	# Godots Menü-Aktionen kennen von Haus aus keine Gamepad-Bestätigung:
	# A bestätigt, B geht zurück – je nach Layout an anderer Position.
	for ui in ["ui_accept", "ui_cancel"]:
		for ev in InputMap.action_get_events(ui):
			if ev is InputEventJoypadButton:
				InputMap.action_erase_event(ui, ev)
		var jb := InputEventJoypadButton.new()
		jb.device = ALL_DEVICES
		jb.button_index = layout_code(JOY_BUTTON_A if ui == "ui_accept" else JOY_BUTTON_B) as JoyButton
		InputMap.action_add_event(ui, jb)


## InputMap-Ereignis zu einem Gamepad-Code (null bei leerem Slot).
static func pad_event(code: int) -> InputEvent:
	if code == PAD_NONE:
		return null
	if code >= AXIS_BASE:
		var jm := InputEventJoypadMotion.new()
		jm.device = ALL_DEVICES
		jm.axis = (code - AXIS_BASE) as JoyAxis
		jm.axis_value = 1.0
		return jm
	var jb := InputEventJoypadButton.new()
	jb.device = ALL_DEVICES
	jb.button_index = code as JoyButton
	return jb


## Gamepad-Code eines Ereignisses für die Umbelegung (PAD_NONE, wenn ungeeignet:
## Sticks laufen fest, Trigger zählen erst ab 60 %).
static func pad_code_of(event: InputEvent) -> int:
	if event is InputEventJoypadButton and event.is_pressed():
		return (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if (jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT) and jm.axis_value > 0.6:
			return AXIS_BASE + jm.axis
	return PAD_NONE


## Belegt einen Tastatur-Slot neu. Ist die Taste schon anderswo belegt,
## wird getauscht, damit nie zwei Aktionen dieselbe Taste haben.
func rebind(action: String, slot: int, keycode: int) -> void:
	var old: int = keys[action][slot]
	for a in keys:
		for s in 2:
			if keys[a][s] == keycode and not (a == action and s == slot):
				keys[a][s] = old
	keys[action][slot] = keycode
	apply_input()
	save_settings()


func reset_keys() -> void:
	keys = {}
	for a in DEFAULT_KEYS:
		keys[a] = (DEFAULT_KEYS[a] as Array).duplicate()
	apply_input()
	save_settings()


## Belegt einen Gamepad-Slot neu (doppelte Belegung wird getauscht).
func rebind_pad(action: String, slot: int, code: int) -> void:
	var old: int = pad[action][slot]
	for a in pad:
		for s in 2:
			if pad[a][s] == code and not (a == action and s == slot):
				pad[a][s] = old
	pad[action][slot] = code
	apply_input()
	save_settings()


func reset_pad() -> void:
	_reset_pad()
	apply_input()
	save_settings()


## Wechselt das Tastenlayout und setzt die Gamepad-Belegung passend zurück.
func set_pad_layout(i: int) -> void:
	pad_layout = clampi(i, 0, PAD_LAYOUTS.size() - 1)
	reset_pad()


## Belegt die Maustaste einer Aktion neu (doppelte Belegung wird getauscht).
func rebind_mouse(action: String, button: int) -> void:
	var old: int = mouse[action]
	for a in mouse:
		if mouse[a] == button and a != action:
			mouse[a] = old
	mouse[action] = button
	save_settings()


func reset_mouse() -> void:
	_reset_mouse()
	save_settings()


## Aktion zu einer Maustaste ("" = keine).
func mouse_action(button: int) -> String:
	for a in mouse:
		if int(mouse[a]) == button and button != MOUSE_BUTTON_NONE:
			return a
	return ""


## Beschriftung eines Gamepad-Codes im gewählten Layout.
func pad_name(code: int) -> String:
	if code == PAD_NONE:
		return "–"
	if code == LT:
		return "LT / L2"
	if code == RT:
		return "RT / R2"
	if code >= AXIS_BASE:
		return "Achse %d" % (code - AXIS_BASE)
	var face := ["A", "B", "X", "Y"]
	if code <= JOY_BUTTON_Y:
		return face[layout_code(code)]
	var names := {JOY_BUTTON_BACK: "Select", JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_START: "Start",
		JOY_BUTTON_LEFT_STICK: "L-Stick drücken", JOY_BUTTON_RIGHT_STICK: "R-Stick drücken",
		JOY_BUTTON_LEFT_SHOULDER: "LB / L1", JOY_BUTTON_RIGHT_SHOULDER: "RB / R1",
		JOY_BUTTON_DPAD_UP: "D-Pad hoch", JOY_BUTTON_DPAD_DOWN: "D-Pad runter",
		JOY_BUTTON_DPAD_LEFT: "D-Pad links", JOY_BUTTON_DPAD_RIGHT: "D-Pad rechts"}
	return str(names.get(code, "Taste %d" % code))


static func mouse_name(button: int) -> String:
	return str({MOUSE_BUTTON_NONE: "–", MOUSE_BUTTON_LEFT: "Linksklick", MOUSE_BUTTON_RIGHT: "Rechtsklick",
		MOUSE_BUTTON_MIDDLE: "Mittelklick", MOUSE_BUTTON_XBUTTON1: "Seitentaste 1",
		MOUSE_BUTTON_XBUTTON2: "Seitentaste 2"}.get(button, "Maustaste %d" % button))


## Kurzer Gamepad-Hinweis (erster belegter Slot).
func pad_hint(action: String) -> String:
	for code in pad.get(action, []):
		if int(code) != PAD_NONE:
			return pad_name(int(code))
	return "–"


## Menü-Tasten des Layouts, z. B. „A / B“.
func pad_menu_hint() -> String:
	return "%s bestätigt, %s zurück" % [pad_name(layout_code(JOY_BUTTON_A)), pad_name(layout_code(JOY_BUTTON_B))]


static func key_name(keycode: int) -> String:
	if keycode == KEY_NONE:
		return "–"
	var names := {KEY_SPACE: "Leertaste", KEY_ESCAPE: "Esc", KEY_ENTER: "Enter", KEY_SHIFT: "Umschalt",
		KEY_CTRL: "Strg", KEY_ALT: "Alt", KEY_LEFT: "Pfeil links", KEY_RIGHT: "Pfeil rechts",
		KEY_UP: "Pfeil hoch", KEY_DOWN: "Pfeil runter", KEY_TAB: "Tab", KEY_BACKSPACE: "Rücktaste"}
	if names.has(keycode):
		return names[keycode]
	return OS.get_keycode_string(keycode as Key)


## Kurzer Tastenhinweis für eine Aktion (erster Slot), z. B. für Tutorial-Texte.
func hint(action: String) -> String:
	return key_name(int(keys[action][0]))
