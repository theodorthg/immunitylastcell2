class_name Enemy
extends Actor
## Basisklasse der Bakterien: einfache, gut lesbare KI.
##
## Ablauf: schlafen bis der Spieler in Reichweite ist -> annähern bzw. Abstand
## halten -> Angriff aus der Liste wählen (Reichweite, Abklingzeit, Gewicht)
## -> Startup (sichtbarer Telegraph) -> Active -> Recovery (Strafgelegenheit).
## Unterklassen definieren Werte (_configure), Angriffe und Aussehen.

const KINDS := {
	"coccus": "res://scripts/game/actors/enemies/coccus.gd",
	"bacillus": "res://scripts/game/actors/enemies/bacillus.gd",
	"spirillum": "res://scripts/game/actors/enemies/spirillum.gd",
	"flagellate": "res://scripts/game/actors/enemies/flagellate.gd",
	"brute": "res://scripts/game/actors/enemies/brute.gd",
	"boss": "res://scripts/game/actors/enemies/boss.gd",
}

## Anzeigenamen für HUD, Evolutionsbildschirm und Gedächtnis-Kodex.
const NAMES := {
	"coccus": "Staphylokokken-Krieger",
	"bacillus": "Bazillen-Lanzer",
	"spirillum": "Spirillen-Peitscher",
	"flagellate": "Geißel-Speier",
	"brute": "Streptokokken-Koloss",
	"boss": "Septikor",
}

var attacks: Array[Attack] = []
var move_speed := 120.0
var aggro_range := 720.0
var preferred_dist := 60.0
var retreat_dist := 0.0
var global_cd := 1.0
var cd := 0.8
var atk_cds := {}
var awake := false
var elite := false
var level := 0
var dmg_mul := 1.0
var aggr := 1.0
var biomass := 3
var hesitate := 0.0
var hesitate_t := 2.0
var stagger_time := 0.5
var flinches := true          ## leichte Treffer unterbrechen das Ausholen
var walk_phase := 0.0
var main_color := Color(0.9, 0.7, 0.3)
var dark_color := Color(0.4, 0.3, 0.1)
var eye_color := Color(1.0, 0.25, 0.1)
var spawn_t := 0.0            ## Erscheinen aus einer Pore
var removed := false


static func create(p_kind: String) -> Enemy:
	var scr: GDScript = load(KINDS[p_kind])
	var e: Enemy = scr.new()
	e.kind = p_kind
	e.display_name = NAMES.get(p_kind, p_kind)
	return e


func _init() -> void:
	team = 1
	_configure()
	hp = max_hp
	poise = max_poise


## Skalierung nach Raum (Schwierigkeit steigt von Raum zu Raum) und Elite-Status.
func setup(p_level: int, run: RunState, p_elite: bool) -> void:
	level = p_level
	elite = p_elite
	var hp_mul := (1.0 + 0.08 * level) * run.enemy_hp_mul() * (1.6 if elite else 1.0)
	dmg_mul = (1.0 + 0.04 * level) * run.enemy_dmg_mul() * (1.15 if elite else 1.0)
	aggr = (1.0 + 0.045 * level) * run.aggression() * (1.15 if elite else 1.0)
	max_hp *= hp_mul
	hp = max_hp
	max_poise *= (1.3 if elite else 1.0)
	poise = max_poise
	biomass += 2 if elite else 0
	cd = randf_range(0.4, 1.0)


# ---------------------------------------------------------------------------
# Hooks für Unterklassen
# ---------------------------------------------------------------------------
func _configure() -> void:
	pass


func _on_wake() -> void:
	pass


## Kann einen Angriff vorschlagen, der die normale Auswahl ersetzt.
func _special_think(_dist: float, _dx: float) -> Attack:
	return null


# ---------------------------------------------------------------------------
# Hauptschleife
# ---------------------------------------------------------------------------
func step(delta: float) -> void:
	tick_timers(delta)
	spawn_t = maxf(0.0, spawn_t - delta)
	if dead:
		death_t += delta
		apply_friction(delta)
		move_physics(delta)
		queue_redraw()
		return
	if spawn_t > 0.0:
		queue_redraw()
		return
	cd -= delta * aggr
	for id in atk_cds:
		atk_cds[id] = float(atk_cds[id]) - delta
	if stagger > 0.0:
		apply_friction(delta, 1500.0)
	elif cur_attack != null:
		update_attack(delta)
		if cur_attack == null or cur_attack.lunge == 0.0 or attack_phase() == "recovery":
			apply_friction(delta, 1800.0)
	else:
		_think(delta)
	move_physics(delta)
	if on_floor and absf(vel.x) > 10.0:
		walk_phase += absf(vel.x) * delta * 0.045
	queue_redraw()


func _think(delta: float) -> void:
	var pl: Player = room.player if room else null
	if pl == null or pl.dead:
		vel.x = move_toward(vel.x, 0.0, 900.0 * delta)
		return
	var dx := pl.position.x - position.x
	var dy := pl.position.y - position.y
	var dist := absf(dx)
	if not awake:
		if dist < aggro_range and absf(dy) < 320.0:
			awake = true
			_on_wake()
		else:
			vel.x = move_toward(vel.x, 0.0, 900.0 * delta)
			return
	if absf(dx) > 6.0:
		facing = 1 if dx > 0.0 else -1
	hesitate_t -= delta
	if hesitate_t <= 0.0:
		hesitate_t = randf_range(1.6, 3.2) / aggr
		hesitate = randf_range(0.15, 0.45) if randf() < 0.45 else 0.0
	hesitate = maxf(0.0, hesitate - delta)
	if cd <= 0.0 and hesitate <= 0.0:
		var a := _special_think(dist, dx)
		if a == null:
			a = _choose_attack(dist, dy)
		if a != null:
			start_attack(a, dmg_mul)
			cd = global_cd / aggr + randf_range(0.0, 0.5)
			atk_cds[a.id] = a.cooldown
			return
	var target_v := 0.0
	if retreat_dist > 0.0 and dist < retreat_dist:
		target_v = -facing * move_speed
	elif dist > preferred_dist:
		target_v = facing * move_speed * minf(aggr, 1.3)
	if hesitate > 0.0:
		target_v *= 0.2
	vel.x = move_toward(vel.x, target_v, 1400.0 * delta)


func _choose_attack(dist: float, dy: float) -> Attack:
	var total := 0.0
	var options: Array[Attack] = []
	for a in attacks:
		if dist <= a.range_hint and float(atk_cds.get(a.id, 0.0)) <= 0.0 and absf(dy) < (a.box.size.y + 80.0 if a.tag != "spit" else 500.0):
			options.append(a)
			total += a.weight
	if options.is_empty():
		return null
	var r := randf() * total
	for a in options:
		r -= a.weight
		if r <= 0.0:
			return a
	return options[-1]


# ---------------------------------------------------------------------------
# Treffer
# ---------------------------------------------------------------------------
func _damage_taken_mul(hb: Hitbox) -> float:
	var m := 1.0
	if hb.team == 0 and room and room.run:
		m *= 1.0 + Evolution.MEMORY_DMG_PER_LEVEL * room.run.memory_level(kind)
	return m


func _on_damaged(hb: Hitbox, _dmg: float) -> void:
	awake = true
	poise -= hb.attack.poise
	var armored := super_armor and cur_attack != null
	if poise <= 0.0:
		poise = max_poise
		stagger = stagger_time
		cancel_attack()
		apply_knockback(hb.knockback)
	elif not armored:
		apply_knockback(hb.knockback, 0.55)
		if flinches and attack_phase() == "startup":
			cancel_attack()
			stagger = 0.18


## Spieler hat diesen Angriff pariert: langes Taumeln (Gelegenheit zum Konter).
func get_parried() -> void:
	cancel_attack()
	stagger = 1.1
	flash = 0.16
	vel.x = -facing * 160.0


func _on_died() -> void:
	Audio.play("enemy_death")
	if room:
		room.on_enemy_killed(self)


# ---------------------------------------------------------------------------
# Zeichnen (gemeinsam)
# ---------------------------------------------------------------------------
func _draw() -> void:
	var a := 1.0
	if dead:
		a = clampf(1.0 - death_t / 0.9, 0.0, 1.0)
	if spawn_t > 0.0:
		a = clampf(1.0 - spawn_t / 0.6, 0.0, 1.0)
	modulate.a = a
	var sq := 1.0
	if dead:
		sq = 1.0 - clampf(death_t / 0.9, 0.0, 1.0) * 0.55
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * (2.0 - sq), sq))
	if elite:
		Gfx.glow(self, Vector2(0, -body_size.y * 0.5), body_size.y * 0.9, Color(0.75, 0.1, 0.35, 0.35))
	_draw_body()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_overlay()


func _draw_overlay() -> void:
	if dead:
		return
	# Telegraph: rote Warnung bei nicht blockbaren Angriffen
	if cur_attack != null and attack_phase() == "startup":
		var k := phase_progress()
		if not cur_attack.blockable:
			var pulse := 0.35 + 0.35 * sin(anim_t * 30.0)
			Gfx.glow(self, Vector2(0, -body_size.y * 0.5), body_size.y * 1.1, Color(1.0, 0.05, 0.05, pulse))
			_draw_warning(Vector2(0, -body_size.y - 34.0))
		elif k > 0.55:
			var c := cur_attack.world_box(position, facing, 1.0).get_center() - position
			Gfx.glow(self, c, 26.0 * k, Color(1.0, 0.85, 0.4, 0.5 * k))
	if stagger > 0.4:
		for i in 3:
			var ang := anim_t * 5.0 + i * TAU / 3.0
			Gfx.disc(self, Vector2(cos(ang) * 16.0, -body_size.y - 10.0 + sin(ang) * 5.0), 3.0, Color(1, 0.95, 0.6, 0.9))
	if (hp_bar_t > 0.0 or elite) and hp < max_hp and kind != "boss":
		var w := clampf(body_size.x + 20.0, 50.0, 110.0)
		var y := -body_size.y - 18.0
		draw_rect(Rect2(-w * 0.5 - 1, y - 1, w + 2, 7), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w * 0.5, y, w * hp / max_hp, 5), Color(0.95, 0.2, 0.15) if not elite else Color(0.9, 0.2, 0.7))
	if Settings.show_hitboxes:
		var hb := hurtbox()
		draw_rect(Rect2(hb.position - position, hb.size), Color(0.2, 1, 0.3, 0.8), false, 1.5)
		var ah := active_hitbox()
		if ah != null:
			draw_rect(Rect2(ah.rect.position - position, ah.rect.size), Color(1, 0.2, 0.2, 0.9), false, 2.0)


func _draw_warning(p: Vector2) -> void:
	var tri := PackedVector2Array([p + Vector2(0, -14), p + Vector2(13, 9), p + Vector2(-13, 9)])
	draw_colored_polygon(tri, Color(1.0, 0.15, 0.1))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(1, 0.9, 0.8), 2.0)
	Gfx.line(self, p + Vector2(0, -6), p + Vector2(0, 2), Color.WHITE, 3.0)
	Gfx.disc(self, p + Vector2(0, 6), 1.8, Color.WHITE)


## Gemeinsame Laufbeine: [vorn(Oberschenkel, Knie), hinten(...)]
func walk_legs() -> Array[Vector2]:
	if not on_floor:
		return [Vector2(0.5, 0.9), Vector2(-0.3, 0.6)]
	if absf(vel.x) > 10.0:
		return [Rig.run_leg(walk_phase, 0.55), Rig.run_leg(walk_phase + PI, 0.55)]
	return [Vector2(0.15, 0.2), Vector2(-0.15, 0.2)]


## Armwinkel für einen typischen Hieb: von `rest` über `windup` nach `strike`.
func swing_angle(rest: float, windup: float, strike: float) -> float:
	match attack_phase():
		"startup":
			return lerpf(rest, windup, Rig.ease_io(phase_progress()))
		"active":
			return lerpf(windup, strike, Rig.ease_io(phase_progress()))
		"recovery":
			return lerpf(strike, rest, phase_progress())
	return rest


func att_is(id: String) -> bool:
	return cur_attack != null and cur_attack.id == id
