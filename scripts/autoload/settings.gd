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

## Gamepad / Bluetooth-D-Pad (fest): Buttons und Achsen [achse, richtung].
const PAD_BUTTONS := {
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"move_down": [JOY_BUTTON_DPAD_DOWN],
	"jump": [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP],
	"attack": [JOY_BUTTON_X],
	"block": [JOY_BUTTON_LEFT_SHOULDER],
	"dodge": [JOY_BUTTON_B],
	"skill1": [JOY_BUTTON_Y],
	"skill2": [JOY_BUTTON_RIGHT_SHOULDER],
	"heal": [JOY_BUTTON_RIGHT_STICK],
	"pause": [JOY_BUTTON_START, JOY_BUTTON_BACK],
}
## Gamepad-Tasten für Godots Menü-Aktionen.
const UI_PAD_BUTTONS := [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]
const PAD_AXES := {
	"move_left": [[JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [[JOY_AXIS_LEFT_X, 1.0]],
	"move_down": [[JOY_AXIS_LEFT_Y, 1.0]],
	"block": [[JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"heal": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]],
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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reset_keys()
	load_settings()
	apply_all()


func _reset_keys() -> void:
	keys = {}
	for a in DEFAULT_KEYS:
		keys[a] = (DEFAULT_KEYS[a] as Array).duplicate()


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
		for b in PAD_BUTTONS.get(a, []):
			var jb := InputEventJoypadButton.new()
			jb.device = ALL_DEVICES
			jb.button_index = b
			InputMap.action_add_event(a, jb)
		for ax in PAD_AXES.get(a, []):
			var jm := InputEventJoypadMotion.new()
			jm.device = ALL_DEVICES
			jm.axis = ax[0]
			jm.axis_value = ax[1]
			InputMap.action_add_event(a, jm)
	# Godots Menü-Aktionen kennen von Haus aus keine Gamepad-Bestätigung:
	# A bestätigt, B geht zurück (sonst klappt nur der Titel „beliebige Taste“).
	for pair in UI_PAD_BUTTONS:
		var jb := InputEventJoypadButton.new()
		jb.device = ALL_DEVICES
		jb.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], jb):
			InputMap.action_add_event(pair[0], jb)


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
	_reset_keys()
	apply_input()
	save_settings()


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
