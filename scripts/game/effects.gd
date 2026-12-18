class_name Effects
extends Node2D
## Partikel, Schockringe, schwebende Texte und Biomasse-Kugeln eines Raums.
## Alles leichtgewichtig als Daten-Arrays, gezeichnet in einem einzigen _draw().

class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var size: float
	var color: Color
	var gravity: float


class RingFx:
	var pos: Vector2
	var radius: float
	var life: float
	var max_life: float
	var color: Color
	var width: float


class TextFx:
	var pos: Vector2
	var text: String
	var life: float
	var color: Color
	var size: int


class Orb:
	var pos: Vector2
	var vel: Vector2
	var age := 0.0
	var value := 1


var particles: Array[Particle] = []
var rings: Array[RingFx] = []
var texts: Array[TextFx] = []
var orbs: Array[Orb] = []


func burst(pos: Vector2, color: Color, count: int, speed: float, size := 3.0, gravity := 500.0) -> void:
	for i in count:
		var p := Particle.new()
		p.pos = pos
		var a := randf() * TAU
		p.vel = Vector2(cos(a), sin(a)) * speed * randf_range(0.3, 1.0)
		p.max_life = randf_range(0.3, 0.7)
		p.life = p.max_life
		p.size = size * randf_range(0.6, 1.3)
		p.color = color
		p.gravity = gravity
		particles.append(p)
	while particles.size() > 600:
		particles.pop_front()


func ring(pos: Vector2, radius: float, color: Color, time := 0.35, width := 6.0) -> void:
	var r := RingFx.new()
	r.pos = pos
	r.radius = radius
	r.life = time
	r.max_life = time
	r.color = color
	r.width = width
	rings.append(r)


func text(pos: Vector2, s: String, color: Color, size := 22) -> void:
	var t := TextFx.new()
	t.pos = pos + Vector2(randf_range(-10, 10), 0)
	t.text = s
	t.life = 0.9
	t.color = color
	t.size = size
	texts.append(t)


func spawn_orbs(pos: Vector2, count: int) -> void:
	for i in count:
		var o := Orb.new()
		o.pos = pos
		o.vel = Vector2(randf_range(-220, 220), randf_range(-420, -160))
		orbs.append(o)


## Bewegt alles; gibt die Anzahl der vom Spieler eingesammelten Kugeln zurück.
func step(delta: float, player: Player, floor_y: float) -> int:
	var kp: Array[Particle] = []
	for p in particles:
		p.life -= delta
		p.vel.y += p.gravity * delta
		p.pos += p.vel * delta
		if p.life > 0.0:
			kp.append(p)
	particles = kp
	var kr: Array[RingFx] = []
	for r in rings:
		r.life -= delta
		if r.life > 0.0:
			kr.append(r)
	rings = kr
	var kt: Array[TextFx] = []
	for t in texts:
		t.life -= delta
		t.pos.y -= 45.0 * delta
		if t.life > 0.0:
			kt.append(t)
	texts = kt
	var collected := 0
	var keep: Array[Orb] = []
	for o in orbs:
		o.age += delta
		if player != null and not player.dead and o.age > 0.45:
			var to := player.center() - o.pos
			o.vel = o.vel.lerp(to.normalized() * 900.0, minf(1.0, delta * 6.0))
			if to.length() < 30.0:
				collected += o.value
				continue
		else:
			o.vel.y += 900.0 * delta
			o.vel.x *= 0.98
		o.pos += o.vel * delta
		if o.pos.y > floor_y - 8.0:
			o.pos.y = floor_y - 8.0
			o.vel.y *= -0.4
		keep.append(o)
	orbs = keep
	queue_redraw()
	return collected


func _draw() -> void:
	if PerfOverlay.off.has("fx"):
		return
	for o in orbs:
		var pulse := 0.7 + 0.3 * sin(o.age * 10.0)
		Gfx.glow(self, o.pos, 20.0, Color(0.6, 1.0, 0.5, 0.45 * pulse))
		Gfx.disc(self, o.pos, 5.0, Color(0.75, 1.0, 0.55))
		Gfx.disc(self, o.pos + Vector2(-1.5, -1.5), 2.0, Color(1, 1, 0.9))
	for p in particles:
		var k := p.life / p.max_life
		Gfx.disc(self, p.pos, p.size * (0.4 + 0.6 * k), Color(p.color.r, p.color.g, p.color.b, k))
	for r in rings:
		var k := 1.0 - r.life / r.max_life
		var c := Color(r.color.r, r.color.g, r.color.b, 1.0 - k)
		draw_arc(r.pos, r.radius * (0.2 + 0.8 * k), 0, TAU, 40, c, r.width * (1.0 - k * 0.6), true)
	var font := Gfx.font_title()
	for t in texts:
		var a := clampf(t.life / 0.4, 0.0, 1.0)
		Gfx.text_center(self, font, t.pos, t.text, t.size, Color(t.color.r, t.color.g, t.color.b, a), 4, Color(0, 0, 0, a * 0.8))
