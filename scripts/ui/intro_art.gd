class_name IntroArt
extends Control
## Animiertes Intro-/Menübild. Verwendet die echten Spielfiguren (Player, Boss,
## Bakterien) vergrößert – so passt das Titelbild immer zum Spiel.

var t := 0.0
var show_title := true
var dim := 0.0               ## 0..1 abdunkeln (Hauptmenü)
var hero: Player
var boss: Enemy
var swarm: Array[Enemy] = []
var hero_color := Color(0.55, 0.9, 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	boss = Enemy.create("boss")
	boss.on_floor = true
	boss.facing = -1
	boss.modulate = Color(0.55, 0.45, 0.55)
	add_child(boss)
	var kinds := ["coccus", "bacillus", "spirillum", "flagellate", "brute", "coccus", "spirillum"]
	for i in kinds.size():
		var e := Enemy.create(kinds[i])
		e.on_floor = true
		e.facing = -1
		e.anim_t = i * 0.7
		e.modulate = Color(0.42, 0.3, 0.32)
		e.elite = i == 4
		add_child(e)
		swarm.append(e)
	hero = Player.new()
	hero.on_floor = true
	hero.color = Settings.player_color()
	add_child(hero)
	_layout()
	resized.connect(_layout)


func set_hero_color(c: Color) -> void:
	hero.color = c


func _layout() -> void:
	var s := size if size.x > 10.0 else Vector2(1280, 720)
	var k := s.y / 720.0
	boss.position = Vector2(s.x * 0.74, s.y * 0.86)
	boss.scale = Vector2(1.75, 1.75) * k
	for i in swarm.size():
		var e := swarm[i]
		e.position = Vector2(s.x * (0.5 + 0.065 * i) + (i % 2) * 20.0, s.y * (0.9 + 0.012 * (i % 3)))
		e.scale = Vector2(1.05, 1.05) * k * (0.85 + 0.1 * (i % 3))
	hero.position = Vector2(s.x * 0.27, s.y * 0.93)
	hero.scale = Vector2(3.4, 3.4) * k


func _process(delta: float) -> void:
	t += delta
	hero.anim_t += delta
	hero.cape_wave += delta * 2.0
	hero.queue_redraw()
	boss.anim_t += delta
	boss.queue_redraw()
	for e in swarm:
		e.anim_t += delta
		e.queue_redraw()
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x < 64.0 or s.y < 64.0:
		return  # vor dem ersten Layout ist die Größe 0 -> entartete Polygone
	# Hintergrund: Blutgefäß in der Tiefe
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray([Color(0.1, 0.01, 0.025), Color(0.16, 0.02, 0.04), Color(0.36, 0.04, 0.06), Color(0.22, 0.03, 0.05)]))
	Gfx.glow(self, Vector2(s.x * 0.72, s.y * 0.45), s.y * 0.9, Color(0.9, 0.12, 0.1, 0.35 + 0.08 * sin(t * 2.2)))
	Gfx.glow(self, Vector2(s.x * 0.22, s.y * 0.55), s.y * 0.6, Color(0.6, 0.85, 1.0, 0.12))
	# Gefäßwände
	for band in [[0.08, 1.0], [0.98, -1.0]]:
		var pts := PackedVector2Array()
		var x := -20.0
		while x <= s.x + 40.0:
			pts.append(Vector2(x, s.y * float(band[0]) + sin(x * 0.006 + t * 0.4) * 26.0 * float(band[1])))
			x += 40.0
		pts.append(Vector2(s.x + 40.0, s.y * float(band[0]) - s.y * 0.5 * float(band[1])))
		pts.append(Vector2(-20.0, s.y * float(band[0]) - s.y * 0.5 * float(band[1])))
		draw_colored_polygon(pts, Color(0.2, 0.02, 0.04))
	# treibende Erythrozyten
	for i in 26:
		var sp := 14.0 + Gfx.hash01(i * 1.3) * 40.0
		var x := fposmod(Gfx.hash01(i * 3.7) * s.x * 1.2 - t * sp, s.x * 1.2) - s.x * 0.1
		var y := s.y * (0.12 + Gfx.hash01(i * 7.9) * 0.62) + sin(t * 0.7 + i) * 12.0
		var r := (8.0 + Gfx.hash01(i * 2.2) * 18.0) * s.y / 720.0
		var squash := absf(cos(t * 0.4 + i)) * 0.6 + 0.4
		draw_set_transform(Vector2(x, y), i * 0.5, Vector2(1.0, squash))
		Gfx.disc(self, Vector2.ZERO, r, Color(0.72, 0.07, 0.1, 0.8))
		Gfx.disc(self, Vector2.ZERO, r * 0.55, Color(0.42, 0.03, 0.05, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Boden
	var ground := PackedVector2Array()
	var gx := -20.0
	while gx <= s.x + 40.0:
		ground.append(Vector2(gx, s.y * 0.93 + sin(gx * 0.01) * 6.0))
		gx += 40.0
	var gpoly := ground.duplicate()
	gpoly.append(Vector2(s.x + 40.0, s.y + 10.0))
	gpoly.append(Vector2(-20.0, s.y + 10.0))
	draw_colored_polygon(gpoly, Color(0.26, 0.03, 0.05))
	draw_polyline(ground, Color(1.0, 0.5, 0.45, 0.5), 3.0)


## Titel und Vignette werden in einem eigenen Vordergrund-Control gezeichnet.
class Overlay:
	extends Control
	var art: IntroArt

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var s := size
		var t := art.t
		# Vignette
		for i in 8:
			var a := 0.08 + i * 0.02
			draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, 40 - i * 4)), Color(0, 0, 0, a))
			draw_rect(Rect2(Vector2(0, s.y - 40 + i * 4), Vector2(s.x, 40 - i * 4)), Color(0, 0, 0, a))
		if art.dim > 0.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, art.dim))
		if not art.show_title:
			return
		var k := s.y / 720.0
		var cx := s.x * 0.5
		var font := Gfx.font_title(true)
		var glow_a := 0.35 + 0.1 * sin(t * 2.0)
		Gfx.glow(self, Vector2(cx, 120 * k), 420.0 * k, Color(0.9, 0.1, 0.1, glow_a * 0.6))
		Gfx.text_center(self, font, Vector2(cx, 104 * k), "IMMUNITY", int(104 * k), Color(0.98, 0.94, 0.9), int(14 * k), Color(0.15, 0.0, 0.02))
		Gfx.text_center(self, Gfx.font_title(false), Vector2(cx, 178 * k), "THE  LAST  CELL", int(34 * k), Color(1.0, 0.55, 0.5), int(8 * k), Color(0.1, 0, 0))
		Gfx.text_center(self, font, Vector2(cx, 236 * k), "II", int(56 * k), Gfx.GOLD, int(10 * k), Color(0.2, 0.05, 0))
		Gfx.line(self, Vector2(cx - 260 * k, 208 * k), Vector2(cx - 50 * k, 208 * k), Color(1.0, 0.55, 0.5, 0.6), 2.0)
		Gfx.line(self, Vector2(cx + 50 * k, 208 * k), Vector2(cx + 260 * k, 208 * k), Color(1.0, 0.55, 0.5, 0.6), 2.0)


func make_overlay() -> Overlay:
	var o := Overlay.new()
	o.art = self
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return o
