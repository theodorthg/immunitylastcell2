class_name RoomBackground
extends Node2D
## Parallax-Hintergrund: Farbverlauf, ferne und mittlere Organstrukturen je
## Körperregion (Motiv der Zone) und treibende rote Blutkörperchen.
## Jede Ebene ist ein eigener Node2D, der gegen die Kamera verschoben wird.
## Statische Ebenen werden beim Raumaufbau einmal in Texturkacheln „gebacken“
## (SubViewport, UPDATE_ONCE) und danach nur noch als wenige Bilder gezeichnet
## – sonst setzt jedes Detail jedes Frame einen eigenen Draw-Call ab, was im
## Browser die Bildrate halbiert (siehe docs/adr/0013, docs/technik/leistung.md).

class Layer:
	extends Node2D
	var factor := 0.5
	var painter: Callable
	var animated := false
	var baked := false
	var t := 0.0

	func _process(delta: float) -> void:
		if animated:
			t += delta
			queue_redraw()

	func _draw() -> void:
		if PerfOverlay.off.has("bg") or baked:
			return
		painter.call(self)


var zone := {}
var width := 2400.0
var floor_y := 620.0
var layers: Array[Layer] = []
var view_size := Vector2(1280, 720)


func setup(p_zone: Dictionary, p_width: float, p_floor: float) -> void:
	zone = p_zone
	width = p_width
	floor_y = p_floor
	_add_layer(0.0, _paint_sky, false)
	var far := _add_layer(0.15, _paint_far, false)
	var mid := _add_layer(0.45, _paint_mid, zone["motif"] == "heart")
	_add_layer(0.7, _paint_cells, true)
	# Sichtbarer y-Bereich: Kamera zwischen limit_top und Boden, bei 4:3 bis ~960 px hoch
	_bake(far, Rect2(-220.0, -260.0, _span(0.15) + 260.0, 1300.0), 0.5)
	if not mid.animated:
		_bake(mid, Rect2(-120.0, -260.0, _span(0.45) + 180.0, 1300.0), 0.75)


func _add_layer(f: float, painter: Callable, animated: bool) -> Layer:
	var l := Layer.new()
	l.factor = f
	l.painter = painter
	l.animated = animated
	add_child(l)
	layers.append(l)
	return l


static var _premult: CanvasItemMaterial

## Zeichnet den Inhalt einer Ebene einmal in Texturkacheln (max. 2048 px breit,
## für mobile GPUs) mit Maßstab k und ersetzt die Ebene durch diese Bilder.
func _bake(l: Layer, rect: Rect2, k: float) -> void:
	if _premult == null:
		_premult = CanvasItemMaterial.new()
		# Ein transparenter SubViewport speichert vormultipliertes Alpha
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	var tex_w := int(ceil(rect.size.x * k))
	var tex_h := int(ceil(rect.size.y * k))
	var x := 0
	while x < tex_w:
		var w := mini(2048, tex_w - x)
		var vp := SubViewport.new()
		vp.size = Vector2i(w, tex_h)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var painter := Layer.new()
		painter.painter = l.painter
		painter.factor = l.factor
		painter.scale = Vector2(k, k)
		painter.position = -rect.position * k - Vector2(x, 0)
		vp.add_child(painter)
		l.add_child(vp)
		var spr := Sprite2D.new()
		spr.texture = vp.get_texture()
		spr.centered = false
		spr.position = rect.position + Vector2(x / k, 0.0)
		spr.scale = Vector2(1.0 / k, 1.0 / k)
		spr.material = _premult
		l.add_child(spr)
		x += w
	l.baked = true
	l.queue_redraw()


## Sichtbarer x-Bereich einer Ebene in ihren lokalen Koordinaten (mit Rand).
func _visible_x(l: CanvasItem, margin := 60.0) -> Vector2:
	var inv := l.get_global_transform_with_canvas().affine_inverse()
	var vs := l.get_viewport_rect().size
	var a := inv * Vector2.ZERO
	var b := inv * vs
	return Vector2(minf(a.x, b.x) - margin, maxf(a.x, b.x) + margin)


## Wird vom Raum mit der linken oberen Ecke des sichtbaren Bereichs aufgerufen.
func follow(cam_top_left: Vector2, p_view: Vector2) -> void:
	view_size = p_view
	for l in layers:
		l.position = Vector2(cam_top_left.x * (1.0 - l.factor), 0.0)
		if l.factor == 0.0:
			l.position.y = cam_top_left.y


func _span(f: float) -> float:
	return width * f + 2400.0


func _paint_sky(l: Layer) -> void:
	var top: Color = zone["top"]
	var bottom: Color = zone["bottom"]
	var w := view_size.x + 200.0
	var h := view_size.y + 200.0
	l.draw_polygon(PackedVector2Array([Vector2(-100, -100), Vector2(w, -100), Vector2(w, h), Vector2(-100, h)]),
		PackedColorArray([top, top, bottom, bottom]))


func _paint_far(l: Layer) -> void:
	var c: Color = zone["far"]
	var span := _span(0.15)
	var motif: String = zone["motif"]
	match motif:
		"vessel", "capillary":
			for band in [[60.0, 1.0], [560.0, -1.0]]:
				var pts := PackedVector2Array()
				var x := -200.0
				while x < span:
					pts.append(Vector2(x, band[0] + sin(x * 0.004) * 30.0 * band[1]))
					x += 60.0
				pts.append(Vector2(span, band[0] - 400.0 * band[1]))
				pts.append(Vector2(-200, band[0] - 400.0 * band[1]))
				l.draw_colored_polygon(pts, c.darkened(0.2))
			for i in 14:
				var x2 := Gfx.hash01(i * 3.7) * span
				Gfx.glow(l, Vector2(x2, 300.0 + Gfx.hash01(i * 1.3) * 200.0), 140.0, Color(c.r * 1.6, c.g * 1.4, c.b * 1.4, 0.25))
		"fibers":
			for i in int(span / 90.0):
				var x := i * 90.0
				Gfx.line(l, Vector2(x, -50), Vector2(x + 260, 760), c.darkened(0.15 * (i % 3)), 50.0)
		"lymph", "necrotic":
			for i in 12:
				var p := Vector2(Gfx.hash01(i * 5.1) * span, 120.0 + Gfx.hash01(i * 2.2) * 380.0)
				Gfx.blob(l, p, Vector2(140, 120) * (0.6 + Gfx.hash01(i)), c.darkened(0.1), 0.08, float(i))
		"alveoli":
			for i in 40:
				var p := Vector2(Gfx.hash01(i * 4.3) * span, Gfx.hash01(i * 8.1) * 620.0)
				var r := 40.0 + Gfx.hash01(i * 2.7) * 90.0
				l.draw_arc(p, r, 0, TAU, 32, c.lightened(0.05), 10.0)
		"villi":
			for i in int(span / 70.0):
				var x := i * 70.0
				var hgt := 160.0 + Gfx.hash01(i * 1.9) * 200.0
				Gfx.capsule(l, Vector2(x, 760), Vector2(x + 10, 760 - hgt), 26.0, c.darkened(0.1 * (i % 2)))
		"heart":
			for i in int(span / 160.0):
				var x := i * 160.0
				Gfx.line(l, Vector2(x, -50), Vector2(x + 40, 760), c.darkened(0.25), 70.0)


func _paint_mid(l: Layer) -> void:
	var c: Color = zone["mid"]
	var acc: Color = zone["accent"]
	var span := _span(0.45)
	var motif: String = zone["motif"]
	var pulse := 0.0
	if l.animated:
		pulse = maxf(0.0, sin(l.t * TAU * 1.1)) ** 6
	match motif:
		"vessel":
			for i in int(span / 520.0) + 1:
				var x := i * 520.0 + Gfx.hash01(i * 2.1) * 200.0
				var y := 140.0 + Gfx.hash01(i * 3.1) * 260.0
				var a := Vector2(x, y)
				var b := Vector2(x + 420.0, y + (Gfx.hash01(i * 4.1) - 0.5) * 260.0)
				Gfx.capsule(l, a, b, 34.0, c.darkened(0.35))
				Gfx.capsule(l, a, b, 26.0, c)
				Gfx.line(l, a + Vector2(0, -12), b + Vector2(0, -12), Color(acc.r, acc.g, acc.b, 0.25), 5.0)
		"capillary":
			for i in 30:
				var a := Vector2(Gfx.hash01(i * 1.1) * span, Gfx.hash01(i * 2.3) * 560.0)
				var pts := PackedVector2Array([a])
				for k in 5:
					pts.append(pts[pts.size() - 1] + Vector2(60.0 + Gfx.hash01(i * 7.0 + k) * 60.0, (Gfx.hash01(i * 3.0 + k) - 0.5) * 120.0))
				l.draw_polyline(pts, c.darkened(0.3), 12.0)
				l.draw_polyline(pts, c, 7.0)
				l.draw_polyline(pts, Color(acc.r, acc.g, acc.b, 0.3), 2.0)
		"fibers":
			for i in int(span / 240.0):
				var x := i * 240.0
				for k in 3:
					var a := Vector2(x + k * 22.0, -40)
					var b := Vector2(x + 180.0 + k * 22.0, 700)
					Gfx.line(l, a, b, c.darkened(0.15 * k), 18.0)
					for s in 12:
						var p := a.lerp(b, s / 12.0)
						Gfx.line(l, p + Vector2(-8, 0), p + Vector2(8, 0), Color(acc.r, acc.g, acc.b, 0.15), 2.0)
		"lymph":
			for i in int(span / 380.0) + 1:
				var p := Vector2(i * 380.0 + Gfx.hash01(i * 3.3) * 150.0, 200.0 + Gfx.hash01(i * 5.5) * 220.0)
				var r := 70.0 + Gfx.hash01(i * 1.7) * 50.0
				Gfx.blob(l, p, Vector2(r, r * 0.85), c.darkened(0.3), 0.06, float(i))
				Gfx.blob(l, p, Vector2(r, r * 0.85) * 0.8, c, 0.06, float(i))
				Gfx.glow(l, p, r * 0.9, Color(acc.r, acc.g, acc.b, 0.22))
				for k in 8:
					Gfx.disc(l, p + Vector2(Gfx.hash01(i * 9.0 + k) - 0.5, Gfx.hash01(i * 4.0 + k) - 0.5) * r * 1.2, 6.0, Color(acc.r, acc.g, acc.b, 0.3))
		"alveoli":
			for i in int(span / 300.0) + 1:
				var p := Vector2(i * 300.0 + Gfx.hash01(i * 3.9) * 120.0, 180.0 + Gfx.hash01(i * 6.6) * 260.0)
				for k in 5:
					var q := p + Vector2(cos(k * 1.3) * 60.0, sin(k * 1.3) * 50.0)
					Gfx.disc(l, q, 46.0, c.darkened(0.3))
					Gfx.disc(l, q, 38.0, c)
					l.draw_arc(q, 38.0, -2.4, -0.8, 12, Color(acc.r, acc.g, acc.b, 0.35), 4.0)
		"villi":
			for i in int(span / 120.0):
				var x := i * 120.0 + Gfx.hash01(i) * 40.0
				var hgt := 120.0 + Gfx.hash01(i * 2.3) * 160.0
				Gfx.capsule(l, Vector2(x, 0), Vector2(x - 10, hgt), 22.0, c.darkened(0.3))
				Gfx.capsule(l, Vector2(x, 0), Vector2(x - 10, hgt), 16.0, c)
		"necrotic":
			for i in int(span / 260.0) + 1:
				var p := Vector2(i * 260.0 + Gfx.hash01(i * 2.9) * 100.0, 120.0 + Gfx.hash01(i * 7.3) * 380.0)
				var pts := PackedVector2Array()
				for k in 7:
					var a := TAU * k / 7.0
					pts.append(p + Vector2(cos(a), sin(a)) * (40.0 + Gfx.hash01(i * 3.0 + k) * 50.0))
				l.draw_colored_polygon(pts, c.darkened(0.2))
				Gfx.glow(l, p, 70.0, Color(acc.r, acc.g, acc.b, 0.18))
		"heart":
			for i in int(span / 300.0) + 1:
				var x := i * 300.0 + Gfx.hash01(i * 2.0) * 80.0
				var w := 26.0 + pulse * 6.0
				Gfx.line(l, Vector2(x, -40), Vector2(x + 30, 330), c.darkened(0.35), w + 8.0)
				Gfx.line(l, Vector2(x, -40), Vector2(x + 30, 330), c, w)
				Gfx.line(l, Vector2(x + 30, 330), Vector2(x - 20, 560), Color(0.9, 0.75, 0.7, 0.5), 4.0)
			Gfx.glow(l, Vector2(span * 0.3, 300), 500.0, Color(1.0, 0.2, 0.15, 0.1 + pulse * 0.12))


## Treibende Blutzellen (Erythrozyten) und Blutplättchen.
func _paint_cells(l: Layer) -> void:
	var span := _span(0.7)
	var acc: Color = zone["accent"]
	var motif: String = zone["motif"]
	var count := 34 if motif != "necrotic" else 18
	var vis := _visible_x(l, 30.0)
	for i in count:
		var speed := 12.0 + Gfx.hash01(i * 1.9) * 30.0
		var x := fposmod(Gfx.hash01(i * 3.1) * span - l.t * speed, span)
		if x < vis.x or x > vis.y:
			continue  # nur zeichnen, was im Bild ist
		var y := 60.0 + Gfx.hash01(i * 5.7) * 480.0 + sin(l.t * 0.6 + i) * 14.0
		var r := 9.0 + Gfx.hash01(i * 2.2) * 10.0
		var rot := l.t * 0.3 + i
		var squash := absf(cos(rot)) * 0.6 + 0.4
		if motif == "necrotic":
			Gfx.disc(l, Vector2(x, y), r * 0.5, Color(0.6, 0.8, 0.3, 0.25))
			continue
		var cc := Color(0.75, 0.08, 0.1, 0.75)
		l.draw_set_transform(Vector2(x, y), rot * 0.3, Vector2(1.0, squash))
		Gfx.disc(l, Vector2.ZERO, r, cc)
		Gfx.disc(l, Vector2.ZERO, r * 0.55, Color(0.45, 0.03, 0.05, 0.8))
		Gfx.disc(l, Vector2(-r * 0.3, -r * 0.45), r * 0.28, Color(acc.r, acc.g, acc.b, 0.3))
		l.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 14:
		var x := fposmod(Gfx.hash01(i * 7.7) * span - l.t * 20.0, span)
		var y := 80.0 + Gfx.hash01(i * 9.1) * 450.0
		Gfx.disc(l, Vector2(x, y), 2.5, Color(1.0, 0.8, 0.6, 0.35))
