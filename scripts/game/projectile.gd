class_name Projectile
extends Node2D
## Geschosse und Flächeneffekte mit eigener Hitbox.
##
## Arten: antibody (Spieler), toxin (Spucke, Bogenflug), shockwave (läuft am
## Boden, nicht blockbar), rain (fällt von oben, mit Bodenmarkierung), spike
## (bricht nach Vorwarnung aus dem Boden, nicht blockbar).

var kind := "toxin"
var team := 1
var attack: Attack
var hitbox: Hitbox
var vel := Vector2.ZERO
var gravity := 0.0
var life := 2.0
var size := Vector2(20, 20)
var piercing := false
var delay := 0.0          ## Vorwarnzeit, in der noch keine Hitbox aktiv ist
var active_time := 0.0    ## für spike: wie lange aktiv
var t := 0.0
var dead := false
var room: Room
var reflected := false
var tint := Color(0.6, 1.0, 0.3)
var enemy_kind := ""


func _make_hitbox(dmg: float, blockable: bool, kb: Vector2, p_hitsfx := "hit") -> void:
	attack = Attack.make({"id": kind, "damage": dmg, "blockable": blockable, "parryable": blockable,
		"knockback": kb, "hit_sfx": p_hitsfx, "poise": 25.0, "hitstop": 0.04})
	hitbox = Hitbox.new(self, attack, team)
	hitbox.damage = dmg
	hitbox.enemy_kind = enemy_kind


func setup_antibody(pos: Vector2, dir: int, dmg: float, pierce: bool) -> void:
	kind = "antibody"
	team = 0
	position = pos
	vel = Vector2(dir * 900.0, 0.0)
	life = 0.75
	size = Vector2(30, 18)
	piercing = pierce
	_make_hitbox(dmg, true, Vector2(dir * 260.0, -100.0), "hit")


func setup_toxin(pos: Vector2, v: Vector2, dmg: float, src_kind: String, color_v := Color(0.6, 1.0, 0.3)) -> void:
	kind = "toxin"
	team = 1
	position = pos
	vel = v
	gravity = 900.0
	life = 3.0
	size = Vector2(18, 18)
	tint = color_v
	enemy_kind = src_kind
	_make_hitbox(dmg, true, Vector2(signf(v.x) * 220.0, -120.0))


func setup_shockwave(pos: Vector2, dir: int, dmg: float, src_kind: String, speed := 360.0, dist := 640.0) -> void:
	kind = "shockwave"
	team = 1
	position = pos
	vel = Vector2(dir * speed, 0.0)
	life = dist / speed
	size = Vector2(34, 38)
	enemy_kind = src_kind
	tint = Color(1.0, 0.45, 0.15)
	_make_hitbox(dmg, false, Vector2(dir * 300.0, -380.0), "hit_heavy")


func setup_rain(x: float, floor_y: float, dmg: float, wait: float) -> void:
	kind = "rain"
	team = 1
	position = Vector2(x, -40.0)
	vel = Vector2(0, 0)
	gravity = 0.0
	delay = wait
	life = wait + 2.0
	size = Vector2(22, 26)
	enemy_kind = "boss"
	tint = Color(0.7, 1.0, 0.25)
	active_time = floor_y   # Bodenhöhe für die Markierung
	_make_hitbox(dmg, true, Vector2(0, -150.0))


func setup_spike(x: float, floor_y: float, dmg: float, wait: float) -> void:
	kind = "spike"
	team = 1
	position = Vector2(x, floor_y)
	delay = wait
	active_time = 0.4
	life = wait + 0.7
	size = Vector2(44, 110)
	enemy_kind = "boss"
	tint = Color(0.85, 0.3, 1.0)
	_make_hitbox(dmg, false, Vector2(0, -620.0), "hit_heavy")


func is_active() -> bool:
	if dead or t < delay:
		return false
	if kind == "spike":
		return t < delay + active_time
	return true


func step(delta: float) -> void:
	t += delta
	life -= delta
	if life <= 0.0:
		dead = true
		return
	if t < delay:
		queue_redraw()
		return
	if kind == "rain" and vel.y == 0.0:
		vel.y = 650.0
		gravity = 900.0
	vel.y += gravity * delta
	position += vel * delta
	if kind == "shockwave" and room:
		for s in room.solids:
			if s.has_point(position + Vector2(signf(vel.x) * 20.0, -10.0)):
				dead = true
	elif kind != "spike" and room:
		var r := rect()
		for s in room.solids:
			if r.intersects(s):
				_splat()
				return
	queue_redraw()


func _splat() -> void:
	dead = true
	if room:
		room.fx.burst(position, tint, 10, 160.0, 3.5)


func rect() -> Rect2:
	if kind == "spike":
		var k := clampf((t - delay) / 0.08, 0.0, 1.0)
		return Rect2(position.x - size.x * 0.5, position.y - size.y * k, size.x, size.y * k)
	if kind == "shockwave":
		return Rect2(position.x - size.x * 0.5, position.y - size.y, size.x, size.y)
	return Rect2(position - size * 0.5, size)


func current_hitbox() -> Hitbox:
	if not is_active():
		return null
	hitbox.rect = rect()
	hitbox.team = team
	if vel.length_squared() > 1.0:
		hitbox.source_pos = position - vel.normalized() * 120.0
	else:
		hitbox.source_pos = position + Vector2(0, -60)
	hitbox.knockback.x = signf(vel.x) * absf(attack.knockback.x) if vel.x != 0.0 else attack.knockback.x
	hitbox.knockback.y = attack.knockback.y
	return hitbox


## Parierte Geschosse fliegen zum Absender zurück und treffen nun Bakterien.
## Parierte Geschosse fliegen gerade auf `target` (Körpermitte des nächsten
## Gegners) zurück; ohne Ziel einfach waagerecht in Gegenrichtung.
func reflect(target = null) -> void:
	reflected = true
	team = 0
	var speed := maxf(vel.length() * 1.3, 700.0)
	if target is Vector2:
		vel = ((target as Vector2) - position).normalized() * speed
	else:
		vel = Vector2(-signf(vel.x) * speed, 0.0)
	gravity = 0.0
	life = 1.5
	var dmg := hitbox.damage * 1.5
	hitbox = Hitbox.new(self, attack, 0)
	hitbox.damage = dmg
	tint = Color(0.6, 0.95, 1.0)


func _draw() -> void:
	match kind:
		"antibody":
			var d := signf(vel.x)
			var c := Color(0.85, 0.95, 1.0)
			Gfx.glow(self, Vector2.ZERO, 26.0, Color(0.5, 0.85, 1.0, 0.45))
			Gfx.line(self, Vector2(-14 * d, 0), Vector2(2 * d, 0), c, 4.0)
			Gfx.line(self, Vector2(2 * d, 0), Vector2(14 * d, -9), c, 4.0)
			Gfx.line(self, Vector2(2 * d, 0), Vector2(14 * d, 9), c, 4.0)
			Gfx.disc(self, Vector2(14 * d, -9), 3.0, Color(0.5, 0.9, 1.0))
			Gfx.disc(self, Vector2(14 * d, 9), 3.0, Color(0.5, 0.9, 1.0))
		"toxin":
			Gfx.glow(self, Vector2.ZERO, 26.0, Color(tint.r, tint.g, tint.b, 0.5))
			Gfx.blob(self, Vector2.ZERO, Vector2(9, 8), tint, 0.15, t * 8.0, Color(0.1, 0.2, 0.05), 1.5)
			Gfx.disc(self, Vector2(-2, -3), 2.5, Color(1, 1, 0.8, 0.8))
		"shockwave":
			var d := signf(vel.x)
			for i in 4:
				var h := 38.0 - i * 8.0
				var x := -i * 14.0 * d
				var pts := PackedVector2Array([Vector2(x - 14, 0), Vector2(x + 6 * d, -h), Vector2(x + 16, 0)])
				draw_colored_polygon(pts, Color(1.0, 0.45 + i * 0.1, 0.15, 0.85 - i * 0.18))
			Gfx.glow(self, Vector2(0, -16), 40.0, Color(1.0, 0.4, 0.1, 0.45))
		"rain":
			if t < delay:
				var k := t / maxf(delay, 0.01)
				var fy := active_time - position.y
				draw_set_transform(Vector2(0, fy), 0.0, Vector2.ONE)
				draw_arc(Vector2.ZERO, 26.0 - 10.0 * k, 0, TAU, 20, Color(0.8, 1.0, 0.3, 0.4 + 0.5 * k), 3.0)
				Gfx.line(self, Vector2(-14, 0), Vector2(14, 0), Color(0.8, 1.0, 0.3, 0.6), 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				Gfx.glow(self, Vector2.ZERO, 28.0, Color(0.7, 1.0, 0.2, 0.5))
				Gfx.blob(self, Vector2.ZERO, Vector2(9, 14), tint, 0.12, t * 6.0, Color(0.1, 0.2, 0.05), 1.5)
		"spike":
			if t < delay:
				var k := t / maxf(delay, 0.01)
				draw_rect(Rect2(-size.x * 0.5, -6, size.x, 6), Color(0.85, 0.3, 1.0, 0.3 + 0.5 * k))
				Gfx.glow(self, Vector2(0, -4), 30.0 + 10.0 * k, Color(1.0, 0.2, 0.8, 0.3 + 0.4 * k))
				for i in 3:
					Gfx.disc(self, Vector2(-12 + i * 12, -3 - sin(t * 30.0 + i) * 3.0), 3.0, Color(1, 0.5, 1, 0.8))
			else:
				var r := rect()
				var top := r.position.y - position.y
				var fade := 1.0 - clampf((t - delay - active_time) / 0.3, 0.0, 1.0)
				for i in 3:
					var x := -16.0 + i * 16.0
					var h := top * (1.0 - absf(i - 1) * 0.25)
					draw_colored_polygon(PackedVector2Array([Vector2(x - 9, 0), Vector2(x, h), Vector2(x + 9, 0)]),
						Color(0.6, 0.15, 0.7, fade))
					Gfx.line(self, Vector2(x, h), Vector2(x - 3, 0), Color(1.0, 0.6, 1.0, 0.7 * fade), 2.0)
	if Settings.show_hitboxes and is_active():
		var r2 := rect()
		draw_rect(Rect2(r2.position - position, r2.size), Color(1, 0.2, 0.2, 0.9), false, 2.0)
