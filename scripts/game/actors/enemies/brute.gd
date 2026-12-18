extends Enemy
## Streptokokken-Koloss (ab Raum 5): massiger Körper aus Kokken-Ketten,
## Arme enden in Kettenflegeln. Superrüstung während der Angriffe.
## Angriffe: Flegelschwung (blockbar, kostet viel Ausdauer),
## Bodenstampfer (ROT = nicht blockbar) mit zwei Schockwellen -> darüber springen!


func _configure() -> void:
	body_size = Vector2(76, 120)
	max_hp = 220.0
	max_poise = 80.0
	move_speed = 78.0
	preferred_dist = 86.0
	global_cd = 1.8
	biomass = 8
	heavy = 2.5
	super_armor = true
	flinches = false
	stagger_time = 0.9
	main_color = Color(0.93, 0.5, 0.22)
	dark_color = Color(0.42, 0.15, 0.05)
	eye_color = Color(1.0, 0.95, 0.4)
	attacks = [
		Attack.make({"id": "chain", "startup": 0.65, "active": 0.16, "recovery": 0.6, "damage": 22.0,
			"box": Rect2(0, -124, 124, 116), "range_hint": 125.0, "knockback": Vector2(380, -180), "poise": 30.0,
			"sfx": "swing2", "hit_sfx": "hit_heavy", "weight": 2.0, "hitstop": 0.08}),
		Attack.make({"id": "slam", "startup": 0.85, "active": 0.1, "recovery": 0.85, "damage": 20.0,
			"box": Rect2(6, -44, 96, 44), "range_hint": 320.0, "blockable": false, "parryable": false,
			"knockback": Vector2(300, -380), "poise": 40.0, "sfx": "slam", "hit_sfx": "hit_heavy", "tag": "slam",
			"cooldown": 3.6, "hitstop": 0.08}),
	]


func _on_attack_start(a: Attack) -> void:
	if not a.blockable:
		Audio.play("warning", -6.0)


func _on_attack_active(a: Attack) -> void:
	if a.tag == "slam" and room:
		room.shake(10.0)
		room.fx.ring(position + Vector2(facing * 60, -6), 120.0, Color(1.0, 0.5, 0.2), 0.4, 8.0)
		room.fx.burst(position + Vector2(facing * 60, -6), Color(0.9, 0.4, 0.2), 18, 300.0, 5.0)
		for d in [-1, 1]:
			var p := Projectile.new()
			p.setup_shockwave(Vector2(position.x + facing * 60 + d * 30, position.y), d, 16.0 * dmg_mul, kind)
			room.add_projectile(p)


func _draw_body() -> void:
	var t := anim_t
	var legs := walk_legs()
	var hip := Vector2(0, -44)
	var mc := col(main_color)
	var dc := col(dark_color)
	var outline := Color(0.12, 0.04, 0.01)
	var ph := attack_phase()
	var lean := 0.1
	if att_is("slam"):
		lean = -0.2 if ph == "startup" else 0.4
	var chest := hip + Rig.dir(PI + lean) * 40.0
	var lb := Rig.leg(hip + Vector2(-14, 0), legs[1].x * 0.7, legs[1].y * 0.6, 22, 22)
	var lf := Rig.leg(hip + Vector2(14, 0), legs[0].x * 0.7, legs[0].y * 0.6, 22, 22)
	Gfx.capsule(self, hip + Vector2(-14, 0), lb[0], 11, dc, outline, 3)
	Gfx.capsule(self, lb[0], lb[1], 10, dc, outline, 3)
	# hinterer Arm
	var arm_b_ang := swing_angle(0.3, -2.6, 1.3) if att_is("slam") else 0.25 + sin(t * 2.0) * 0.1
	var shb := chest + Vector2(-22, 6)
	_draw_flail(shb, arm_b_ang, dc.darkened(0.15), outline, 0.8)
	# Körper: Kokkenketten zu einem Rumpf geformt
	var tc := (hip + chest) * 0.5
	for row in 4:
		var y := -24.0 + row * 15.0
		var cnt := 4 - absi(row - 1)
		for k in cnt:
			var x := (k - (cnt - 1) * 0.5) * 16.0
			var p := tc + Vector2(x, y) + Vector2(sin(t * 2.0 + row + k) * 0.8, 0)
			Gfx.disc(self, p, 12.0, outline)
			Gfx.disc(self, p, 10.5, mc.darkened(0.08 * ((row + k) % 3)))
			Gfx.disc(self, p + Vector2(-3, -3), 3.5, Color(1, 0.85, 0.6, 0.45))
	Gfx.capsule(self, hip + Vector2(14, 0), lf[0], 11.5, mc, outline, 3)
	Gfx.capsule(self, lf[0], lf[1], 10.5, mc, outline, 3)
	# kleiner, eingesunkener Kopf
	var head := chest + Vector2(8, -12)
	Gfx.disc(self, head, 15.0, outline)
	Gfx.disc(self, head, 13.0, dc)
	Gfx.line(self, head + Vector2(0, -3), head + Vector2(11, -6), col(eye_color), 3.0)
	Gfx.line(self, head + Vector2(-5, -2), head + Vector2(1, -4), col(eye_color), 2.0)
	Gfx.glow(self, head + Vector2(5, -4), 16.0, Color(1, 0.9, 0.3, 0.5))
	for i in 4:
		Gfx.line(self, head + Vector2(-8 + i * 5, -12), head + Vector2(-10 + i * 5, -20), outline, 3.0)
	# vorderer Flegelarm
	var arm_ang := 0.5
	if att_is("chain"):
		arm_ang = swing_angle(0.5, -2.7, 1.9)
	elif att_is("slam"):
		arm_ang = swing_angle(0.5, -2.8, 1.3)
	_draw_flail(chest + Vector2(18, 6), arm_ang, mc, outline, 1.0)


func _draw_flail(sh: Vector2, ang: float, c: Color, outline: Color, s: float) -> void:
	var d := Rig.dir(ang)
	for i in 3:
		var p := sh + d * (12.0 + i * 13.0) * s
		Gfx.disc(self, p, 9.0 * s, outline)
		Gfx.disc(self, p, 7.5 * s, c)
	var ball := sh + d * 58.0 * s
	Gfx.spikes(self, ball, 14.0 * s, 10, 9.0 * s, outline, anim_t, 3.5)
	Gfx.disc(self, ball, 16.0 * s, outline)
	Gfx.disc(self, ball, 14.0 * s, c.darkened(0.2))
	Gfx.disc(self, ball + Vector2(-4, -4) * s, 5.0 * s, Color(1, 0.8, 0.6, 0.4))
