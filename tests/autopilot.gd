extends RefCounted
## Autopilot: steuert die Spielfigur wie ein menschlicher Spieler über
## PlayerControl (laufen, springen, angreifen, blocken, parieren, ausweichen,
## Fähigkeiten, heilen). Wird für den Gesamtdurchlauf-Test und für die
## Video-/Screenshot-Aufnahmen benutzt; im Spiel selbst gibt es ihn nicht.
##
##   var ap = preload("res://tests/autopilot.gd").new()
##   game.autopilot = ap.drive

var stuck_t := 0.0
var last_x := 0.0
var block_hold := 0.0
var think_t := 0.0
var rng := RandomNumberGenerator.new()
## 0..1: wie oft der Bot gezielt pariert statt nur zu blocken (für Aufnahmen)
var parry_bias := 0.35
## true: blockt nur einen Teil der Angriffe (wirkt menschlicher, Treffer sichtbar)
var sloppy := false


func _init(seed_v := 1) -> void:
	rng.seed = seed_v


func drive(game: Game) -> void:
	var p: Player = game.player
	var r: Room = game.room
	if p == null or r == null or p.dead:
		return
	var c := p.ctrl
	c.human = false
	c.move = 0.0
	c.down = false
	c.jump_held = false
	var dt := 1.0 / 60.0
	block_hold = maxf(0.0, block_hold - dt)

	var target: Enemy = _nearest(r, p)
	# --- Gefahren erkennen -------------------------------------------------
	if _handle_projectiles(r, p, c):
		return
	if target != null and _handle_threat(target, p, c):
		return
	c.block_held = block_hold > 0.0

	# --- Heilen ------------------------------------------------------------
	if p.hp < p.max_hp * 0.38 and p.heal_charges > 0 and p.state == "free" and p.on_floor \
			and (target == null or absf(target.position.x - p.position.x) > 260.0):
		c.heal_pressed = true
		return

	if target == null:
		# Raum frei: zum Ausgang laufen
		if r.cleared:
			c.move = 1.0
			_unstick(p, c)
		return

	var dx := target.position.x - p.position.x
	var dy := target.position.y - p.position.y
	var dist := absf(dx)
	var dir := 1.0 if dx > 0.0 else -1.0

	# --- Fähigkeiten -------------------------------------------------------
	if p.state == "free" and p.atp >= Player.PULSE_COST and _count_near(r, p, 170.0) >= 2:
		c.skill1_pressed = true
	elif p.state == "free" and p.atp >= Player.ANTIBODY_COST + 20.0 and dist > 220.0 and dist < 520.0 \
			and absf(dy) < 60.0 and (target.kind == "flagellate" or target.kind == "boss"):
		p.facing = int(dir)
		c.move = dir * 0.01
		c.skill2_pressed = true
		return

	# --- Annähern und angreifen ---------------------------------------------
	var want := 70.0 if target.kind != "brute" and target.kind != "boss" else 95.0
	if dy < -90.0 and dist < 260.0 and p.on_floor:
		# Gegner steht auf einer Plattform
		c.move = dir
		c.jump_pressed = true
		c.jump_held = true
	elif dist > want:
		c.move = dir
		_unstick(p, c)
	elif dist < 36.0 and target.kind != "brute":
		c.move = -dir * 0.6
	else:
		if int(signf(dx)) != p.facing:
			c.move = dir * 0.2
	if dist < want + 45.0 and absf(dy) < 100.0 and not c.block_held:
		if int(signf(dx)) == p.facing or dist < 30.0:
			c.attack_pressed = true


func _nearest(r: Room, p: Player) -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in r.enemies:
		if e.dead or e.spawn_t > 0.0:
			continue
		var d := absf(e.position.x - p.position.x) + absf(e.position.y - p.position.y) * 0.5
		if d < bd:
			bd = d
			best = e
	return best


func _count_near(r: Room, p: Player, radius: float) -> int:
	var n := 0
	for e in r.enemies:
		if not e.dead and e.spawn_t <= 0.0 and e.position.distance_to(p.position) < radius:
			n += 1
	return n


## Reagiert auf einen laufenden Gegnerangriff. true = Eingabe gesetzt.
func _handle_threat(e: Enemy, p: Player, c: PlayerControl) -> bool:
	if e.cur_attack == null or e.attack_phase() == "recovery":
		return false
	var a := e.cur_attack
	var dx := e.position.x - p.position.x
	var dist := absf(dx)
	var reach := a.box.end.x + a.lunge * a.startup + 90.0
	if a.tag == "rain" or a.tag == "spikes" or a.tag == "summon" or a.tag == "spit" or a.tag == "fan":
		return false
	if dist > reach:
		return false
	var left := a.startup - e.atk_t
	var dir := 1.0 if dx > 0.0 else -1.0
	if p.state == "attack":
		# eigene Kombo abbrechen: nicht weiter angreifen, Ausweichen/Block vormerken
		if not a.blockable or left < 0.25:
			c.dodge_pressed = not a.blockable
			c.block_held = a.blockable
			c.move = -dir if a.tag != "charge" else dir
		return true
	if not a.blockable:
		# rot markiert: rechtzeitig wegrollen (bei Ansturm durch den Gegner hindurch)
		if left < 0.2 and left > -0.05 and p.state == "free":
			c.dodge_pressed = true
			c.move = dir if a.tag == "charge" or dist < 70.0 else -dir
			return true
		if a.tag == "slam" and dist < 140.0:
			c.move = -dir
			return true
		return false
	if sloppy and rng.randf() < 0.004:
		return false
	# blockbar: Gegner anschauen und Deckung heben (manchmal genau zum Parieren)
	if p.state != "free":
		return false
	if int(signf(dx)) != p.facing and dist > 20.0:
		c.move = dir * 0.05
	var parry := rng.randf() < parry_bias
	if parry and left > 0.17:
		c.block_held = false
		return true
	c.block_held = true
	block_hold = 0.25
	return true


func _handle_projectiles(r: Room, p: Player, c: PlayerControl) -> bool:
	for pr in r.projectiles:
		if pr.team != 1 or pr.dead:
			continue
		var dx := pr.position.x - p.position.x
		match pr.kind:
			"shockwave":
				if absf(dx) < 150.0 and signf(pr.vel.x) == -signf(dx) and p.on_floor:
					c.jump_pressed = true
					c.jump_held = true
					return true
			"rain", "spike":
				var warn := pr.t < pr.delay + (0.2 if pr.kind == "rain" else 0.05)
				if absf(dx) < 70.0 and (warn or pr.is_active()):
					c.move = -1.0 if dx > 0.0 else 1.0
					if absf(dx) < 40.0 and pr.t > pr.delay - 0.3 and p.state == "free":
						c.dodge_pressed = true
					return true
			"toxin":
				if absf(dx) < 160.0 and signf(pr.vel.x) == -signf(dx) and p.state == "free":
					if int(signf(dx)) != p.facing:
						c.move = signf(dx) * 0.05
					c.block_held = true
					block_hold = 0.2
					return true
	return false


func _unstick(p: Player, c: PlayerControl) -> void:
	if absf(p.position.x - last_x) < 0.5 and absf(c.move) > 0.5:
		stuck_t += 1.0 / 60.0
	else:
		stuck_t = 0.0
	last_x = p.position.x
	if stuck_t > 0.35 and p.on_floor:
		c.jump_pressed = true
		c.jump_held = true
		stuck_t = 0.0
