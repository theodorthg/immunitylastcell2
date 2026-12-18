extends Enemy
## Staphylokokken-Krieger (Raum 1): Körper aus traubenförmigen Kokken-Kugeln,
## schwingt eine Stachelkugel-Keule. Langsam, gut lesbar – der Einstiegsgegner.
## Angriffe: Keulenhieb (blockbar), Rammstoß (blockbar, mit Vorstoß).


func _configure() -> void:
	body_size = Vector2(46, 92)
	max_hp = 60.0
	max_poise = 25.0
	move_speed = 115.0
	preferred_dist = 58.0
	global_cd = 1.3
	biomass = 3
	main_color = Color(0.9, 0.74, 0.3)
	dark_color = Color(0.42, 0.28, 0.07)
	eye_color = Color(1.0, 0.22, 0.12)
	attacks = [
		Attack.make({"id": "club", "startup": 0.45, "active": 0.12, "recovery": 0.45, "damage": 12.0,
			"box": Rect2(6, -96, 74, 90), "range_hint": 88.0, "knockback": Vector2(240, -100), "poise": 20.0,
			"sfx": "swing", "weight": 2.0}),
		Attack.make({"id": "bash", "startup": 0.42, "active": 0.14, "recovery": 0.6, "damage": 14.0,
			"box": Rect2(8, -76, 58, 60), "range_hint": 190.0, "lunge": 360.0, "lunge_from": 0.85,
			"knockback": Vector2(300, -120), "poise": 25.0, "sfx": "lunge", "cooldown": 3.0}),
	]


func _draw_body() -> void:
	var t := anim_t
	var legs := walk_legs()
	var hip := Vector2(0, -36 + sin(t * 3.0) * 1.0)
	var lean := 0.0
	if att_is("bash"):
		lean = 0.35 if attack_phase() != "startup" else -0.15
	var chest := hip + Rig.dir(PI + lean) * 26.0
	var mc := col(main_color)
	var dc := col(dark_color)
	var outline := Color(0.12, 0.06, 0.02)
	var lb := Rig.leg(hip + Vector2(-6, 0), legs[1].x, legs[1].y, 18, 18)
	var lf := Rig.leg(hip + Vector2(6, 0), legs[0].x, legs[0].y, 18, 18)
	Gfx.capsule(self, hip + Vector2(-6, 0), lb[0], 7, dc, outline)
	Gfx.capsule(self, lb[0], lb[1], 6.5, dc, outline)
	# hinterer Arm (kurze Kugelkette)
	var sb := chest + Vector2(-12, 4)
	var hb := sb + Rig.dir(0.3 + sin(t * 2.0) * 0.2) * 26.0
	Gfx.disc(self, sb.lerp(hb, 0.5), 7.0, dc)
	Gfx.disc(self, hb, 8.0, dc)
	# Rumpf: Traube aus Kokken
	var balls := [Vector2(0, 0), Vector2(-11, -8), Vector2(11, -8), Vector2(-9, 9), Vector2(9, 9), Vector2(0, -16), Vector2(0, 14)]
	var tc := (hip + chest) * 0.5
	for i in balls.size():
		var b: Vector2 = balls[i]
		var r := 12.0 - (2.0 if i > 4 else 0.0)
		Gfx.disc(self, tc + b, r + 2.0, outline)
	for i in balls.size():
		var b: Vector2 = balls[i]
		var r := 12.0 - (2.0 if i > 4 else 0.0)
		var cc := mc.darkened(0.12 * float(i % 3))
		Gfx.disc(self, tc + b + Vector2(sin(t * 2.0 + i) * 0.8, 0), r, cc)
		Gfx.disc(self, tc + b + Vector2(-3, -4), r * 0.35, Color(1, 0.95, 0.75, 0.5))
	Gfx.capsule(self, hip + Vector2(6, 0), lf[0], 7.5, mc, outline)
	Gfx.capsule(self, lf[0], lf[1], 7, mc, outline)
	# Kopf: Kugel mit einem großen Auge und Zackenmaul
	var head := chest + Vector2(4, -14)
	Gfx.disc(self, head, 15.0, outline)
	Gfx.disc(self, head, 13.0, mc)
	Gfx.disc(self, head + Vector2(5, -3), 5.5, Color(0.15, 0.03, 0.02))
	Gfx.disc(self, head + Vector2(6, -3), 3.5, col(eye_color))
	Gfx.glow(self, head + Vector2(6, -3), 12.0, Color(1, 0.3, 0.1, 0.5))
	var maw := PackedVector2Array([head + Vector2(0, 5), head + Vector2(13, 3), head + Vector2(12, 9), head + Vector2(2, 10)])
	draw_colored_polygon(maw, Color(0.2, 0.02, 0.02))
	for i in 3:
		Gfx.line(self, head + Vector2(3 + i * 4, 4), head + Vector2(4 + i * 4, 7), Color(1, 0.95, 0.8), 1.5)
	# Keulenarm: Kugelkette mit Stachelkugel
	var sf := chest + Vector2(10, 2)
	var ang := 0.6
	if att_is("club"):
		ang = swing_angle(0.6, -2.5, 1.7)
	elif att_is("bash"):
		ang = 1.5
	var d := Rig.dir(ang)
	for i in 2:
		Gfx.disc(self, sf + d * (10.0 + i * 11.0), 7.5, outline)
		Gfx.disc(self, sf + d * (10.0 + i * 11.0), 6.0, mc)
	var club := sf + d * 40.0
	Gfx.spikes(self, club, 11.0, 8, 7.0, outline, t * 0.5, 3.0)
	Gfx.disc(self, club, 13.0, outline)
	Gfx.disc(self, club, 11.0, dc)
	Gfx.disc(self, club + Vector2(-3, -3), 4.0, mc)
	if att_is("club") and attack_phase() == "active":
		var a0 := atan2(club.y - sf.y, club.x - sf.x)
		draw_arc(sf, 42.0, a0, a0 + 1.4, 12, Color(1, 0.85, 0.4, 0.45), 10.0)
