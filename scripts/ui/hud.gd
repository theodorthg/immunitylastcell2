class_name Hud
extends Control
## Spielanzeige: Lebens-, Ausdauer- und ATP-Balken, Reparatur-Ladungen,
## Fähigkeiten, Raum, Zeit, Tode, Boss-Leiste, Raumtitel, Meldungen, Hinweise.

signal pause_pressed

var game: Game
var hp_lag := 1.0
var boss: Enemy
var boss_lag := 1.0
var msg_text := ""
var msg_color := Color.WHITE
var msg_t := 0.0
var title_main := ""
var title_sub := ""
var title_t := 0.0
var hint_text := ""
var hint_t := 0.0
var pause_btn: Button
var hurt_flash := 0.0
var _last_hp := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.custom_minimum_size = Vector2(54, 48)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.position = Vector2(-70, 76)
	pause_btn.tooltip_text = "Pause (Esc)"
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(pause_btn)


func show_title(main: String, sub: String) -> void:
	title_main = main
	title_sub = sub
	title_t = 4.0


func show_message(text: String, c := Color.WHITE, dur := 2.6) -> void:
	msg_text = text
	msg_color = c
	msg_t = dur


func show_hint(text: String, dur := 9.0) -> void:
	hint_text = text
	hint_t = dur


func _process(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	title_t = maxf(0.0, title_t - delta)
	hint_t = maxf(0.0, hint_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)
	var pl: Player = game.player if game else null
	if pl:
		var f := pl.hp / pl.max_hp
		if _last_hp >= 0.0 and pl.hp < _last_hp:
			hurt_flash = 0.35
		_last_hp = pl.hp
		hp_lag = f if f > hp_lag else move_toward(hp_lag, f, delta * 0.35)
	if boss and is_instance_valid(boss):
		var bf := boss.hp / boss.max_hp
		boss_lag = bf if bf > boss_lag else move_toward(boss_lag, bf, delta * 0.25)
	queue_redraw()


func _bar(pos: Vector2, w: float, h: float, frac: float, lag: float, c: Color) -> void:
	draw_rect(Rect2(pos - Vector2(2, 2), Vector2(w + 4, h + 4)), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.12, 0.02, 0.03, 0.9))
	if lag > frac:
		draw_rect(Rect2(pos, Vector2(w * lag, h)), Color(1, 0.9, 0.8, 0.7))
	draw_rect(Rect2(pos, Vector2(w * clampf(frac, 0.0, 1.0), h)), c)
	draw_rect(Rect2(pos, Vector2(w * clampf(frac, 0.0, 1.0), h * 0.35)), Color(1, 1, 1, 0.18))


func _draw() -> void:
	if PerfOverlay.off.has("hud"):
		return
	if game == null or game.player == null or game.room == null:
		return
	var pl := game.player
	var s := size
	var font := Gfx.font_body()
	var tfont := Gfx.font_title(true)
	if hurt_flash > 0.0:
		var a := hurt_flash / 0.35 * 0.35
		for i in 6:
			var m := 18.0 * i
			draw_rect(Rect2(Vector2(m, m), s - Vector2(m, m) * 2.0), Color(0.8, 0.0, 0.0, a * (1.0 - i / 6.0)), false, 18.0)
	# --- oben links: Name, Balken ---
	var x := 24.0
	var y := 20.0
	draw_string_outline(tfont, Vector2(x, y + 20), pl.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
	draw_string(tfont, Vector2(x, y + 20), pl.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, pl.color)
	var hp_w := 260.0 + (pl.max_hp - 100.0) * 0.8
	_bar(Vector2(x, y + 30), hp_w, 16, pl.hp / pl.max_hp, hp_lag, Color(0.85, 0.12, 0.12))
	draw_string(font, Vector2(x + hp_w + 10, y + 44), "%d" % int(ceil(pl.hp)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Gfx.TEXT)
	_bar(Vector2(x, y + 54), 220.0 + (pl.max_stamina - 100.0), 10, pl.stamina / pl.max_stamina, 0.0, Color(0.75, 0.85, 0.3))
	_bar(Vector2(x, y + 70), 180.0, 10, pl.atp / pl.max_atp, 0.0, Color(0.3, 0.75, 1.0))
	draw_string(font, Vector2(x + 188, y + 80), "ATP", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.5, 0.85, 1.0))
	# Reparatur-Ladungen
	for i in pl.max_heal:
		var c := Vector2(x + 12 + i * 26, y + 104)
		var full := i < pl.heal_charges
		Gfx.disc(self, c, 10, Color(0, 0, 0, 0.6))
		Gfx.disc(self, c, 8, Color(0.45, 1.0, 0.55) if full else Color(0.2, 0.25, 0.2))
		if full:
			Gfx.disc(self, c + Vector2(-2, -2), 3, Color(0.9, 1, 0.9, 0.8))
	# Fähigkeiten
	var sk_y := y + 104
	var sx := x + 20 + pl.max_heal * 26
	_skill_icon(Vector2(sx + 20, sk_y), "Puls", _short_hint("skill1"), pl.atp >= Player.PULSE_COST, pl.color)
	_skill_icon(Vector2(sx + 70, sk_y), "Anti", _short_hint("skill2"), pl.atp >= Player.ANTIBODY_COST, Color(0.6, 0.9, 1.0))
	# Mutationen
	var mx := x
	var my := y + 134
	var r := game.run
	for id in r.picks:
		var bc := Evolution.branch_color(str(id))
		Gfx.disc(self, Vector2(mx + 7, my), 6, Color(0, 0, 0, 0.6))
		Gfx.disc(self, Vector2(mx + 7, my), 5, bc)
		mx += 15
	# --- oben rechts: Raum, Zeit, Tode ---
	var rx := s.x - 24.0
	var room_txt := "%s · %s" % [UiTheme.roman(game.room.index + 1), str(game.room.def["name"])]
	_text_right(tfont, Vector2(rx, 34), room_txt, 20, Gfx.TEXT)
	_text_right(font, Vector2(rx - 80, 62), SaveData.format_time(r.time), 22, Gfx.GOLD)
	_text_right(font, Vector2(rx - 80, 88), "Tode: %d   Biomasse: %d" % [r.deaths, r.biomass], 16, Gfx.TEXT_DIM)
	if not game.room.cleared and game.room.index != RoomData.BOSS_ROOM:
		_text_right(font, Vector2(rx - 80, 110), "Bakterien: %d" % game.room.alive_enemies(), 16, Color(1.0, 0.6, 0.5))
	# --- Boss-Leiste ---
	if boss and is_instance_valid(boss) and not boss.removed:
		var bw := minf(760.0, s.x - 200.0)
		var bx := (s.x - bw) * 0.5
		var by := s.y - 64.0
		var ph := 1
		if "phase" in boss:
			ph = int(boss.get("phase"))
		draw_string_outline(tfont, Vector2(bx, by - 10), "SEPTIKOR – DIE RESISTENTE MUTTERKOLONIE", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.8))
		draw_string(tfont, Vector2(bx, by - 10), "SEPTIKOR – DIE RESISTENTE MUTTERKOLONIE", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Gfx.TEXT)
		_text_right(font, Vector2(bx + bw, by - 10), "Phase %s" % UiTheme.roman(ph), 16, Color(1.0, 0.5, 0.5))
		_bar(Vector2(bx, by), bw, 14, boss.hp / boss.max_hp, boss_lag, Color(0.75, 0.15, 0.55))
	# --- Raumtitel (Souls-Stil) ---
	if title_t > 0.0 and game.state == "play":
		var a := clampf(minf((4.0 - title_t) / 0.6, title_t / 0.9), 0.0, 1.0)
		var cy := s.y * 0.36
		draw_rect(Rect2(0, cy - 60, s.x, 120), Color(0, 0, 0, 0.45 * a))
		Gfx.text_center(self, tfont, Vector2(s.x * 0.5, cy - 14), title_main, 46, Color(0.98, 0.92, 0.88, a), 8, Color(0, 0, 0, a))
		Gfx.text_center(self, Gfx.font_title(false), Vector2(s.x * 0.5, cy + 34), title_sub, 22, Color(1.0, 0.6, 0.55, a), 5, Color(0, 0, 0, a))
	# --- Meldungen ---
	if msg_t > 0.0:
		var a2 := clampf(msg_t / 0.5, 0.0, 1.0)
		Gfx.text_center(self, tfont, Vector2(s.x * 0.5, s.y * 0.2), msg_text, 26, Color(msg_color.r, msg_color.g, msg_color.b, a2), 6, Color(0, 0, 0, a2 * 0.9))
	# --- Hinweise ---
	if hint_t > 0.0 and hint_text != "" and game.state == "play":
		var a3 := clampf(hint_t / 0.8, 0.0, 1.0)
		var lines := hint_text.split("\n")
		# oben mittig, damit die Hinweise das Kampfgeschehen am Boden nicht verdecken
		var hy := 64.0
		var fs := 19
		var w := 0.0
		for line in lines:
			w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		# Zwischen Lebensbalken (links) und Raum/Zeit (rechts) ist nur begrenzt Platz.
		# Passt der Hinweis nicht hinein, rutscht er unter die beiden HUD-Spalten.
		if w + 36.0 > s.x - 2.0 * 330.0:
			hy = 150.0
			while w + 36.0 > s.x - 40.0 and fs > 13:
				fs -= 1
				w = 0.0
				for line in lines:
					w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var lh := fs + 7.0
		draw_rect(Rect2((s.x - w) * 0.5 - 18, hy - 22, w + 36, lines.size() * lh + 16), Color(0, 0, 0, 0.55 * a3))
		for i in lines.size():
			Gfx.text_center(self, font, Vector2(s.x * 0.5, hy - 6 + i * lh), lines[i], fs, Color(1, 0.95, 0.85, a3))


func _text_right(font: Font, pos: Vector2, text: String, size_v: int, c: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_v).x
	draw_string_outline(font, pos - Vector2(w, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_v, 5, Color(0, 0, 0, 0.75))
	draw_string(font, pos - Vector2(w, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_v, c)


func _skill_icon(c: Vector2, name: String, key: String, ready: bool, col: Color) -> void:
	Gfx.disc(self, c, 17, Color(0, 0, 0, 0.65))
	draw_arc(c, 16, 0, TAU, 24, col if ready else Color(0.3, 0.3, 0.35), 2.5)
	if name == "Puls":
		draw_arc(c, 8, 0, TAU, 16, col if ready else Color(0.35, 0.35, 0.4), 2.0)
		Gfx.disc(self, c, 3, col if ready else Color(0.35, 0.35, 0.4))
	else:
		var k := col if ready else Color(0.35, 0.35, 0.4)
		Gfx.line(self, c + Vector2(0, 8), c + Vector2(0, -1), k, 2.5)
		Gfx.line(self, c + Vector2(0, -1), c + Vector2(-6, -8), k, 2.5)
		Gfx.line(self, c + Vector2(0, -1), c + Vector2(6, -8), k, 2.5)
	var font := Gfx.font_body()
	var w := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, c + Vector2(-w * 0.5, 30), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gfx.TEXT_DIM)


## Tastenhinweis am Fähigkeitssymbol – passend zum zuletzt benutzten Gerät.
func _short_hint(action: String) -> String:
	if game and game.last_device == "pad":
		return Settings.pad_hint(action).get_slice(" /", 0)
	return Settings.hint(action)
