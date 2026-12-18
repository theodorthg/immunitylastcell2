extends Enemy
## Endgegner „Septikor“ – die resistente Mutterkolonie im septischen Herzen.
##
## Phase 1 (100–60 %): Tentakelhieb, Sturmangriff, Toxinregen, Bodenstacheln.
## Phase 2 (< 60 %):   schneller, Doppelhieb, ruft Staphylokokken herbei.
## Phase 3 (< 30 %):   rasend – mehr Regen, doppelte Stachelreihen.
## Nicht blockbar (rot): Sturmangriff und Bodenstacheln -> ausweichen bzw. springen.
## Prallt der Sturmangriff gegen eine Wand, ist Septikor lange benommen.

signal phase_changed(phase: int)

var phase := 1
var roar_t := 0.0
var charge_hit_wall := false


func _configure() -> void:
	body_size = Vector2(100, 230)
	max_hp = 1050.0
	max_poise = 260.0
	move_speed = 95.0
	preferred_dist = 150.0
	aggro_range = 950.0
	global_cd = 1.25
	biomass = 0
	heavy = 6.0
	super_armor = true
	flinches = false
	stagger_time = 1.2
	main_color = Color(0.42, 0.12, 0.36)
	dark_color = Color(0.16, 0.04, 0.14)
	eye_color = Color(0.7, 1.0, 0.3)
	attacks = [
		Attack.make({"id": "sweep", "startup": 0.6, "active": 0.18, "recovery": 0.6, "damage": 22.0,
			"box": Rect2(0, -160, 210, 160), "range_hint": 220.0, "knockback": Vector2(420, -220), "poise": 30.0,
			"sfx": "swing2", "hit_sfx": "hit_heavy", "weight": 3.0, "hitstop": 0.08}),
		Attack.make({"id": "combo", "startup": 0.5, "active": 0.5, "recovery": 0.7, "damage": 17.0,
			"box": Rect2(-10, -170, 215, 170), "range_hint": 210.0, "knockback": Vector2(320, -160), "poise": 25.0,
			"sfx": "swing2", "hit_sfx": "hit_heavy", "weight": 2.0, "cooldown": 3.0}),
		Attack.make({"id": "charge", "startup": 0.95, "active": 1.4, "recovery": 0.5, "damage": 26.0,
			"box": Rect2(-20, -210, 120, 210), "range_hint": 1400.0, "lunge": 720.0, "lunge_from": 1.0,
			"blockable": false, "parryable": false, "knockback": Vector2(520, -300), "poise": 50.0,
			"sfx": "charge", "hit_sfx": "hit_heavy", "cooldown": 6.5, "weight": 1.3, "hitstop": 0.1}),
		Attack.make({"id": "rain", "startup": 0.8, "active": 0.05, "recovery": 0.7, "damage": 0.0,
			"range_hint": 2000.0, "tag": "rain", "sfx": "spit", "cooldown": 7.5, "weight": 1.4}),
		Attack.make({"id": "spikes", "startup": 0.75, "active": 0.05, "recovery": 0.75, "damage": 0.0,
			"range_hint": 900.0, "tag": "spikes", "sfx": "slam", "cooldown": 5.0, "weight": 1.5, "blockable": false}),
		Attack.make({"id": "summon", "startup": 0.9, "active": 0.05, "recovery": 0.6, "damage": 0.0,
			"range_hint": 2000.0, "tag": "summon", "sfx": "boss_roar", "cooldown": 15.0, "weight": 2.0}),
	]


func _on_wake() -> void:
	Audio.play("boss_roar")
	roar_t = 1.2
	if room:
		room.shake(12.0)
		room.on_boss_awake(self)


func _choose_attack(dist: float, dy: float) -> Attack:
	for _i in 4:
		var a := super._choose_attack(dist, dy)
		if a == null:
			return null
		if a.id == "combo" and phase < 2:
			continue
		if a.id == "summon" and (phase < 2 or room == null or room.alive_enemies() > 2):
			atk_cds["summon"] = 4.0
			continue
		return a
	return null


func step(delta: float) -> void:
	roar_t = maxf(0.0, roar_t - delta)
	super.step(delta)
	# Sturmangriff gegen die Wand: benommen (Strafgelegenheit für den Spieler)
	if att_is("charge") and attack_phase() == "active" and atk_t > cur_attack.startup + 0.1 and absf(vel.x) < 1.0:
		cancel_attack()
		stagger = 1.6
		room.shake(16.0)
		Audio.play("slam")
		room.fx.burst(position + Vector2(facing * 50, -120), Color(0.8, 0.3, 0.7), 24, 360.0, 5.0)


func _on_attack_start(a: Attack) -> void:
	if not a.blockable:
		Audio.play("warning", -4.0)
	if a.id == "charge":
		Audio.play("boss_roar", -6.0)
		roar_t = 0.9


func _on_attack_active(a: Attack) -> void:
	if room == null:
		return
	match a.tag:
		"rain":
			var n := 6 + phase * 2
			var px := room.player.position.x
			for i in n:
				var x := px if i == 0 else randf_range(room.left_limit() + 40.0, room.right_limit() - 40.0)
				var p := Projectile.new()
				p.setup_rain(x, room.floor_y, 15.0 * dmg_mul, 0.7 + i * 0.12)
				room.add_projectile(p)
		"spikes":
			room.shake(8.0)
			var rows := 2 if phase >= 3 else 1
			for r in rows:
				for i in 7:
					var x := position.x + facing * (90.0 + i * 95.0 + r * 47.0)
					if x < room.left_limit() or x > room.right_limit():
						continue
					var p := Projectile.new()
					p.setup_spike(x, room.floor_y, 20.0 * dmg_mul, 0.45 + i * 0.13 + r * 0.6)
					room.add_projectile(p)
		"summon":
			roar_t = 0.8
			room.shake(10.0)
			for side in [-1, 1]:
				var x := clampf(position.x + side * 360.0, room.left_limit() + 60.0, room.right_limit() - 60.0)
				room.spawn_enemy("coccus", x, phase >= 3)


## Zweiter Treffer des Doppelhiebs: Trefferliste zur Hälfte leeren.
func active_hitbox() -> Hitbox:
	var hb := super.active_hitbox()
	if hb != null and att_is("combo") and phase_progress() > 0.5 and not hb.hit_ids.has(-1):
		hb.hit_ids = {-1: true}
		Audio.play("swing2")
	return hb


func _on_damaged(hb: Hitbox, dmg: float) -> void:
	super._on_damaged(hb, dmg)
	var new_phase := 1
	if hp < max_hp * 0.3:
		new_phase = 3
	elif hp < max_hp * 0.6:
		new_phase = 2
	if new_phase > phase:
		phase = new_phase
		aggr *= 1.18
		global_cd *= 0.88
		roar_t = 1.2
		Audio.play("boss_roar")
		if room:
			room.shake(14.0)
			room.fx.ring(center(), 260.0, Color(0.8, 0.2, 0.6), 0.6, 12.0)
		phase_changed.emit(phase)


func _draw_body() -> void:
	var t := anim_t
	var mc := col(main_color)
	var dc := col(dark_color)
	var glow_c := Color(0.6, 1.0, 0.3) if phase < 3 else Color(1.0, 0.25, 0.2)
	var outline := Color(0.05, 0.0, 0.04)
	var hip := Vector2(0, -88 + sin(t * 1.8) * 3.0)
	var ph := attack_phase()
	var lean := 0.0
	if att_is("charge"):
		lean = -0.25 if ph == "startup" else 0.45
	var chest := hip + Rig.dir(PI + lean) * 70.0
	Gfx.glow(self, chest, 190.0, Color(glow_c.r, glow_c.g, glow_c.b, 0.12 + 0.05 * sin(t * 3.0)))
	# Beine: Tentakelbündel
	for i in 5:
		var bx := -36.0 + i * 18.0
		var stride := sin(walk_phase + i * 1.3) * 10.0 if absf(vel.x) > 10.0 else 0.0
		Gfx.wavy(self, hip + Vector2(bx, -6), Vector2(bx * 1.5 + stride, 0), 6.0, 1.2, t * 3.0 + i, outline, 16.0, 12, false)
		Gfx.wavy(self, hip + Vector2(bx, -6), Vector2(bx * 1.5 + stride, 0), 6.0, 1.2, t * 3.0 + i, dc, 12.0, 12, false)
	# hinterer Tentakelarm
	var back_ang := 0.4 + sin(t * 1.5) * 0.2
	if att_is("rain") or att_is("summon"):
		back_ang = swing_angle(0.4, -2.8, -2.6)
	_draw_tentacle(chest + Vector2(-46, 10), back_ang, dc.darkened(0.2), outline, 0.9)
	# Kolonie-Rumpf
	var tc := (hip + chest) * 0.5 + Vector2(0, -6)
	Gfx.blob(self, tc, Vector2(58, 78), mc, 0.06, t, outline, 4.0)
	Gfx.blob(self, tc + Vector2(-10, 10), Vector2(36, 50), Color(dc.r, dc.g, dc.b, 0.7), 0.08, t * 1.3)
	for i in 9:
		var p := tc + Vector2(Gfx.hash01(i * 3.3) * 80.0 - 40.0, Gfx.hash01(i * 7.1) * 110.0 - 55.0)
		var r := 5.0 + Gfx.hash01(i * 1.9) * 7.0
		var pulse := 0.6 + 0.4 * sin(t * 3.0 + i)
		Gfx.disc(self, p, r + 2.0, outline)
		Gfx.disc(self, p, r, Color(glow_c.r, glow_c.g, glow_c.b, pulse))
	if phase >= 2:
		for i in 4:
			var a := Vector2(Gfx.hash01(i * 9.1) * 60.0 - 30.0, -50.0 + i * 25.0)
			draw_polyline(PackedVector2Array([tc + a, tc + a + Vector2(14, 8), tc + a + Vector2(6, 22)]),
				Color(1.0, 0.3, 0.2, 0.8), 3.0)
	# Kopf mit Krone aus Pili
	var head := chest + Vector2(14, -34)
	Gfx.spikes(self, head, 30.0, 9, 22.0 + roar_t * 10.0, outline, -1.7 + sin(t) * 0.1, 5.0)
	Gfx.blob(self, head, Vector2(34, 30), mc, 0.05, t * 1.5, outline, 3.0, 2.0)
	for i in 3:
		var e := head + Vector2(4 + i * 10, -8 + absi(i - 1) * 6)
		Gfx.disc(self, e, 6.5, outline)
		Gfx.disc(self, e, 4.5, col(eye_color) if phase < 3 else Color(1, 0.3, 0.2))
		Gfx.glow(self, e, 16.0, Color(glow_c.r, glow_c.g, glow_c.b, 0.5))
	var jaw_open := 6.0 + roar_t * 16.0
	Gfx.blob(self, head + Vector2(16, 14), Vector2(14, jaw_open * 0.5 + 2.0), Color(0.12, 0.0, 0.05), 0.1, t)
	for i in 4:
		Gfx.line(self, head + Vector2(6 + i * 6, 12), head + Vector2(7 + i * 6, 12 + jaw_open * 0.5), Color(1, 0.95, 0.85), 2.0)
	# vorderer Tentakelarm
	var ang := 0.6 + sin(t * 1.5) * 0.15
	if att_is("sweep"):
		ang = swing_angle(0.6, -2.6, 2.0)
	elif att_is("combo"):
		match ph:
			"startup":
				ang = lerpf(0.6, -2.6, phase_progress())
			"active":
				var k := fmod(phase_progress() * 2.0, 1.0)
				ang = lerpf(-2.6, 2.0, Rig.ease_io(k)) if phase_progress() < 0.5 else lerpf(2.0, -2.0, Rig.ease_io(k))
			"recovery":
				ang = lerpf(-2.0, 0.6, phase_progress())
	elif att_is("charge"):
		ang = 1.5
	elif att_is("spikes"):
		ang = swing_angle(0.6, -2.7, 0.9)
	_draw_tentacle(chest + Vector2(40, 8), ang, mc, outline, 1.0)


func _draw_tentacle(sh: Vector2, ang: float, c: Color, outline: Color, s: float) -> void:
	var prev := sh
	var a := ang
	for i in 9:
		a += sin(anim_t * 2.0 + i * 0.7) * 0.06
		var p := prev + Rig.dir(a) * 17.0 * s
		var r := (16.0 - i * 1.3) * s
		Gfx.disc(self, p, r + 2.5, outline)
		Gfx.disc(self, p, r, c)
		if i % 2 == 0:
			Gfx.disc(self, p + Vector2(0, -r * 0.4), r * 0.35, Color(0.7, 1.0, 0.4, 0.5))
		prev = p
	Gfx.spikes(self, prev, 7.0 * s, 6, 10.0 * s, Color(0.9, 1.0, 0.7), anim_t * 2.0, 2.5)
