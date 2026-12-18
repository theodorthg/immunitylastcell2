class_name Terrain
extends Node2D
## Zeichnet Boden, Wände, Plattformen und die Membranschleuse (Ausgang) eines Raums.
## Kollisionsdaten liegen im Raum (room.solids / room.platforms); hier nur Optik.

var width := 2400.0
var floor_y := 620.0
var platforms: Array[Rect2] = []
var zone := {}
var gate_open := 0.0     ## 0 = geschlossen, 1 = offen
var t := 0.0
var live: Live           ## bewegte Details (Zilien, Fäden, Schleuse)


## Leistung: Der große, statische Teil (Boden, Wände, Plattformen) wird nur
## einmal gezeichnet und von der Grafikkarte zwischengespeichert. Nur die
## kleinen bewegten Details zeichnet dieses Kind-Node jedes Frame neu – und
## davon nur, was gerade im Bild ist.
class Live:
	extends Node2D
	var terrain: Terrain

	func _draw() -> void:
		if PerfOverlay.off.has("terrain"):
			return
		terrain._draw_live(self)


func setup(p_width: float, p_floor: float, p_platforms: Array[Rect2], p_zone: Dictionary) -> void:
	width = p_width
	floor_y = p_floor
	platforms = p_platforms
	zone = p_zone
	queue_redraw()
	if live == null:
		live = Live.new()
		live.terrain = self
		add_child(live)


func _process(delta: float) -> void:
	t += delta
	live.queue_redraw()


## Sichtbarer x-Bereich in Weltkoordinaten (mit Rand).
func _visible_x() -> Vector2:
	var inv := get_canvas_transform().affine_inverse()
	var vr := get_viewport_rect()
	var a := inv * vr.position
	var b := inv * vr.end
	return Vector2(minf(a.x, b.x) - 80.0, maxf(a.x, b.x) + 80.0)


func _draw_live(ci: CanvasItem) -> void:
	var fc: Color = zone["floor"]
	var acc: Color = zone["accent"]
	var vis := _visible_x()
	# Zilien / Noppen an der Oberkante
	var first := maxi(0, int((vis.x + 300.0) / 70.0) - 1)
	var last := mini(int(width / 70.0) + 10, int((vis.y + 300.0) / 70.0) + 1)
	for i in range(first, last):
		var cx := -300.0 + i * 70.0 + Gfx.hash01(i * 3.3) * 40.0
		var cy := floor_y + 4.0
		var sway := sin(t * 2.0 + i) * 3.0
		Gfx.line(ci, Vector2(cx, cy), Vector2(cx + sway, cy - 7.0 - Gfx.hash01(i) * 5.0), Color(acc.r, acc.g, acc.b, 0.45), 2.0)
	# herabhängende Fäden der Plattformen
	for p in platforms:
		if p.end.x < vis.x or p.position.x > vis.y:
			continue
		for i in int(p.size.x / 30.0):
			var hx := p.position.x + 15.0 + i * 30.0
			var hl := 10.0 + Gfx.hash01(hx) * 22.0
			var sway := sin(t * 1.5 + hx) * 3.0
			Gfx.line(ci, Vector2(hx, p.end.y), Vector2(hx + sway, p.end.y + hl), Color(fc.r, fc.g, fc.b, 0.8), 3.0)
			Gfx.disc(ci, Vector2(hx + sway, p.end.y + hl), 2.5, Color(acc.r, acc.g, acc.b, 0.5))
	if width - 34.0 > vis.x - 200.0:
		_draw_gate(ci, acc)


func _draw() -> void:
	var fc: Color = zone["floor"]
	var acc: Color = zone["accent"]
	var dark := fc.darkened(0.55)
	# Boden
	var top := PackedVector2Array()
	var x := -500.0
	while x <= width + 500.0:
		top.append(Vector2(x, floor_y + 3.0 + sin(x * 0.013) * 2.5 + (Gfx.hash01(floorf(x / 40.0)) - 0.5) * 3.0))
		x += 40.0
	var poly := top.duplicate()
	poly.append(Vector2(width + 500.0, floor_y + 700.0))
	poly.append(Vector2(-500.0, floor_y + 700.0))
	draw_colored_polygon(poly, dark)
	var inner := PackedVector2Array()
	for p in top:
		inner.append(p + Vector2(0, 6))
	inner.append(Vector2(width + 500.0, floor_y + 60.0))
	inner.append(Vector2(-500.0, floor_y + 60.0))
	draw_colored_polygon(inner, fc)
	draw_polyline(top, acc.darkened(0.15), 4.0)
	draw_polyline(top, Color(1, 0.85, 0.8, 0.5), 1.5)
	# Adern im Boden
	for i in int(width / 160.0) + 6:
		var bx := -400.0 + i * 160.0 + Gfx.hash01(i * 1.7) * 80.0
		var by := floor_y + 22.0 + Gfx.hash01(i * 2.9) * 40.0
		var pts := PackedVector2Array()
		for k in 6:
			pts.append(Vector2(bx + k * 22.0, by + sin(k * 1.3 + i) * 8.0))
		draw_polyline(pts, Color(acc.r, acc.g * 0.6, acc.b * 0.6, 0.35), 2.0)
		Gfx.disc(self, Vector2(bx + 30, by + 50), 6.0 + Gfx.hash01(i * 4.4) * 8.0, Color(fc.r * 0.7, fc.g * 0.7, fc.b * 0.7))
	# Wände
	_draw_wall(-1, fc, acc, dark)
	_draw_wall(1, fc, acc, dark)
	# Plattformen (Membranbrücken)
	for p in platforms:
		_draw_platform(p, fc, acc)


func _draw_wall(side: int, fc: Color, acc: Color, dark: Color) -> void:
	var edge_x := 0.0 if side < 0 else width
	var pts := PackedVector2Array()
	var y := -400.0
	while y <= floor_y + 10.0:
		var bump := sin(y * 0.02 + side) * 10.0 + (Gfx.hash01(y * 0.1 + side) - 0.5) * 8.0
		pts.append(Vector2(edge_x - side * (6.0 + bump), y))
		y += 30.0
	var far_x := edge_x + side * 600.0
	var poly := pts.duplicate()
	poly.append(Vector2(far_x, floor_y + 10.0))
	poly.append(Vector2(far_x, -400.0))
	draw_colored_polygon(poly, dark)
	draw_polyline(pts, Color(acc.r, acc.g, acc.b, 0.5), 3.0)


func _draw_platform(p: Rect2, fc: Color, acc: Color) -> void:
	var c := fc.lightened(0.08)
	var outline := fc.darkened(0.6)
	var r := 12.0
	draw_rect(Rect2(p.position.x + r, p.position.y - 2, p.size.x - 2 * r, p.size.y + 4), outline)
	Gfx.disc(self, Vector2(p.position.x + r, p.position.y + r - 2), r + 2, outline)
	Gfx.disc(self, Vector2(p.end.x - r, p.position.y + r - 2), r + 2, outline)
	draw_rect(Rect2(p.position.x + r, p.position.y, p.size.x - 2 * r, p.size.y), c)
	Gfx.disc(self, Vector2(p.position.x + r, p.position.y + r - 2), r, c)
	Gfx.disc(self, Vector2(p.end.x - r, p.position.y + r - 2), r, c)
	Gfx.line(self, Vector2(p.position.x + 6, p.position.y + 1), Vector2(p.end.x - 6, p.position.y + 1), Color(1, 0.8, 0.75, 0.7), 2.5)
	Gfx.glow(self, p.get_center() + Vector2(0, 14), p.size.x * 0.5, Color(acc.r, acc.g, acc.b, 0.08))


## Membranschleuse am rechten Raumende: Irisblende, die sich nach dem Sieg öffnet.
func _draw_gate(ci: CanvasItem, acc: Color) -> void:
	var cx := width - 34.0
	var cy := floor_y - 150.0
	var h := 150.0
	var open := gate_open
	var col_closed := Color(0.85, 0.2, 0.25)
	var col_open := Color(0.5, 1.0, 0.6)
	var c := col_closed.lerp(col_open, open)
	Gfx.glow(ci, Vector2(cx, cy), 170.0, Color(c.r, c.g, c.b, 0.18 + 0.08 * sin(t * 3.0)))
	ci.draw_rect(Rect2(cx - 40, cy - h - 30, 80, 2 * h + 30), Color(0.12, 0.02, 0.03))
	var petals := 7
	for i in petals:
		var a := TAU * float(i) / float(petals) + t * 0.2
		var inner_r := lerpf(6.0, 120.0, open)
		var p1 := Vector2(cx, cy) + Vector2(cos(a) * inner_r * 0.3, sin(a) * inner_r)
		var p2 := Vector2(cx, cy) + Vector2(cos(a + 0.9) * 34.0, sin(a + 0.9) * h)
		var p3 := Vector2(cx, cy) + Vector2(cos(a - 0.4) * 34.0, sin(a - 0.4) * h)
		# draw_primitive statt draw_colored_polygon: keine Triangulierung, also
		# auch bei (fast) entarteten Dreiecken keine Fehlermeldung
		var pc := Color(0.45, 0.08, 0.1).lerp(Color(0.25, 0.1, 0.1), open)
		ci.draw_primitive(PackedVector2Array([p1, p2, p3]), PackedColorArray([pc, pc, pc]), PackedVector2Array())
		Gfx.line(ci, p1, p2, Color(c.r, c.g, c.b, 0.6), 2.0)
	ci.draw_arc(Vector2(cx, cy), 36.0, 0, TAU, 24, Color(c.r, c.g, c.b, 0.8), 4.0)
	if open > 0.9:
		var arrow := Vector2(cx - 90.0 + sin(t * 4.0) * 8.0, floor_y - 60.0)
		ci.draw_colored_polygon(PackedVector2Array([arrow + Vector2(-14, -14), arrow + Vector2(10, 0), arrow + Vector2(-14, 14)]),
			Color(0.6, 1.0, 0.7, 0.8))
