class_name UiTheme
extends RefCounted
## Baut das einheitliche UI-Theme (dunkelrot, goldener Fokus, Cinzel-Schrift)
## und bietet kleine Fabrikfunktionen für Buttons, Labels und Panels.

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var th := Theme.new()
	th.default_font = Gfx.font_body()
	th.default_font_size = 20
	var title := Gfx.font_title(true)

	var normal := _box(Color(0.14, 0.025, 0.04, 0.88), Color(0.5, 0.12, 0.14), 2)
	var hover := _box(Color(0.26, 0.05, 0.07, 0.95), Color(0.95, 0.75, 0.4), 2)
	var focus := _box(Color(0.26, 0.05, 0.07, 0.0), Color(1.0, 0.82, 0.45), 3)
	focus.draw_center = false
	focus.expand_margin_left = 3
	focus.expand_margin_right = 3
	focus.expand_margin_top = 3
	focus.expand_margin_bottom = 3
	var pressed := _box(Color(0.08, 0.01, 0.02, 0.95), Color(1.0, 0.82, 0.45), 2)
	var disabled := _box(Color(0.1, 0.03, 0.04, 0.6), Color(0.3, 0.12, 0.13), 2)
	for cls in ["Button", "OptionButton", "CheckButton"]:
		th.set_stylebox("normal", cls, normal)
		th.set_stylebox("hover", cls, hover)
		th.set_stylebox("focus", cls, focus)
		th.set_stylebox("pressed", cls, pressed)
		th.set_stylebox("disabled", cls, disabled)
		th.set_stylebox("hover_pressed", cls, pressed)
		th.set_color("font_color", cls, Gfx.TEXT)
		th.set_color("font_hover_color", cls, Gfx.GOLD)
		th.set_color("font_focus_color", cls, Gfx.GOLD)
		th.set_color("font_pressed_color", cls, Color(1, 0.95, 0.8))
		th.set_color("font_disabled_color", cls, Color(0.45, 0.35, 0.35))
	th.set_font("font", "Button", title)
	th.set_font_size("font_size", "Button", 24)
	th.set_font("font", "OptionButton", Gfx.font_body())
	th.set_color("font_color", "Label", Gfx.TEXT)
	th.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))

	var panel := _box(Color(0.06, 0.01, 0.015, 0.92), Color(0.45, 0.1, 0.12), 2)
	panel.content_margin_left = 24
	panel.content_margin_right = 24
	panel.content_margin_top = 18
	panel.content_margin_bottom = 18
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_stylebox("panel", "Panel", panel)

	var le := _box(Color(0.05, 0.01, 0.02, 0.95), Color(0.55, 0.15, 0.17), 2)
	var le_focus := _box(Color(0.08, 0.02, 0.03, 0.95), Color(1.0, 0.82, 0.45), 2)
	th.set_stylebox("normal", "LineEdit", le)
	th.set_stylebox("focus", "LineEdit", le_focus)
	th.set_color("font_color", "LineEdit", Gfx.TEXT)
	th.set_font_size("font_size", "LineEdit", 24)

	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(0.25, 0.05, 0.07)
	slider.content_margin_top = 4
	slider.content_margin_bottom = 4
	slider.set_corner_radius_all(3)
	var slider_fill := slider.duplicate() as StyleBoxFlat
	slider_fill.bg_color = Color(0.8, 0.25, 0.25)
	th.set_stylebox("slider", "HSlider", slider)
	th.set_stylebox("grabber_area", "HSlider", slider_fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	var focus_s := focus.duplicate() as StyleBoxFlat
	th.set_stylebox("focus", "HSlider", focus_s)

	var tab_sel := _box(Color(0.24, 0.05, 0.07, 1.0), Color(1.0, 0.82, 0.45), 2)
	var tab_un := _box(Color(0.1, 0.02, 0.03, 0.9), Color(0.4, 0.1, 0.12), 2)
	th.set_stylebox("tab_selected", "TabContainer", tab_sel)
	th.set_stylebox("tab_unselected", "TabContainer", tab_un)
	th.set_stylebox("tab_hovered", "TabContainer", hover)
	th.set_stylebox("tab_focus", "TabContainer", focus)
	th.set_stylebox("panel", "TabContainer", panel)
	th.set_font("font", "TabContainer", title)
	th.set_font_size("font_size", "TabContainer", 20)
	th.set_color("font_selected_color", "TabContainer", Gfx.GOLD)
	th.set_color("font_unselected_color", "TabContainer", Gfx.TEXT_DIM)
	th.set_color("font_hovered_color", "TabContainer", Gfx.TEXT)
	th.set_stylebox("tab_selected", "TabBar", tab_sel)
	th.set_stylebox("tab_unselected", "TabBar", tab_un)

	var pm := _box(Color(0.08, 0.015, 0.02, 0.98), Color(0.6, 0.15, 0.18), 2)
	th.set_stylebox("panel", "PopupMenu", pm)
	th.set_color("font_color", "PopupMenu", Gfx.TEXT)
	th.set_color("font_hover_color", "PopupMenu", Gfx.GOLD)
	th.set_stylebox("hover", "PopupMenu", hover)
	th.set_font_size("font_size", "PopupMenu", 20)

	# Gut sichtbare Scrollleiste: Spieler sollen erkennen, dass es weitergeht
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(0.85, 0.3, 0.3)
	sc.set_corner_radius_all(5)
	sc.content_margin_left = 6
	sc.content_margin_right = 6
	var sc_hi := sc.duplicate() as StyleBoxFlat
	sc_hi.bg_color = Gfx.GOLD
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.2, 0.04, 0.06)
	track.set_corner_radius_all(5)
	track.content_margin_left = 6
	track.content_margin_right = 6
	th.set_stylebox("grabber", "VScrollBar", sc)
	th.set_stylebox("grabber_highlight", "VScrollBar", sc_hi)
	th.set_stylebox("grabber_pressed", "VScrollBar", sc_hi)
	th.set_stylebox("scroll", "VScrollBar", track)
	_theme = th
	return th


static func _box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(4)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.anti_aliasing = true
	return s


static func button(text: String, cb: Callable, min_w := 360.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 54)
	b.pressed.connect(func() -> void:
		Audio.play("ui_select")
		cb.call())
	b.focus_entered.connect(func() -> void: Audio.play("ui_move", -8.0))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	return b


static func label(text: String, size := 20, color := Gfx.TEXT, title_font := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if title_font:
		l.add_theme_font_override("font", Gfx.font_title(true))
	l.horizontal_alignment = align
	return l


static func title(text: String, size := 54, color := Gfx.TEXT) -> Label:
	var l := label(text, size, color, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


## Vollflächiger Container, der seinen Inhalt mittig hält.
static func centered(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(child)
	return c


static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	return v


static func hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func roman(n: int) -> String:
	var vals := [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]
	var out := ""
	for v in vals:
		while n >= int(v[0]):
			out += str(v[1])
			n -= int(v[0])
	return out
