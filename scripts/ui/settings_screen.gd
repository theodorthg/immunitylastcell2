class_name SettingsScreen
extends UiScreen
## Einstellungen in Reitern: Audio, Spiel, Tastatur (frei belegbar), Touch, Gamepad & Maus.
## Änderungen wirken sofort und werden sofort gespeichert.

var capture_action := ""
var capture_slot := -1
var capture_button: Button
var pad_probe: Label
var tabs: TabContainer
var pad_list: Label
var key_buttons := {}     ## "action:slot" -> Button


func _init() -> void:
	dim_alpha = 0.75


func _build() -> void:
	var v := UiTheme.vbox(10)
	v.add_child(UiTheme.title("EINSTELLUNGEN", 48))
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(940, 470)
	tabs.add_child(_tab_audio())
	tabs.add_child(_tab_game())
	tabs.add_child(_tab_keys())
	tabs.add_child(_tab_touch())
	tabs.add_child(_tab_pad())
	v.add_child(tabs)
	v.add_child(UiTheme.label("LB / RB oder Bild↑ / Bild↓: Reiter wechseln", 15, Gfx.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))
	var back_b := UiTheme.button("Zurück", func() -> void: _on_cancel(), 260)
	v.add_child(UiTheme.centered(back_b))
	back_b.get_parent().custom_minimum_size = Vector2(0, 60)
	add_child(UiTheme.centered(v))


func _page(title: String) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true   # Gamepad/D-Pad: fokussierter Eintrag wird ins Bild gescrollt
	var v := UiTheme.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return sc


func _row(page: ScrollContainer, label_text: String, ctrl: Control) -> void:
	var h := UiTheme.hbox(20)
	var l := UiTheme.label(label_text, 20)
	l.custom_minimum_size = Vector2(380, 0)
	h.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctrl)
	page.get_child(0).add_child(h)


func _slider(value: float, setter: Callable) -> HBoxContainer:
	var h := UiTheme.hbox(12)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(320, 32)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lbl := UiTheme.label("%d %%" % int(round(value * 100)), 18, Gfx.GOLD)
	lbl.custom_minimum_size = Vector2(70, 0)
	s.value_changed.connect(func(x: float) -> void:
		lbl.text = "%d %%" % int(round(x * 100))
		setter.call(x)
		Audio.play("ui_move", -6.0))
	s.drag_ended.connect(func(_c: bool) -> void: Settings.save_settings())
	s.focus_exited.connect(Settings.save_settings)
	h.add_child(s)
	h.add_child(lbl)
	if first_focus == null:
		first_focus = s
	return h


func _check(value: bool, setter: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = value
	c.text = "An" if value else "Aus"
	c.toggled.connect(func(on: bool) -> void:
		c.text = "An" if on else "Aus"
		setter.call(on)
		Settings.save_settings()
		Audio.play("ui_select"))
	return c


func _option(items: Array, selected: int, setter: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.selected = selected
	o.item_selected.connect(func(i: int) -> void:
		setter.call(i)
		Settings.save_settings()
		Audio.play("ui_select"))
	return o


func _tab_audio() -> Control:
	var p := _page("Audio")
	_row(p, "Gesamtlautstärke", _slider(Settings.master_volume, func(x: float) -> void:
		Settings.master_volume = x
		Settings.apply_audio()))
	_row(p, "Musik", _slider(Settings.music_volume, func(x: float) -> void:
		Settings.music_volume = x
		Settings.apply_audio()))
	_row(p, "Soundeffekte", _slider(Settings.sfx_volume, func(x: float) -> void:
		Settings.sfx_volume = x
		Settings.apply_audio()))
	return p


func _tab_game() -> Control:
	var p := _page("Spiel")
	if not OS.has_feature("web") and not Settings.is_mobile():
		_row(p, "Vollbild (F11)", _check(Settings.fullscreen, func(on: bool) -> void:
			Settings.fullscreen = on
			Settings.apply_window()))
	_row(p, "Bildschirmwackeln", _check(Settings.screen_shake, func(on: bool) -> void: Settings.screen_shake = on))
	_row(p, "Schadenszahlen anzeigen", _check(Settings.damage_numbers, func(on: bool) -> void: Settings.damage_numbers = on))
	_row(p, "Trefferzonen (Hitboxen) zeigen", _check(Settings.show_hitboxes, func(on: bool) -> void: Settings.show_hitboxes = on))
	_row(p, "Bildrate (FPS) anzeigen", _check(Settings.show_fps, func(on: bool) -> void: Settings.show_fps = on))
	_row(p, "Schwierigkeit (für neue Spiele)", _option(Settings.DIFFICULTIES, Settings.difficulty, func(i: int) -> void: Settings.difficulty = i))
	var note := UiTheme.label("Hitboxen: grün = verwundbare Zone, rot = aktiver Angriff.", 16, Gfx.TEXT_DIM)
	p.get_child(0).add_child(note)
	return p


func _tab_keys() -> Control:
	var p := _page("Tastatur")
	var head := UiTheme.hbox(20)
	var l0 := UiTheme.label("Aktion", 16, Gfx.TEXT_DIM)
	l0.custom_minimum_size = Vector2(300, 0)
	head.add_child(l0)
	var l1 := UiTheme.label("Taste 1", 16, Gfx.TEXT_DIM)
	l1.custom_minimum_size = Vector2(200, 0)
	head.add_child(l1)
	head.add_child(UiTheme.label("Taste 2", 16, Gfx.TEXT_DIM))
	p.get_child(0).add_child(head)
	for pair in Settings.ACTIONS:
		var a: String = pair[0]
		var h := UiTheme.hbox(20)
		var l := UiTheme.label(str(pair[1]), 19)
		l.custom_minimum_size = Vector2(300, 0)
		h.add_child(l)
		for slot in 2:
			var b := Button.new()
			b.custom_minimum_size = Vector2(200, 40)
			b.add_theme_font_override("font", Gfx.font_body())
			b.add_theme_font_size_override("font_size", 18)
			b.text = Settings.key_name(int(Settings.keys[a][slot]))
			b.pressed.connect(_start_capture.bind(a, slot, b))
			key_buttons["%s:%d" % [a, slot]] = b
			h.add_child(b)
		p.get_child(0).add_child(h)
	var reset := UiTheme.button("Standardbelegung", func() -> void:
		Settings.reset_keys()
		_refresh_keys(), 300)
	p.get_child(0).add_child(reset)
	p.get_child(0).add_child(UiTheme.label("Feld anklicken, dann neue Taste drücken (Esc bricht ab). Doppelt belegte Tasten werden getauscht.", 15, Gfx.TEXT_DIM))
	return p


func _tab_touch() -> Control:
	var p := _page("Touch")
	_row(p, "Touch-Steuerung", _option(["Automatisch", "Immer an", "Aus"], Settings.touch_mode, func(i: int) -> void: Settings.touch_mode = i))
	_row(p, "Deckkraft der Tasten", _slider(Settings.touch_opacity, func(x: float) -> void: Settings.touch_opacity = maxf(0.2, x)))
	p.get_child(0).add_child(UiTheme.label("Links: Stick zum Laufen (nach unten = durch Plattformen fallen).\nRechts: Hieb, Sprung, Rolle, Block, Puls, Antikörper, Heilung. Oben rechts: Pause.", 17, Gfx.TEXT_DIM))
	return p


func _tab_pad() -> Control:
	var p := _page("Gamepad & Maus")
	var rows := [
		["Laufen", "D-Pad / linker Stick"], ["Springen", "A  (oder D-Pad hoch)"], ["Angriff", "X"],
		["Blocken / Parieren", "LB / L2"], ["Ausweichrolle", "B"], ["Zytokin-Puls", "Y"],
		["Antikörper-Wurf", "RB"], ["Zellreparatur", "R2 / rechter Stick drücken"], ["Pause / Menü", "Start oder Select"],
		["Menü: Bestätigen / Zurück", "A / B"],
		["Maus: Angriff / Block", "Linksklick / Rechtsklick"], ["Maus: Rolle", "Mittelklick"],
		["Maus: Fähigkeiten", "Seitentasten 1 / 2"],
	]
	for r in rows:
		var h := UiTheme.hbox(20)
		var l := UiTheme.label(str(r[0]), 18)
		l.custom_minimum_size = Vector2(380, 0)
		h.add_child(l)
		h.add_child(UiTheme.label(str(r[1]), 18, Gfx.GOLD))
		p.get_child(0).add_child(h)
	p.get_child(0).add_child(UiTheme.label("Bluetooth-D-Pads werden als Gamepad erkannt.", 15, Gfx.TEXT_DIM))
	# Eingabetest: zeigt live, was das Spiel empfängt (hilft bei Handhelds
	# und Controllern, die ihre Tasten ungewöhnlich melden).
	pad_list = UiTheme.label(_pad_names(), 16, Gfx.TEXT_DIM)
	p.get_child(0).add_child(pad_list)
	pad_probe = UiTheme.label("Eingabetest: beliebige Taste drücken …", 18, Gfx.TEXT)
	p.get_child(0).add_child(pad_probe)
	return p


func _pad_names() -> String:
	var ids := Input.get_connected_joypads()
	if ids.is_empty():
		return "Kein Gamepad verbunden."
	var parts: PackedStringArray = []
	for id in ids:
		parts.append("%d: %s" % [id, Input.get_joy_name(id)])
	return "Verbundene Gamepads – " + "   ".join(parts)


## Beschreibt ein Eingabeereignis für den Eingabetest (Gerät, Taste, Aktion).
static func describe_input(event: InputEvent) -> String:
	var what := ""
	if event is InputEventJoypadButton:
		what = "Gamepad-Taste %d" % (event as InputEventJoypadButton).button_index
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		what = "Gamepad-Achse %d = %.1f" % [jm.axis, jm.axis_value]
	elif event is InputEventKey:
		var k := event as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		what = "Taste %s (Code %d)" % [OS.get_keycode_string(code), int(code)]
	else:
		return ""
	var acts: PackedStringArray = []
	for pair in Settings.ACTIONS:
		if event.is_action(str(pair[0])):
			acts.append(str(pair[1]))
	return "%s · Gerät %d · %s" % [what, event.device, ", ".join(acts) if not acts.is_empty() else "keine Spielaktion"]


func _start_capture(a: String, slot: int, b: Button) -> void:
	capture_action = a
	capture_slot = slot
	capture_button = b
	b.text = "Taste drücken …"


## Wechselt den Reiter (Gamepad LB/RB, Bild↑/↓) und setzt den Fokus auf das
## erste bedienbare Element, damit D-Pad und A sofort weiterarbeiten.
func switch_tab(step: int) -> void:
	tabs.current_tab = wrapi(tabs.current_tab + step, 0, tabs.get_tab_count())
	Audio.play("ui_move")
	var page := tabs.get_current_tab_control()
	for c in page.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and ctl.is_visible_in_tree():
			ctl.grab_focus()
			return


func _tab_step(event: InputEvent) -> int:
	if not event.is_pressed() or event.is_echo():
		return 0
	if event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				return -1
			JOY_BUTTON_RIGHT_SHOULDER:
				return 1
	elif event is InputEventKey:
		match (event as InputEventKey).keycode:
			KEY_PAGEUP:
				return -1
			KEY_PAGEDOWN:
				return 1
	return 0


func _input(event: InputEvent) -> void:
	if capture_action == "" and is_visible_in_tree():
		var step := _tab_step(event)
		if step != 0:
			get_viewport().set_input_as_handled()
			switch_tab(step)
			return
	if pad_probe and is_instance_valid(pad_probe) and pad_probe.is_visible_in_tree() and event.is_pressed() \
			and not event.is_echo() and not (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) < 0.5):
		var txt := describe_input(event)
		if txt != "":
			pad_probe.text = "Zuletzt erkannt: " + txt
			pad_list.text = _pad_names()
	if capture_action == "":
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var k := event as InputEventKey
		get_viewport().set_input_as_handled()
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if code == KEY_ESCAPE:
			_refresh_keys()
		else:
			Settings.rebind(capture_action, capture_slot, code)
			_refresh_keys()
			Audio.play("ui_select")
		var b := capture_button
		capture_action = ""
		capture_slot = -1
		capture_button = null
		if b:
			b.grab_focus()


func _refresh_keys() -> void:
	for key in key_buttons:
		var parts: PackedStringArray = str(key).split(":")
		(key_buttons[key] as Button).text = Settings.key_name(int(Settings.keys[parts[0]][int(parts[1])]))


func _on_cancel() -> void:
	if capture_action != "":
		return
	Settings.save_settings()
	super._on_cancel()
