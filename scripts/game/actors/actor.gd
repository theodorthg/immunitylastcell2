class_name Actor
extends Node2D
## Basisklasse für alle Kämpfer (Spieler, Bakterien, Boss).
##
## Enthält: eigene AABB-Physik gegen das Gelände, den zeitlichen Ablauf von
## Angriffen (Startup/Active/Recovery), die Trefferannahme (receive_hit) und
## gemeinsame Zeichenhilfen. Der Ursprung (position) liegt an den FÜSSEN.
## Unterklassen überschreiben die mit _ beginnenden Hooks.

signal died(actor: Actor)

const GRAVITY := 2000.0
const MAX_FALL := 1400.0

var room: Room = null
var team := 1                  ## 0 = Spieler, 1 = Bakterien
var kind := ""                 ## Typ-Schlüssel, z. B. "coccus"
var display_name := ""
var vel := Vector2.ZERO
var facing := 1
var on_floor := false
var body_size := Vector2(40, 90)
var max_hp := 100.0
var hp := 100.0
var dead := false
var death_t := 0.0
var invuln := 0.0              ## Unverwundbarkeit durch Ausweichen (I-Frames)
var mercy := 0.0               ## kurze Schonfrist nach erlittenem Treffer
var flash := 0.0               ## weißes Aufblitzen bei Treffer
var stagger := 0.0             ## Taumeln: keine Aktionen möglich
var max_poise := 30.0
var poise := 30.0
var super_armor := false       ## während Angriffen kein Rückstoß / Taumeln
var anim_t := 0.0
var cur_attack: Attack = null
var atk_t := 0.0
var atk_hitbox: Hitbox = null
var atk_reach := 1.0
var atk_dmg_mul := 1.0
var gravity_scale := 1.0
var drop_through := 0.0
var ghost := false             ## durchdringt andere Kämpfer (Ausweichrolle)
var solid_to_actors := true
var heavy := 1.0               ## Masse beim Wegschieben (Boss sehr schwer)
var last_hit_result := ""
var hp_bar_t := 0.0            ## Lebensbalken kurz einblenden


# ---------------------------------------------------------------------------
# Geometrie
# ---------------------------------------------------------------------------
func body_rect() -> Rect2:
	return Rect2(position.x - body_size.x * 0.5, position.y - body_size.y, body_size.x, body_size.y)


## Trefferzone des Körpers. Standard: etwas schmaler als der Kollisionskörper.
func hurtbox() -> Rect2:
	var r := body_rect()
	return r.grow_individual(-2, -4, -2, 0)


func center() -> Vector2:
	return position - Vector2(0, body_size.y * 0.5)


func is_alive() -> bool:
	return not dead


# ---------------------------------------------------------------------------
# Physik
# ---------------------------------------------------------------------------
func move_physics(delta: float) -> void:
	vel.y = minf(vel.y + GRAVITY * gravity_scale * delta, MAX_FALL)
	if drop_through > 0.0:
		drop_through -= delta
	var solids: Array[Rect2] = []
	if room != null:
		solids = room.solids
	# horizontal
	position.x += vel.x * delta
	var r := body_rect()
	for s in solids:
		if r.intersects(s):
			if vel.x > 0.0 or (vel.x == 0.0 and r.get_center().x < s.get_center().x):
				position.x = s.position.x - body_size.x * 0.5
			else:
				position.x = s.end.x + body_size.x * 0.5
			vel.x = 0.0
			r = body_rect()
	# vertikal
	var old_bottom := position.y
	position.y += vel.y * delta
	var was_on_floor := on_floor
	on_floor = false
	r = body_rect()
	for s in solids:
		if r.intersects(s):
			if vel.y >= 0.0:
				position.y = s.position.y
				on_floor = true
			else:
				position.y = s.end.y + body_size.y
			vel.y = 0.0
			r = body_rect()
	if vel.y >= 0.0 and drop_through <= 0.0 and room:
		for p in room.platforms:
			if old_bottom <= p.position.y + 1.0 and position.y >= p.position.y \
					and r.end.x > p.position.x and r.position.x < p.end.x:
				position.y = p.position.y
				vel.y = 0.0
				on_floor = true
	if on_floor and not was_on_floor:
		_on_landed()


## Nach einem Wegschieben: aus Wänden herausdrücken.
func resolve_solids_x() -> void:
	if room == null:
		return
	var r := body_rect()
	for s in room.solids:
		if r.intersects(s):
			if r.get_center().x < s.get_center().x:
				position.x = s.position.x - body_size.x * 0.5
			else:
				position.x = s.end.x + body_size.x * 0.5
			r = body_rect()


func is_on_platform() -> bool:
	if room == null or not on_floor:
		return false
	for p in room.platforms:
		if absf(position.y - p.position.y) < 1.5 and position.x > p.position.x and position.x < p.end.x:
			return true
	return false


# ---------------------------------------------------------------------------
# Angriffe
# ---------------------------------------------------------------------------
func start_attack(a: Attack, dmg_mul := 1.0, reach := 1.0) -> void:
	cur_attack = a
	atk_t = 0.0
	atk_hitbox = null
	atk_dmg_mul = dmg_mul
	atk_reach = reach
	_on_attack_start(a)


func cancel_attack() -> void:
	if cur_attack != null:
		var a := cur_attack
		cur_attack = null
		atk_hitbox = null
		_on_attack_end(a, true)


## Phase des laufenden Angriffs: "startup", "active", "recovery" oder "".
func attack_phase() -> String:
	if cur_attack == null:
		return ""
	if atk_t < cur_attack.startup:
		return "startup"
	if atk_t < cur_attack.startup + cur_attack.active:
		return "active"
	return "recovery"


## Fortschritt 0..1 innerhalb der aktuellen Phase.
func phase_progress() -> float:
	var a := cur_attack
	if a == null:
		return 0.0
	match attack_phase():
		"startup":
			return atk_t / maxf(a.startup, 0.001)
		"active":
			return (atk_t - a.startup) / maxf(a.active, 0.001)
		_:
			return clampf((atk_t - a.startup - a.active) / maxf(a.recovery, 0.001), 0.0, 1.0)


func update_attack(delta: float) -> void:
	if cur_attack == null:
		return
	var a := cur_attack
	atk_t += delta
	if a.lunge != 0.0 and atk_t >= a.startup * a.lunge_from and atk_t < a.startup + a.active:
		vel.x = facing * a.lunge
	if atk_hitbox == null and atk_t >= a.startup:
		atk_hitbox = Hitbox.new(self, a, team)
		atk_hitbox.damage = a.damage * atk_dmg_mul
		atk_hitbox.enemy_kind = kind
		Audio.play(a.sfx)
		_on_attack_active(a)
	if atk_t >= a.total():
		cur_attack = null
		atk_hitbox = null
		_on_attack_end(a, false)


## Wird vom Raum jeden Physik-Frame abgefragt.
func active_hitbox() -> Hitbox:
	if cur_attack == null or atk_hitbox == null or dead:
		return null
	if attack_phase() != "active" or cur_attack.damage <= 0.0:
		return null
	atk_hitbox.rect = cur_attack.world_box(position, facing, atk_reach)
	atk_hitbox.source_pos = position
	var kb := cur_attack.knockback
	atk_hitbox.knockback = Vector2(kb.x * facing, kb.y)
	return atk_hitbox


# ---------------------------------------------------------------------------
# Treffer
# ---------------------------------------------------------------------------
## Zentrale Trefferannahme. Rückgabe: "dodged", "immune", "blocked", "parried",
## "guardbreak", "hit", "killed" oder "none".
func receive_hit(hb: Hitbox) -> String:
	if dead:
		return "none"
	if invuln > 0.0:
		return "dodged"
	if mercy > 0.0:
		return "immune"
	var blk := _try_block(hb)
	if blk != "":
		last_hit_result = blk
		return blk
	var dmg := hb.damage * _damage_taken_mul(hb)
	hp -= dmg
	flash = 0.16
	hp_bar_t = 3.0
	if room:
		room.on_damage_dealt(self, hb, dmg)
	if hp <= 0.0 and _lethal_save():
		hp = 1.0
	if hp <= 0.0:
		hp = 0.0
		die()
		last_hit_result = "killed"
		return "killed"
	_on_damaged(hb, dmg)
	last_hit_result = "hit"
	return "hit"


func die() -> void:
	if dead:
		return
	dead = true
	death_t = 0.0
	cur_attack = null
	atk_hitbox = null
	vel.x *= 0.3
	_on_died()
	died.emit(self)


func apply_knockback(kb: Vector2, scale_v := 1.0) -> void:
	if super_armor and cur_attack != null:
		return
	vel = kb * scale_v / heavy
	if vel.y < 0.0:
		on_floor = false


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func tick_timers(delta: float) -> void:
	anim_t += delta
	invuln = maxf(0.0, invuln - delta)
	mercy = maxf(0.0, mercy - delta)
	flash = maxf(0.0, flash - delta)
	stagger = maxf(0.0, stagger - delta)
	hp_bar_t = maxf(0.0, hp_bar_t - delta)


func apply_friction(delta: float, amount := 2400.0) -> void:
	if on_floor:
		vel.x = move_toward(vel.x, 0.0, amount * delta)
	else:
		vel.x = move_toward(vel.x, 0.0, amount * 0.25 * delta)


# ---------------------------------------------------------------------------
# Zeichnen
# ---------------------------------------------------------------------------
## Farbe mit Treffer-Aufblitzen.
func col(c: Color) -> Color:
	if flash > 0.0:
		return c.lerp(Color(1, 1, 1, c.a), clampf(flash / 0.16, 0.0, 1.0) * 0.85)
	return c


func _draw() -> void:
	if PerfOverlay.off.has("actors"):
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
	_draw_body()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_overlay()


# ---------------------------------------------------------------------------
# Hooks für Unterklassen
# ---------------------------------------------------------------------------
func _try_block(_hb: Hitbox) -> String:
	return ""


## true = tödlichen Treffer mit 1 LP überleben (Mutation „Apoptose-Resistenz“).
func _lethal_save() -> bool:
	return false


func _damage_taken_mul(_hb: Hitbox) -> float:
	return 1.0


func _on_damaged(_hb: Hitbox, _dmg: float) -> void:
	pass


func _on_died() -> void:
	pass


func _on_landed() -> void:
	pass


func _on_attack_start(_a: Attack) -> void:
	pass


func _on_attack_active(_a: Attack) -> void:
	pass


func _on_attack_end(_a: Attack, _interrupted: bool) -> void:
	pass


func _draw_body() -> void:
	pass


func _draw_overlay() -> void:
	pass
