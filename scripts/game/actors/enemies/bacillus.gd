extends Enemy
## Bazillen-Lanzer (ab Raum 2): langer, stäbchenförmiger Körper mit Ringsegmenten,
## kämpft mit einer Pilus-Lanze auf Distanz.
## Angriffe: Lanzenstich (große Reichweite), Sturmlauf (Vorstoß über weite Strecke).


func _configure() -> void:
	body_size = Vector2(40, 112)
	max_hp = 80.0
	max_poise = 35.0
	move_speed = 100.0
	preferred_dist = 125.0
	global_cd = 1.5
	biomass = 4
	main_color = Color(0.45, 0.82, 0.32)
	dark_color = Color(0.14, 0.34, 0.1)
	eye_color = Color(1.0, 0.9, 0.2)
	attacks = [
		Attack.make({"id": "thrust", "startup": 0.55, "active": 0.12, "recovery": 0.5, "damage": 16.0,
			"box": Rect2(12, -82, 146, 28), "range_hint": 160.0, "knockback": Vector2(300, -80), "poise": 22.0,
			"sfx": "lunge", "weight": 2.0}),
		Attack.make({"id": "charge", "startup": 0.7, "active": 0.42, "recovery": 0.65, "damage": 18.0,
			"box": Rect2(10, -96, 120, 50), "range_hint": 400.0, "lunge": 540.0, "lunge_from": 1.0,
			"knockback": Vector2(380, -160), "poise": 30.0, "sfx": "charge", "cooldown": 4.0}),
	]


func _draw_body() -> void:
	var t := anim_t
	var legs := walk_legs()
	var hip := Vector2(0, -40)
	var lean := 0.0
	var ph := attack_phase()
	if att_is("thrust"):
		lean = -0.15 if ph == "startup" else (0.25 if ph == "active" else 0.1)
	elif att_is("charge"):
		lean = 0.45 if ph != "startup" else -0.1
	var mc := col(main_color)
	var dc := col(dark_color)
	var outline := Color(0.03, 0.1, 0.02)
	var lb := Rig.leg(hip + Vector2(-5, 0), legs[1].x, legs[1].y, 21, 20)
	var lf := Rig.leg(hip + Vector2(5, 0), legs[0].x, legs[0].y, 21, 20)
	Gfx.capsule(self, hip + Vector2(-5, 0), lb[0], 5, dc, outline)
	Gfx.capsule(self, lb[0], lb[1], 4.5, dc, outline)
	# Stäbchen-Körper (geneigt)
	var top := hip + Rig.dir(PI + lean) * 66.0
	Gfx.capsule(self, hip + Vector2(0, 4), top, 17.0, mc, outline, 2.5)
	for i in 5:
		var p := (hip + Vector2(0, 4)).lerp(top, 0.15 + i * 0.16)
		var n := (top - hip).orthogonal().normalized()
		Gfx.line(self, p + n * 15.0, p - n * 15.0, dc, 2.0)
	Gfx.line(self, hip.lerp(top, 0.1) + Vector2(-8, 0), hip.lerp(top, 0.9) + Vector2(-8, 0), Color(0.8, 1.0, 0.6, 0.35), 3.0)
	# Visier-Augen oben im Stäbchen
	var eye := top + Vector2(6, 6)
	Gfx.line(self, eye + Vector2(-4, 0), eye + Vector2(8, -2), col(eye_color), 3.0)
	Gfx.line(self, eye + Vector2(-4, 7), eye + Vector2(8, 5), col(eye_color), 2.0)
	Gfx.glow(self, eye + Vector2(2, 2), 16.0, Color(1, 0.9, 0.2, 0.45))
	Gfx.capsule(self, hip + Vector2(5, 0), lf[0], 5.5, mc, outline)
	Gfx.capsule(self, lf[0], lf[1], 5, mc, outline)
	# Arme und Pilus-Lanze
	var sh := hip.lerp(top, 0.62)
	var spear_x := 10.0
	match ph:
		"startup":
			spear_x = lerpf(10.0, -22.0, phase_progress()) if att_is("thrust") else 0.0
		"active":
			spear_x = 46.0 if att_is("thrust") else 14.0
		"recovery":
			spear_x = lerpf(46.0, 10.0, phase_progress()) if att_is("thrust") else 10.0
	var hand := sh + Vector2(spear_x + 14.0, 8.0)
	Gfx.capsule(self, sh, hand, 4.0, dc, outline)
	var back := hand - Vector2(56, 2)
	var tip := hand + Vector2(70, -2)
	Gfx.line(self, back, tip, Color(0.08, 0.15, 0.05), 6.0)
	Gfx.line(self, back, tip, Color(0.75, 0.9, 0.55), 3.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -6), tip + Vector2(22, 0), tip + Vector2(0, 6)]), Color(0.9, 1.0, 0.7))
	Gfx.disc(self, hand, 5.0, mc)
	if ph == "active":
		Gfx.line(self, tip, tip + Vector2(40, 0), Color(1, 1, 0.6, 0.5), 8.0)
	if att_is("charge") and ph == "active":
		for i in 3:
			Gfx.line(self, Vector2(-30 - i * 16, -90 + i * 25), Vector2(-70 - i * 16, -90 + i * 25), Color(0.7, 1.0, 0.5, 0.4), 3.0)
