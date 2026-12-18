extends Enemy
## Geißel-Speier (ab Raum 4, angelehnt an E. coli): bohnenförmiger Körper mit
## vielen Geißeln. Fernkämpfer: hält Abstand und spuckt Toxinblasen im Bogen.
## Angriffe: Toxinspucke (Projektil, blockbar und parierbar – parierte Blasen
## fliegen zurück), Fächerspucke (3 Blasen, ab Raum 7/Elite), Geißelschlag (Nahkampf).


func _configure() -> void:
	body_size = Vector2(50, 86)
	max_hp = 50.0
	max_poise = 20.0
	move_speed = 105.0
	preferred_dist = 380.0
	retreat_dist = 250.0
	global_cd = 1.7
	biomass = 3
	main_color = Color(0.3, 0.8, 0.72)
	dark_color = Color(0.07, 0.3, 0.27)
	eye_color = Color(0.85, 1.0, 0.3)
	attacks = [
		Attack.make({"id": "spit", "startup": 0.55, "active": 0.05, "recovery": 0.45, "damage": 0.0,
			"range_hint": 720.0, "tag": "spit", "sfx": "spit", "weight": 3.0}),
		Attack.make({"id": "fan", "startup": 0.7, "active": 0.05, "recovery": 0.6, "damage": 0.0,
			"range_hint": 600.0, "tag": "spit", "sfx": "spit", "cooldown": 4.0}),
		Attack.make({"id": "lash", "startup": 0.3, "active": 0.12, "recovery": 0.4, "damage": 10.0,
			"box": Rect2(-16, -66, 96, 66), "range_hint": 85.0, "knockback": Vector2(260, -120), "poise": 15.0,
			"sfx": "whip", "weight": 4.0}),
	]


func _choose_attack(dist: float, dy: float) -> Attack:
	var a := super._choose_attack(dist, dy)
	if a != null and a.id == "fan" and level < 6 and not elite:
		return attacks[0]
	return a


func _on_attack_active(a: Attack) -> void:
	if a.tag != "spit" or room == null or room.player == null:
		return
	var mouth := position + Vector2(facing * 26.0, -58.0)
	var target := room.player.center()
	var dx := target.x - mouth.x
	var dy := target.y - mouth.y
	var g := 900.0
	var flight := clampf(absf(dx) / 520.0, 0.45, 1.15)
	var v := Vector2(dx / flight, (dy - 0.5 * g * flight * flight) / flight)
	var dmg := 11.0 * dmg_mul
	var spread := [0.0] if a.id == "spit" else [-0.18, 0.0, 0.18]
	for s in spread:
		var p := Projectile.new()
		p.setup_toxin(mouth, v.rotated(float(s)), dmg, kind, Color(0.6, 1.0, 0.35))
		room.add_projectile(p)


func _draw_body() -> void:
	var t := anim_t
	var legs := walk_legs()
	var hip := Vector2(0, -28)
	var mc := col(main_color)
	var dc := col(dark_color)
	var outline := Color(0.02, 0.1, 0.09)
	var spitting := cur_attack != null and cur_attack.tag == "spit"
	var lean := 0.0
	if spitting:
		lean = -0.25 if attack_phase() == "startup" else 0.3
	# Geißeln (hinten)
	for i in 6:
		var base := hip + Vector2(-18, -20 - i * 6)
		var lash := att_is("lash") and attack_phase() == "active"
		var target := base + Vector2(-46 - i * 4, 18 - i * 6)
		if lash:
			target = base + Vector2(70 + i * 3, 10 - i * 5)
		Gfx.wavy(self, base, target, 5.0, 2.0, -t * 10.0 + i, Color(dc.r, dc.g, dc.b, 0.9), 3.0)
	var lb := Rig.leg(hip + Vector2(-8, 0), legs[1].x, legs[1].y, 14, 14)
	var lf := Rig.leg(hip + Vector2(8, 0), legs[0].x, legs[0].y, 14, 14)
	Gfx.capsule(self, hip + Vector2(-8, 0), lb[0], 5, dc, outline)
	Gfx.capsule(self, lb[0], lb[1], 4.5, dc, outline)
	# Bohnenkörper
	var c := hip + Rig.dir(PI + lean) * 30.0
	Gfx.blob(self, c, Vector2(25, 30), mc, 0.06, t * 1.5, outline, 2.5)
	Gfx.blob(self, c + Vector2(-4, 6), Vector2(12, 14), Color(dc.r, dc.g, dc.b, 0.5), 0.1, t)
	for i in 5:
		Gfx.disc(self, c + Vector2(Gfx.hash01(i * 2.3) * 30.0 - 15.0, Gfx.hash01(i * 5.1) * 36.0 - 18.0), 2.5, Color(0.8, 1.0, 0.7, 0.4))
	# Gesicht: Augen und großes Maul
	var eye := c + Vector2(10, -14)
	Gfx.disc(self, eye, 5.0, Color(0.05, 0.1, 0.05))
	Gfx.disc(self, eye + Vector2(1, 0), 3.0, col(eye_color))
	Gfx.disc(self, eye + Vector2(-9, 2), 3.5, Color(0.05, 0.1, 0.05))
	Gfx.disc(self, eye + Vector2(-8, 2), 2.0, col(eye_color))
	var open := 3.0
	if spitting:
		open = lerpf(3.0, 12.0, phase_progress()) if attack_phase() == "startup" else 12.0 * (1.0 - phase_progress())
	var mouth := c + Vector2(16, 2)
	Gfx.blob(self, mouth, Vector2(8, open), Color(0.15, 0.3, 0.05), 0.0, 0.0)
	if spitting and attack_phase() == "startup":
		Gfx.glow(self, mouth, 10.0 + 18.0 * phase_progress(), Color(0.6, 1.0, 0.3, 0.7))
		Gfx.disc(self, mouth, 4.0 * phase_progress(), Color(0.7, 1.0, 0.3))
	Gfx.capsule(self, hip + Vector2(8, 0), lf[0], 5.5, mc, outline)
	Gfx.capsule(self, lf[0], lf[1], 5, mc, outline)
