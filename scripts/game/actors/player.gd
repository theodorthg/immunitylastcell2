class_name Player
extends Actor
## Die Spielfigur: eine weiße Blutzelle (neutrophiler Granulozyt) als Krieger.
##
## Zustände: free, attack, dodge, hurt, stagger, heal, dead.
## Ressourcen: Lebenspunkte, Ausdauer (Angriff/Rolle/Block), ATP (Fähigkeiten),
## Ladungen der Zellreparatur. Werte kommen aus RunState (Mutationen).

const RUN_SPEED := 330.0
const BLOCK_SPEED := 110.0
const ACCEL := 3200.0
const AIR_ACCEL := 2100.0
const JUMP_VEL := -820.0
const AIR_JUMP_VEL := -720.0
const COYOTE := 0.1
const JUMP_BUFFER := 0.13
const ATTACK_BUFFER := 0.2
const DODGE_BUFFER := 0.15
const DODGE_TIME := 0.4
const DODGE_SPEED := 620.0
const DODGE_IFRAMES := 0.32
const DODGE_COST := 20.0
const PARRY_WINDOW := 0.2
const STAMINA_DELAY := 0.45
const STAMINA_REGEN := 55.0
const ATP_REGEN := 3.0
const HEAL_TIME := 0.85
const HEAL_AT := 0.45
const HURT_TIME := 0.32
const MERCY_TIME := 0.6
const PULSE_COST := 40.0
const ANTIBODY_COST := 18.0
const COMBO_WINDOW := 0.35

const MEM := Color(0.9, 0.93, 1.0)
const MEM_SHADE := Color(0.6, 0.64, 0.8)
const OUTLINE := Color(0.1, 0.06, 0.14)
const NUCLEUS := Color(0.45, 0.3, 0.72)

static var _atk := {}

var ctrl := PlayerControl.new()
var run: RunState
var color := Color(0.55, 0.9, 1.0)
var state := "free"
var state_t := 0.0
var stamina := 100.0
var max_stamina := 100.0
var stamina_delay := 0.0
var atp := 50.0
var max_atp := 100.0
var heal_charges := 3
var max_heal := 3
var combo := 0
var combo_window := 0.0
var blocking := false
var block_t := 0.0
var coyote := 0.0
var jump_buf := 0.0
var attack_buf := 0.0
var dodge_buf := 0.0
var air_jumps := 0
var air_dodged := false
var dodge_dir := 1
var dodge_cd := 0.0
var heal_done := false
var apoptosis_used := false
var riposte := 0.0
var run_phase := 0.0
var cape_wave := 0.0
var parry_flash := 0.0
var last_blade := Vector2.ZERO
var god_mode := false            ## nur für Aufnahmen und automatische Tests
# abgeleitete Werte (apply_run)
var dmg_mul := 1.0
var reach_mul := 1.0
var stamina_regen_mul := 1.0
var atp_regen_mul := 1.0
var iframe_bonus := 0.0
var dodge_cost_mul := 1.0
var dmg_taken_mul := 1.0
var double_jump := false
var orb_heal_mul := 1.0
var pulse_mul := 1.0


static func attacks() -> Dictionary:
	if _atk.is_empty():
		_atk = {
			"slash1": Attack.make({"id": "slash1", "startup": 0.1, "active": 0.09, "recovery": 0.2, "damage": 14.0,
				"box": Rect2(6, -98, 90, 84), "stamina": 12.0, "poise": 18.0, "lunge": 140.0, "lunge_from": 0.3,
				"knockback": Vector2(200, -80), "sfx": "swing"}),
			"slash2": Attack.make({"id": "slash2", "startup": 0.08, "active": 0.09, "recovery": 0.22, "damage": 16.0,
				"box": Rect2(2, -106, 94, 92), "stamina": 12.0, "poise": 20.0, "lunge": 150.0, "lunge_from": 0.3,
				"knockback": Vector2(220, -90), "sfx": "swing2"}),
			"thrust": Attack.make({"id": "thrust", "startup": 0.15, "active": 0.1, "recovery": 0.32, "damage": 26.0,
				"box": Rect2(10, -76, 114, 40), "stamina": 16.0, "poise": 40.0, "lunge": 420.0, "lunge_from": 0.5,
				"knockback": Vector2(420, -170), "sfx": "lunge", "hit_sfx": "hit_heavy", "hitstop": 0.08}),
			"air": Attack.make({"id": "air", "startup": 0.07, "active": 0.15, "recovery": 0.16, "damage": 15.0,
				"box": Rect2(-34, -114, 118, 122), "stamina": 12.0, "poise": 20.0, "knockback": Vector2(240, -120),
				"sfx": "swing2"}),
			"antibody": Attack.make({"id": "antibody", "startup": 0.12, "active": 0.02, "recovery": 0.2, "damage": 0.0,
				"tag": "antibody", "sfx": "antibody"}),
		}
	return _atk


func _init() -> void:
	team = 0
	kind = "player"
	body_size = Vector2(34, 86)
	max_poise = 999.0


func apply_run(r: RunState) -> void:
	run = r
	display_name = r.player_name
	color = r.color()
	max_hp = 100.0 + 25.0 * r.stacks("membrane")
	max_stamina = 100.0 + 15.0 * r.stacks("mitochondria")
	stamina_regen_mul = 1.0 + 0.35 * r.stacks("mitochondria")
	atp_regen_mul = 1.0 + 0.6 * r.stacks("interferon")
	dmg_mul = 1.0 + 0.18 * r.stacks("lysosome")
	reach_mul = 1.0 + 0.2 * r.stacks("pseudopod")
	iframe_bonus = 0.1 * r.stacks("cytoskeleton")
	dodge_cost_mul = 1.0 - 0.3 * r.stacks("cytoskeleton")
	dmg_taken_mul = pow(0.88, r.stacks("cellwall"))
	double_jump = r.stacks("flagellum") > 0
	orb_heal_mul = 2.0 if r.stacks("phagocytosis") > 0 else 1.0
	pulse_mul = 1.0 + 0.4 * r.stacks("burst")
	max_heal = 3 + r.stacks("repair")


## Voller Zustand zu Beginn eines Raums.
func reset_for_room() -> void:
	hp = max_hp
	stamina = max_stamina
	atp = maxf(atp, 50.0)
	heal_charges = max_heal
	apoptosis_used = false
	dead = false
	state = "free"
	vel = Vector2.ZERO
	cur_attack = null
	blocking = false
	ghost = false
	air_jumps = 1 if double_jump else 0


# ---------------------------------------------------------------------------
# Hauptschleife (vom Raum aufgerufen)
# ---------------------------------------------------------------------------
func step(delta: float) -> void:
	tick_timers(delta)
	ctrl.poll()
	state_t += delta
	parry_flash = maxf(0.0, parry_flash - delta)
	riposte = maxf(0.0, riposte - delta)
	dodge_cd = maxf(0.0, dodge_cd - delta)
	combo_window = maxf(0.0, combo_window - delta)
	jump_buf = JUMP_BUFFER if ctrl.jump_pressed else maxf(0.0, jump_buf - delta)
	attack_buf = ATTACK_BUFFER if ctrl.attack_pressed else maxf(0.0, attack_buf - delta)
	dodge_buf = DODGE_BUFFER if ctrl.dodge_pressed else maxf(0.0, dodge_buf - delta)
	_regen(delta)

	if dead:
		death_t += delta
		apply_friction(delta)
		move_physics(delta)
		queue_redraw()
		ctrl.clear_edges()
		return

	match state:
		"free":
			_state_free(delta)
		"attack":
			_state_attack(delta)
		"dodge":
			_state_dodge(delta)
		"hurt":
			apply_friction(delta, 1600.0)
			if state_t >= HURT_TIME:
				_set_state("free")
		"stagger":
			apply_friction(delta, 1600.0)
			if stagger <= 0.0:
				_set_state("free")
		"heal":
			_state_heal(delta)

	if state != "free":
		blocking = false
	move_physics(delta)
	if on_floor:
		coyote = COYOTE
		air_jumps = 1 if double_jump else 0
		air_dodged = false
	else:
		coyote = maxf(0.0, coyote - delta)
	cape_wave += delta * (2.0 + absf(vel.x) * 0.02)
	queue_redraw()
	ctrl.clear_edges()


func _set_state(s: String) -> void:
	state = s
	state_t = 0.0


func _regen(delta: float) -> void:
	if stamina_delay > 0.0:
		stamina_delay -= delta
	elif state != "attack" and state != "dodge":
		var r := STAMINA_REGEN * stamina_regen_mul * (0.3 if blocking else 1.0)
		stamina = minf(max_stamina, stamina + r * delta)
	atp = minf(max_atp, atp + ATP_REGEN * atp_regen_mul * delta)


func _use_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	stamina_delay = STAMINA_DELAY


func _state_free(delta: float) -> void:
	var want_block := ctrl.block_held
	if want_block and not blocking:
		block_t = 0.0
	blocking = want_block
	if blocking:
		block_t += delta

	# Aktionen nach Priorität
	if dodge_buf > 0.0 and stamina > 0.0 and dodge_cd <= 0.0 and (on_floor or not air_dodged):
		_start_dodge()
		return
	if ctrl.heal_pressed and heal_charges > 0 and on_floor:
		_start_heal()
		return
	if ctrl.skill1_pressed and atp >= PULSE_COST:
		_start_pulse()
		return
	if ctrl.skill2_pressed and atp >= ANTIBODY_COST:
		atp -= ANTIBODY_COST
		blocking = false
		combo = 0
		_set_state("attack")
		start_attack(attacks()["antibody"])
		return
	if attack_buf > 0.0 and stamina > 0.0:
		_start_melee()
		return

	# Springen / Durchfallen
	if jump_buf > 0.0:
		if ctrl.down and is_on_platform():
			drop_through = 0.25
			position.y += 2.0
			on_floor = false
			jump_buf = 0.0
		elif on_floor or coyote > 0.0:
			_jump(JUMP_VEL)
		elif air_jumps > 0:
			air_jumps -= 1
			_jump(AIR_JUMP_VEL)
			room.fx.ring(position + Vector2(0, -10), 30.0, color, 0.3)
	if not ctrl.jump_held and vel.y < -300.0:
		vel.y = -300.0  # variable Sprunghöhe

	# Laufen
	var target := ctrl.move * (BLOCK_SPEED if blocking else RUN_SPEED)
	var acc := ACCEL if on_floor else AIR_ACCEL
	vel.x = move_toward(vel.x, target, acc * delta)
	if ctrl.move != 0.0:
		facing = 1 if ctrl.move > 0.0 else -1
	if on_floor and absf(vel.x) > 20.0:
		run_phase += absf(vel.x) * delta * 0.034


func _jump(v: float) -> void:
	vel.y = v
	on_floor = false
	coyote = 0.0
	jump_buf = 0.0
	Audio.play("jump", -4.0)


func _start_melee() -> void:
	attack_buf = 0.0
	blocking = false
	var a: Attack
	if not on_floor:
		a = attacks()["air"]
		combo = 0
	else:
		if combo_window > 0.0 and combo < 3:
			combo += 1
		else:
			combo = 1
		a = attacks()[["slash1", "slash2", "thrust"][combo - 1]]
	if ctrl.move != 0.0:
		facing = 1 if ctrl.move > 0.0 else -1
	_use_stamina(a.stamina)
	var m := dmg_mul
	if combo == 3 and run and run.stacks("complement") > 0:
		m *= 1.6
	_set_state("attack")
	start_attack(a, m, reach_mul)


func _start_pulse() -> void:
	atp -= PULSE_COST
	blocking = false
	combo = 0
	var a := Attack.make({"id": "pulse", "startup": 0.16, "active": 0.12, "recovery": 0.26, "damage": 30.0 * pulse_mul,
		"box": Rect2(-150 * pulse_mul, -175 - 30 * (pulse_mul - 1.0), 300 * pulse_mul, 205 + 30 * (pulse_mul - 1.0)),
		"poise": 100.0, "knockback": Vector2(560, -280), "sfx": "pulse", "hit_sfx": "hit_heavy", "tag": "radial",
		"hitstop": 0.07})
	_set_state("attack")
	start_attack(a)


func _state_attack(delta: float) -> void:
	update_attack(delta)
	if on_floor:
		apply_friction(delta, 1800.0)
	# Rolle bricht die Erholungsphase ab (Animation-Cancel wie in Souls-Spielen)
	if cur_attack != null and attack_phase() == "recovery" and dodge_buf > 0.0 and stamina > 0.0:
		cancel_attack()
		_start_dodge()
		return
	# Kombo fortsetzen
	if cur_attack != null and attack_phase() == "recovery" and attack_buf > 0.0 and phase_progress() > 0.25 \
			and combo > 0 and combo < 3 and on_floor and stamina > 0.0:
		cur_attack = null
		combo_window = COMBO_WINDOW
		_start_melee()
		return
	if cur_attack == null:
		_set_state("free")
		combo_window = COMBO_WINDOW if combo > 0 and combo < 3 else 0.0
		if combo >= 3:
			combo = 0


func _start_dodge() -> void:
	dodge_buf = 0.0
	blocking = false
	cancel_attack()
	dodge_dir = facing
	if ctrl.move != 0.0:
		dodge_dir = 1 if ctrl.move > 0.0 else -1
	facing = dodge_dir
	_use_stamina(DODGE_COST * dodge_cost_mul)
	invuln = DODGE_IFRAMES + iframe_bonus
	ghost = true
	if not on_floor:
		air_dodged = true
		vel.y = 0.0
	_set_state("dodge")
	Audio.play("dodge")


func _state_dodge(_delta: float) -> void:
	var k := clampf(state_t / DODGE_TIME, 0.0, 1.0)
	vel.x = dodge_dir * DODGE_SPEED * (1.0 - k * k * 0.8)
	if not on_floor and state_t < 0.22:
		vel.y = minf(vel.y, 0.0)
		gravity_scale = 0.0
	else:
		gravity_scale = 1.0
	# Nach den I-Frames darf ein Sprung die Rolle abbrechen (z. B. um einer
	# nachlaufenden Schockwelle zu entgehen).
	var jump_cancel := jump_buf > 0.0 and on_floor and state_t >= DODGE_IFRAMES + iframe_bonus
	if state_t >= DODGE_TIME or jump_cancel:
		ghost = false
		gravity_scale = 1.0
		dodge_cd = 0.08
		_set_state("free")
		if jump_cancel:
			_jump(JUMP_VEL)


func _start_heal() -> void:
	heal_charges -= 1
	heal_done = false
	blocking = false
	_set_state("heal")
	Audio.play("heal")


func _state_heal(delta: float) -> void:
	apply_friction(delta)
	if not heal_done and state_t >= HEAL_AT:
		heal_done = true
		heal(max_hp * 0.4)
		room.fx.burst(center(), Color(0.6, 1.0, 0.7), 16, 160.0, 4.0)
		room.fx.text(position + Vector2(0, -110), "+%d" % int(max_hp * 0.4), Color(0.6, 1.0, 0.7))
	if state_t >= HEAL_TIME:
		_set_state("free")


# ---------------------------------------------------------------------------
# Angriffs-Hooks
# ---------------------------------------------------------------------------
func _on_attack_active(a: Attack) -> void:
	if a.tag == "antibody":
		var p := Projectile.new()
		var opson := run != null and run.stacks("opsonin") > 0
		p.setup_antibody(position + Vector2(facing * 30, -62), facing, 22.0 * dmg_mul * (1.5 if opson else 1.0), opson)
		room.add_projectile(p)
	elif a.tag == "radial":
		room.fx.ring(center(), 160.0 * pulse_mul, color, 0.45, 10.0)
		room.fx.burst(center(), color, 24, 420.0, 4.0)
		room.shake(6.0)
	if atk_hitbox != null and riposte > 0.0 and a.tag == "":
		atk_hitbox.crit = true
		atk_hitbox.damage *= 2.0
		riposte = 0.0


func hurtbox() -> Rect2:
	if state == "dodge":
		var r := body_rect()
		return Rect2(r.position.x, r.end.y - 48.0, r.size.x, 48.0)
	return super.hurtbox()


# ---------------------------------------------------------------------------
# Treffer
# ---------------------------------------------------------------------------
## Blockt nur Angriffe von vorn (Quelle vor der Figur oder direkt über ihr).
func faces_source(x: float) -> bool:
	var dx := x - position.x
	return absf(dx) <= 24.0 or signf(dx) == float(facing)


func _try_block(hb: Hitbox) -> String:
	if not blocking or state != "free" or not hb.attack.blockable:
		return ""
	if not faces_source(hb.source_pos.x):
		return ""
	if block_t <= PARRY_WINDOW and hb.attack.parryable:
		parry_flash = 0.35
		stamina = minf(max_stamina, stamina + 10.0)
		riposte = 1.5
		Audio.play("parry")
		return "parried"
	_use_stamina(8.0 + hb.damage * 1.1)
	var push := signf(position.x - hb.source_pos.x)
	if push == 0.0:
		push = -float(facing)
	if stamina <= 0.0:
		# Deckung gebrochen: kein Schaden durch diesen Treffer, aber Taumeln.
		# Kurze Schonfrist, damit Folgetreffer desselben Angriffs (Doppelhieb,
		# Fächerspucke, Regen) nicht wie „Schaden trotz Block“ wirken.
		blocking = false
		stagger = 0.6
		mercy = 0.7
		_set_state("stagger")
		vel.x = push * 260.0
		Audio.play("hit_heavy")
		return "guardbreak"
	vel.x = push * 170.0
	Audio.play("block")
	return "blocked"


func _damage_taken_mul(hb: Hitbox) -> float:
	if god_mode:
		return 0.0
	var m := dmg_taken_mul
	if run and hb.enemy_kind != "":
		m *= 1.0 - Evolution.MEMORY_DEF_PER_LEVEL * run.memory_level(hb.enemy_kind)
	return m


func _lethal_save() -> bool:
	if run and run.stacks("apoptosis") > 0 and not apoptosis_used:
		apoptosis_used = true
		room.fx.text(position + Vector2(0, -120), "Apoptose verhindert!", Color(1, 0.9, 0.5))
		return true
	return false


func _on_damaged(hb: Hitbox, _dmg: float) -> void:
	cancel_attack()
	blocking = false
	ghost = false
	gravity_scale = 1.0
	mercy = MERCY_TIME
	vel = Vector2(hb.knockback.x * 0.8, minf(hb.knockback.y, -120.0))
	on_floor = false
	_set_state("hurt")
	Audio.play("hurt")


func _on_died() -> void:
	state = "dead"
	ghost = false
	Audio.play("player_death")


func _on_landed() -> void:
	if state == "free" and vel.x == 0.0:
		pass
	Audio.play("land", -10.0)


# ---------------------------------------------------------------------------
# Zeichnen
# ---------------------------------------------------------------------------
func _draw() -> void:
	var rot := 0.0
	if dead:
		rot = -float(facing) * Rig.ease_io(death_t / 0.6) * 1.45
	draw_set_transform(Vector2.ZERO, rot, Vector2(facing, 1.0))
	_draw_body()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_overlay()


func _pose() -> Dictionary:
	var t := anim_t
	var bob := 0.0
	var lean := 0.0
	var lf := Vector2(0.18, 0.25)
	var lb := Vector2(-0.14, 0.18)
	var af := Vector2(0.55, 1.05)
	var ab := Vector2(0.2, 0.6)
	if not on_floor:
		if vel.y < 0.0:
			lf = Vector2(0.75, 1.5)
			lb = Vector2(-0.15, 1.0)
		else:
			lf = Vector2(0.4, 0.7)
			lb = Vector2(-0.3, 0.45)
		af = Vector2(0.9, 0.8)
		ab = Vector2(-0.7, 0.5)
	elif absf(vel.x) > 30.0:
		var a := Rig.run_leg(run_phase)
		var b := Rig.run_leg(run_phase + PI)
		lf = a
		lb = b
		bob = -absf(sin(run_phase)) * 3.0
		lean = 0.14
		af = Vector2(0.75 - sin(run_phase) * 0.3, 1.0)
		ab = Vector2(sin(run_phase) * 0.7, 0.7)
	else:
		bob = sin(t * 2.4) * 1.2
	if blocking:
		af = Vector2(1.3, 1.55)
		ab = Vector2(1.45, 1.05)
		lean = -0.04
		lf = Vector2(0.38, 0.5)
		lb = Vector2(-0.38, 0.3)
	match state:
		"hurt":
			lean = -0.35
			af = Vector2(-0.5, 0.6)
			ab = Vector2(-0.8, 0.4)
		"stagger":
			lean = -0.2 + sin(t * 12.0) * 0.05
			af = Vector2(0.1, 0.3)
			ab = Vector2(-0.1, 0.3)
		"heal":
			lean = 0.12
			af = Vector2(1.0, 1.9)
			ab = Vector2(1.15, 1.75)
			lf = Vector2(0.3, 0.7)
			lb = Vector2(-0.3, 0.7)
			bob = 4.0
		"dead":
			af = Vector2(0.4, 0.2)
			ab = Vector2(-0.3, 0.2)
	if cur_attack != null:
		var ph := attack_phase()
		var k := Rig.ease_io(phase_progress())
		var pr := phase_progress()
		match cur_attack.id:
			"slash1":
				match ph:
					"startup":
						af = Vector2(lerpf(0.6, -2.5, k), 0.3)
						lean = -0.1 * k
					"active":
						af = Vector2(lerpf(-2.5, 1.9, k), 0.3)
						lean = 0.25
					_:
						af = Vector2(lerpf(1.9, 0.7, pr), lerpf(0.3, 1.0, pr))
						lean = 0.2 * (1.0 - pr)
			"slash2":
				match ph:
					"startup":
						af = Vector2(lerpf(0.6, 2.3, k), 0.2)
					"active":
						af = Vector2(lerpf(2.3, -2.1, k), 0.2)
						lean = 0.15
					_:
						af = Vector2(lerpf(-2.1, 0.6, pr), lerpf(0.2, 1.0, pr))
			"thrust":
				match ph:
					"startup":
						af = Vector2(lerpf(0.6, -0.3, k), lerpf(1.0, 2.1, k))
						lean = -0.1
					"active":
						af = Vector2(1.5, 0.05)
						lean = 0.35
						lf = Vector2(0.8, 0.3)
						lb = Vector2(-0.7, 0.2)
					_:
						af = Vector2(lerpf(1.5, 0.6, pr), lerpf(0.05, 1.0, pr))
						lean = 0.35 * (1.0 - pr)
			"air":
				var sweep := -2.6 + TAU * 0.9 * (pr if ph == "active" else (0.0 if ph == "startup" else 1.0))
				af = Vector2(sweep, 0.2)
				lf = Vector2(0.9, 1.6)
				lb = Vector2(0.2, 1.4)
			"pulse":
				var s := k if ph == "startup" else 1.0
				if ph == "recovery":
					s = 1.0 - pr
				af = Vector2(lerpf(0.5, 2.4, s), 0.2)
				ab = Vector2(lerpf(0.2, -2.4, s), 0.2)
				lf = Vector2(0.45, 0.5)
				lb = Vector2(-0.45, 0.4)
			"antibody":
				if ph == "startup":
					af = Vector2(lerpf(0.6, -2.0, k), 0.6)
				else:
					af = Vector2(1.4, 0.1)
					lean = 0.15
	return {"bob": bob, "lean": lean, "lf": lf, "lb": lb, "af": af, "ab": ab}


func _draw_body() -> void:
	if state == "dodge":
		_draw_rolled()
		return
	var p := _pose()
	var t := anim_t
	var hip := Vector2(0, -44 + p["bob"])
	var lean: float = p["lean"]
	var chest := hip + Rig.dir(PI + lean) * 30.0
	var neck := chest + Rig.dir(PI + lean * 1.2) * 8.0
	var head := neck + Vector2(2, -12)
	var sh_f := chest + Vector2(4, 4)
	var sh_b := chest + Vector2(-5, 4)
	var lf: Vector2 = p["lf"]
	var lb: Vector2 = p["lb"]
	var af: Vector2 = p["af"]
	var ab: Vector2 = p["ab"]
	var leg_f := Rig.leg(hip + Vector2(4, 0), lf.x, lf.y, 23.0, 23.0)
	var leg_b := Rig.leg(hip + Vector2(-4, 0), lb.x, lb.y, 23.0, 23.0)
	var arm_f := Rig.arm(sh_f, af.x, af.y, 17.0, 16.0)
	var arm_b := Rig.arm(sh_b, ab.x, ab.y, 17.0, 16.0)
	var accent := col(color)
	var mem := col(MEM)
	var shade := col(MEM_SHADE)
	var alpha := 1.0 if not dead else clampf(1.2 - death_t * 0.5, 0.25, 1.0)
	mem.a *= alpha
	shade.a *= alpha

	# Aura
	Gfx.glow(self, center(), 70.0, Color(color.r, color.g, color.b, 0.13 + parry_flash * 0.5))
	# Umhang aus Zellmembran
	var cape_col := Color(color.r * 0.35, color.g * 0.35, color.b * 0.45, 0.85 * alpha)
	var sway := clampf(-vel.x * float(facing) * 0.04, -18.0, 18.0)
	var cape := PackedVector2Array([sh_b + Vector2(2, -2), sh_f + Vector2(-2, -2)])
	for i in 6:
		var u := 1.0 - float(i) / 5.0
		cape.append(hip + Vector2(-10.0 - 16.0 * (1.0 - u) - sway * (1.0 - u) * 0.5 + 6.0 * u, 34.0 + sin(cape_wave * 3.0 + float(i)) * 3.0))
	draw_colored_polygon(cape, cape_col)
	draw_polyline(cape, Color(accent.r, accent.g, accent.b, 0.5 * alpha), 1.5)
	# Geißel (Mutation)
	if run and run.stacks("flagellum") > 0:
		Gfx.wavy(self, hip + Vector2(-10, -4), hip + Vector2(-58, 10), 7.0, 2.0, -t * 9.0, Color(accent.r, accent.g, accent.b, 0.8 * alpha), 3.5)
	# hinteres Bein / Arm
	Gfx.capsule(self, hip + Vector2(-4, 0), leg_b[0], 6.0, shade, OUTLINE)
	Gfx.capsule(self, leg_b[0], leg_b[1], 5.0, shade, OUTLINE)
	Gfx.capsule(self, sh_b, arm_b[0], 5.0, shade, OUTLINE)
	Gfx.capsule(self, arm_b[0], arm_b[1], 4.5, shade, OUTLINE)
	# Pseudopodien (Mutation)
	var pseudo := run.stacks("pseudopod") if run else 0
	for i in pseudo * 2:
		var base := chest + Vector2(-10, 10 + i * 6)
		Gfx.wavy(self, base, base + Vector2(-26 - i * 4, 10 + i * 6), 4.0, 1.5, t * 5.0 + i, Color(mem.r, mem.g, mem.b, 0.7 * alpha), 4.0)
	# Rumpf: Zelle mit gelapptem Kern
	var torso_c := (hip + chest) * 0.5 + Vector2(1, 0)
	var size_k := 1.0 + 0.05 * (run.stacks("membrane") if run else 0)
	Gfx.blob(self, torso_c, Vector2(16, 22) * size_k, mem, 0.05, t, OUTLINE, 2.5)
	draw_arc(torso_c, 19.0 * size_k, -1.2, 1.0, 12, Color(accent.r, accent.g, accent.b, 0.7 * alpha), 2.0)
	var nuc := col(NUCLEUS)
	nuc.a *= alpha
	for i in 3:
		var off := Vector2(sin(t * 1.5 + i * 2.1) * 1.5 + (i - 1) * 6.0, (i - 1) * 7.0 + cos(t * 1.3 + i) * 1.5)
		Gfx.disc(self, torso_c + off, 5.5 - absf(i - 1) * 0.8, nuc)
	Gfx.line(self, torso_c + Vector2(-6, -7), torso_c + Vector2(6, 7), nuc, 3.0)
	var gran := 4 + (6 if run and run.stacks("granules") > 0 else 0)
	for i in gran:
		var gp := torso_c + Vector2(Gfx.hash01(i * 3.1) * 22.0 - 11.0, Gfx.hash01(i * 7.7) * 30.0 - 15.0)
		Gfx.disc(self, gp, 1.6, Color(accent.r, accent.g, accent.b, (0.5 + 0.5 * sin(t * 3.0 + i)) * alpha))
	if run and run.stacks("cellwall") > 0:
		for i in run.stacks("cellwall") + 1:
			var y := -14.0 + i * 11.0
			draw_arc(torso_c + Vector2(0, y), 16.0, -0.9, 0.9, 8, Color(0.3, 0.28, 0.4, alpha), 4.0)
	# Schulterplatten
	Gfx.blob(self, sh_f + Vector2(0, -2), Vector2(8, 6), shade, 0.02, t, OUTLINE, 2.0)
	# vorderes Bein
	Gfx.capsule(self, hip + Vector2(4, 0), leg_f[0], 6.5, mem, OUTLINE)
	Gfx.capsule(self, leg_f[0], leg_f[1], 5.5, mem, OUTLINE)
	Gfx.line(self, leg_f[1] + Vector2(-4, 0), leg_f[1] + Vector2(8, 0), OUTLINE, 5.0)
	# Kopf mit Visier
	Gfx.blob(self, head, Vector2(12, 13), mem, 0.04, t * 1.3, OUTLINE, 2.5, 1.7)
	draw_arc(head, 14.0, -2.6, -0.6, 10, Color(shade.r, shade.g, shade.b, alpha), 3.0)
	var eye := Color(accent.r, accent.g, accent.b, alpha)
	Gfx.line(self, head + Vector2(2, -2), head + Vector2(11, -4), eye, 3.0)
	Gfx.glow(self, head + Vector2(7, -3), 12.0, Color(color.r, color.g, color.b, 0.6 * alpha))
	# Waffenarm + Lysozym-Klinge
	Gfx.capsule(self, sh_f, arm_f[0], 5.5, mem, OUTLINE)
	Gfx.capsule(self, arm_f[0], arm_f[1], 5.0, mem, OUTLINE)
	_draw_blade(sh_f, arm_f[1], af.x + af.y, accent, alpha)
	if blocking:
		# Membranschild: deutlich sichtbar, im Paradefenster golden aufleuchtend
		var parry_now := block_t <= PARRY_WINDOW
		var sc_col := Gfx.GOLD if parry_now else accent
		var bc := Color(sc_col.r, sc_col.g, sc_col.b, 0.35 + (0.3 if parry_now else 0.0))
		var sc := Vector2(30, -50)
		Gfx.glow(self, sc + Vector2(8, 0), 46.0, Color(sc_col.r, sc_col.g, sc_col.b, 0.35))
		Gfx.blob(self, sc, Vector2(12, 48), bc, 0.04, t * 3.0)
		draw_arc(sc, 36.0, -1.15, 1.15, 16, Color(sc_col.r, sc_col.g, sc_col.b, 0.95), 4.5)
		draw_arc(sc, 42.0, -0.9, 0.9, 12, Color(1, 1, 1, 0.45), 2.0)
	if state == "heal":
		var k := clampf(state_t / HEAL_AT, 0.0, 1.0)
		Gfx.glow(self, chest + Vector2(6, 6), 30.0 + 20.0 * k, Color(0.5, 1.0, 0.6, 0.5))


func _draw_blade(shoulder: Vector2, hand: Vector2, ang: float, accent: Color, alpha: float) -> void:
	var d := Rig.dir(ang)
	var n := d.orthogonal()
	var length := 46.0 * reach_mul
	var tip := hand + d * length
	var poly := PackedVector2Array([hand + n * 3.5, hand + d * (length * 0.75) + n * 4.5, tip, hand + d * (length * 0.75) - n * 2.0, hand - n * 3.0])
	draw_colored_polygon(poly, Color(accent.r, accent.g, accent.b, 0.85 * alpha))
	Gfx.line(self, hand + d * 4.0, tip - d * 6.0, Color(1, 1, 1, 0.9 * alpha), 1.5)
	Gfx.line(self, hand - n * 7.0, hand + n * 7.0, OUTLINE, 4.0)
	last_blade = tip
	if cur_attack != null and attack_phase() == "active" and cur_attack.tag == "":
		var r := shoulder.distance_to(tip)
		var a1 := atan2(tip.y - shoulder.y, tip.x - shoulder.x)
		if cur_attack.id == "thrust":
			Gfx.line(self, hand, tip + d * 40.0 * reach_mul, Color(accent.r, accent.g, accent.b, 0.45), 10.0)
		else:
			# Schweif hinter der Klinge: slash1/air drehen „nach vorn“, slash2 zurück
			var from := a1 if cur_attack.id != "slash2" else a1 - 1.5
			var to := a1 + 1.5 if cur_attack.id != "slash2" else a1
			for i in 3:
				draw_arc(shoulder, r - i * 7.0, from, to, 14, Color(accent.r, accent.g, accent.b, 0.4 - i * 0.12), 9.0 - i * 2.5)


func _draw_rolled() -> void:
	var t := anim_t
	var c := Vector2(0, -26)
	var spin := state_t * 18.0
	var accent := col(color)
	for i in 3:
		draw_arc(c - Vector2(14 + i * 10, 0), 22.0 - i * 3.0, 1.9, 4.4, 10, Color(accent.r, accent.g, accent.b, 0.35 - i * 0.1), 3.0)
	Gfx.glow(self, c, 52.0, Color(color.r, color.g, color.b, 0.25))
	Gfx.blob(self, c, Vector2(24, 24), col(MEM), 0.06, t * 4.0, OUTLINE, 2.5)
	for i in 3:
		var a := spin + i * 2.1
		Gfx.disc(self, c + Vector2(cos(a), sin(a)) * 9.0, 6.0, col(NUCLEUS))
	draw_arc(c, 26.0, spin, spin + 2.0, 10, accent, 3.0)


func _draw_overlay() -> void:
	if room and Settings.show_hitboxes:
		_draw_debug_boxes()


func _draw_debug_boxes() -> void:
	var hb := hurtbox()
	draw_rect(Rect2(hb.position - position, hb.size), Color(0.2, 1, 0.3, 0.8), false, 1.5)
	var ah := active_hitbox()
	if ah != null:
		draw_rect(Rect2(ah.rect.position - position, ah.rect.size), Color(1, 0.2, 0.2, 0.8), false, 2.0)
