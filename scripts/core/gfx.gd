class_name Gfx
extends RefCounted
## Zeichen-Hilfen für die prozedurale Grafik (siehe docs/adr/0002).
## Alle Figuren und Umgebungen werden mit diesen Primitiven per _draw() erzeugt.

const BG_DARK := Color(0.07, 0.012, 0.02)
const FLESH_DARK := Color(0.22, 0.03, 0.05)
const FLESH := Color(0.42, 0.07, 0.09)
const FLESH_LIGHT := Color(0.78, 0.22, 0.24)
const RIM := Color(1.0, 0.55, 0.5)
const BLOOD := Color(0.7, 0.05, 0.08)
const TEXT := Color(0.96, 0.9, 0.86)
const TEXT_DIM := Color(0.72, 0.6, 0.6)
const GOLD := Color(1.0, 0.82, 0.45)
const DANGER := Color(1.0, 0.15, 0.1)

static var _glow: Texture2D
static var _font_title: Font
static var _font_title_bold: Font


static func glow_tex() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.3, Color(1, 1, 1, 0.5))
		g.add_point(0.65, Color(1, 1, 1, 0.12))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_glow = t
	return _glow


# ---------------------------------------------------------------------------
# Gebündelte Primitive (Leistung, siehe docs/adr/0013)
# ---------------------------------------------------------------------------
# Godots 2D-Renderer setzt für jeden draw_circle/draw_polygon einen eigenen
# Draw-Call ab; im Browser (WebGL) kostet jeder davon spürbar Zeit. Kreise,
# Linien und Leuchten werden deshalb als texturierte Vierecke aus EINER
# kleinen Atlas-Textur gezeichnet – aufeinanderfolgende Vierecke mit gleicher
# Textur fasst der Renderer zu einem einzigen Draw-Call zusammen.
#   Atlas 256×128: links weiche Scheibe, rechts radiales Leuchten;
#   die Mitte der Scheibe ist voll deckend und dient für Linien/Flächen.
static var _atlas: Texture2D
const _UV_DISC := [Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(0.0, 1.0)]
const _UV_GLOW := [Vector2(0.5, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.5, 1.0)]
static var _uv_disc := PackedVector2Array(_UV_DISC)
static var _uv_glow := PackedVector2Array(_UV_GLOW)
static var _uv_solid := PackedVector2Array([Vector2(0.25, 0.5), Vector2(0.25, 0.5), Vector2(0.25, 0.5), Vector2(0.25, 0.5)])


static func atlas() -> Texture2D:
	if _atlas == null:
		var img := Image.create(256, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2(x + 0.5 - 64.0, y + 0.5 - 64.0).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(63.0 - d, 0.0, 1.0)))
				var k := clampf(d / 64.0, 0.0, 1.0)
				var a := 0.0
				if k < 0.3:
					a = lerpf(1.0, 0.5, k / 0.3)
				elif k < 0.65:
					a = lerpf(0.5, 0.12, (k - 0.3) / 0.35)
				else:
					a = lerpf(0.12, 0.0, (k - 0.65) / 0.35)
				img.set_pixel(x + 128, y, Color(1, 1, 1, a))
		_atlas = ImageTexture.create_from_image(img)
	return _atlas


static func _quad(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color, uv: PackedVector2Array) -> void:
	ci.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([col, col, col, col]), uv, atlas())


## Gefüllter Kreis (ersetzt draw_circle, wird gebündelt).
static func disc(ci: CanvasItem, center: Vector2, r: float, col: Color) -> void:
	if r <= 0.0:
		return
	_quad(ci, center + Vector2(-r, -r), center + Vector2(r, -r), center + Vector2(r, r), center + Vector2(-r, r), col, _uv_disc)


## Linie mit Breite (ersetzt draw_line, wird gebündelt).
static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width := 1.0) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := d.orthogonal().normalized() * maxf(width, 1.0) * 0.5
	_quad(ci, a + n, b + n, b - n, a - n, col, _uv_solid)


## Weiches Leuchten (normales Alpha-Blending – funktioniert in allen Renderern).
static func glow(ci: CanvasItem, pos: Vector2, radius: float, col: Color) -> void:
	_quad(ci, pos + Vector2(-radius, -radius), pos + Vector2(radius, -radius), pos + Vector2(radius, radius), pos + Vector2(-radius, radius), col, _uv_glow)


static func font_title(bold := true) -> Font:
	if _font_title == null:
		var base: FontFile = load("res://assets/fonts/Cinzel.ttf")
		var v := FontVariation.new()
		v.base_font = base
		v.variation_opentype = {"wght": 500}
		_font_title = v
		var vb := FontVariation.new()
		vb.base_font = base
		vb.variation_opentype = {"wght": 800}
		_font_title_bold = vb
	return _font_title_bold if bold else _font_title


static func font_body() -> Font:
	return ThemeDB.fallback_font


## Gefüllte Kapsel (Gliedmaßen) mit optionaler Kontur.
static func capsule(ci: CanvasItem, a: Vector2, b: Vector2, r: float, col: Color, outline := Color(0, 0, 0, 0), ow := 2.0) -> void:
	if outline.a > 0.0:
		Gfx.line(ci, a, b, outline, (r + ow) * 2.0)
		Gfx.disc(ci, a, r + ow, outline)
		Gfx.disc(ci, b, r + ow, outline)
	Gfx.line(ci, a, b, col, r * 2.0)
	Gfx.disc(ci, a, r, col)
	Gfx.disc(ci, b, r, col)


## Organische Blase: Ellipse mit welliger Membran (t = Zeit für Bewegung).
static func blob_points(center: Vector2, radii: Vector2, wobble: float, t: float, seg := 28, seed_v := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var w := 1.0 + wobble * (sin(a * 3.0 + t * 2.3 + seed_v) * 0.6 + sin(a * 5.0 - t * 1.7 + seed_v * 2.0) * 0.4)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y) * w)
	return pts


static func blob(ci: CanvasItem, center: Vector2, radii: Vector2, col: Color, wobble := 0.05, t := 0.0, outline := Color(0, 0, 0, 0), ow := 2.0, seed_v := 0.0) -> void:
	var pts := blob_points(center, radii, wobble, t, 28, seed_v)
	if outline.a > 0.0:
		var o := blob_points(center, radii + Vector2(ow, ow), wobble, t, 28, seed_v)
		ci.draw_colored_polygon(o, outline)
	ci.draw_colored_polygon(pts, col)


static func ring(ci: CanvasItem, center: Vector2, r: float, col: Color, width := 2.0, seg := 40) -> void:
	ci.draw_arc(center, r, 0.0, TAU, seg, col, width, true)


## Wellenlinie (Geißeln, Peitschen, Tentakel) von a nach b.
static func wavy(ci: CanvasItem, a: Vector2, b: Vector2, amp: float, waves: float, phase: float, col: Color, width: float, seg := 18, taper := true) -> void:
	var d := b - a
	var n := d.orthogonal().normalized()
	var prev := a
	for i in range(1, seg + 1):
		var t := float(i) / float(seg)
		var p := a + d * t + n * sin(t * waves * TAU + phase) * amp * t
		var w := width * (1.0 - t * 0.7) if taper else width
		Gfx.line(ci, prev, p, col, maxf(1.0, w))
		prev = p


static func spikes(ci: CanvasItem, center: Vector2, r: float, count: int, length: float, col: Color, t := 0.0, width := 3.0) -> void:
	for i in count:
		var a := TAU * float(i) / float(count) + t
		var dir := Vector2(cos(a), sin(a))
		Gfx.line(ci, center + dir * r, center + dir * (r + length), col, width)


static func text_center(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, outline := 0, ocol := Color.BLACK) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w * 0.5, -size * 0.35)
	if outline > 0:
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, ocol)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## Deterministisches Pseudo-Rauschen für Umgebungsformen.
static func hash01(x: float) -> float:
	var s := sin(x * 127.1 + 311.7) * 43758.5453
	return s - floorf(s)
