extends Enemy
## Spirillen-Peitscher (ab Raum 3): schraubenförmiger, flinker Körper mit einer
## spiraligen Peitschenhand. Schnell, wenig Lebenspunkte, springt den Spieler an.
## Angriffe: Peitschenhieb (lang, blockbar), Sprungangriff (blockbar), Doppelhieb.

var leap_started := false


func _configure() -> void:
	body_size = Vector2(34, 98)
	max_hp = 55.0
	max_poise = 18.0
	move_speed = 195.0
	preferred_dist = 115.0
	global_cd = 0.95
	biomass = 3
	main_color = Color(0.82, 0.38, 0.92)
	dark_color = Color(0.3, 0.1, 0.38)
	eye_color = Color(0.6, 1.0, 0.9)
	attacks = [
		Attack.make({"id": "whip", "startup": 0.32, "active": 0.14, "recovery": 0.35, "damage": 9.0,
			"box": Rect2(10, -100, 132, 56), "range_hint": 145.0, "knockback": Vector2(180, -60), "poise": 15.0,
			"sfx": "whip", "weight": 2.5}),
		Attack.make({"id": "leap", "startup": 0.38, "active": 0.4, "recovery": 0.4, "damage": 12.0,
			"box": Rect2(-10, -96, 76, 96), "range_hint": 330.0, "lunge": 470.0, "lunge_from": 1.0,
			"knockback": Vector2(240, -160), "poise": 18.0, "sfx": "whip", "cooldown": 3.2}),
		Attack.make({"id": "double", "startup": 0.26, "active": 0.3, "recovery": 0.45, "damage": 8.0,
			"box": Rect2(0, -104, 120, 70), "range_hint": 120.0, "knockback": Vector2(160, -60), "poise": 12.0,
			"sfx": "whip", "cooldown": 2.5, "weight": 1.2}),
	]


func _on_attack_active(a: Attack) -> void:
	if a.id == "leap":
		vel.y = -620.0
		on_floor = false
	elif a.id == "double":
		Audio.play("whip")


func _on_attack_end(_a: Attack, _interrupted: bool) -> void:
	pass


## Doppelhieb trifft zweimal: zur Hälfte der aktiven Zeit wird die Trefferliste geleert.
func active_hitbox() -> Hitbox:
	var hb := super.active_hitbox()
	if hb != null and att_is("double") and phase_progress() > 0.5 and not hb.hit_ids.has(-1):
		hb.hit_ids = {-1: true}
		Audio.play("whip")
	return hb


func _draw_body() -> void:
	var t := anim_t
	var legs := walk_legs()
	var hip := Vector2(0, -40)
	var mc := col(main_color)
	var dc := col(dark_color)
	var outline := Color(0.1, 0.02, 0.12)
	var lean := 0.2 if absf(vel.x) > 60.0 else 0.05
	if att_is("leap") and attack_phase() == "active":
		lean = 0.6
	var top := hip + Rig.dir(PI + lean) * 40.0
	var lb := Rig.leg(hip + Vector2(-4, 0), legs[1].x, legs[1].y, 21, 20)
	var lf := Rig.leg(hip + Vector2(4, 0), legs[0].x, legs[0].y, 21, 20)
	Gfx.capsule(self, hip, lb[0], 4.0, dc, outline)
	Gfx.capsule(self, lb[0], lb[1], 3.5, dc, outline)
	# Spiralkörper: Schraube aus Bögen
	var n := 7
	for i in n:
		var u := float(i) / float(n - 1)
		var p := hip.lerp(top, u)
		var w := 11.0 + sin(u * PI) * 4.0
		var ph := t * 6.0 + u * 9.0
		var off := Vector2(sin(ph) * w, 0)
		Gfx.line(self, p - off + Vector2(0, -3), p + off + Vector2(0, 3), outline, 9.0)
		Gfx.line(self, p - off + Vector2(0, -3), p + off + Vector2(0, 3), mc if cos(ph) > 0.0 else dc, 6.0)
	Gfx.capsule(self, hip, lf[0], 4.5, mc, outline)
	Gfx.capsule(self, lf[0], lf[1], 4.0, mc, outline)
	# Kopf mit drei Augen
	var head := top + Vector2(3, -10)
	Gfx.blob(self, head, Vector2(11, 10), mc, 0.08, t * 2.0, outline, 2.0)
	for i in 3:
		var e := head + Vector2(2 + i * 4, -3 + (i % 2) * 4)
		Gfx.disc(self, e, 2.2, col(eye_color))
	Gfx.glow(self, head + Vector2(6, -1), 14.0, Color(0.5, 1.0, 0.9, 0.4))
	# hinterer Arm
	Gfx.wavy(self, top + Vector2(-4, 8), top + Vector2(-24, 34), 4.0, 2.0, t * 6.0, dc, 4.0)
	# Peitschenarm
	var sh := top + Vector2(6, 8)
	var reach := 34.0
	var ang := 0.9
	var ph2 := attack_phase()
	if att_is("whip") or att_is("double"):
		match ph2:
			"startup":
				ang = lerpf(0.9, -2.4, phase_progress())
				reach = 40.0
			"active":
				var k := phase_progress()
				if att_is("double"):
					k = fmod(k * 2.0, 1.0)
				ang = lerpf(-2.0, 1.75, Rig.ease_io(k))
				reach = 125.0
			"recovery":
				ang = lerpf(1.75, 0.9, phase_progress())
				reach = lerpf(125.0, 34.0, phase_progress())
	elif att_is("leap") and ph2 == "active":
		ang = 2.4
		reach = 70.0
	var end := sh + Rig.dir(ang) * reach
	Gfx.wavy(self, sh, end, 6.0 if reach > 60.0 else 3.0, 2.5, t * 14.0, outline, 7.0)
	Gfx.wavy(self, sh, end, 6.0 if reach > 60.0 else 3.0, 2.5, t * 14.0, mc, 4.5)
	Gfx.disc(self, end, 3.5, Color(1, 0.8, 1))
	if ph2 == "active" and reach > 100.0:
		Gfx.glow(self, end, 22.0, Color(1, 0.6, 1, 0.5))
