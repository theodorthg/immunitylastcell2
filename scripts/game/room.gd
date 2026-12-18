class_name Room
extends Node2D
## Ein spielbarer Raum: Gelände, Kämpfer, Geschosse, Effekte, Kamera.
##
## Feste Reihenfolge pro Physik-Frame (step):
##   1. Spieler, Gegner, Geschosse bewegen sich (eigene AABB-Physik)
##   2. Körper schieben sich auseinander (außer bei Ausweichrolle / Sprung darüber)
##   3. Trefferauflösung: alle aktiven Hitboxen gegen alle Hurtboxen
##   4. Biomasse einsammeln, Wellen, Schleuse, Kamera
## Siehe docs/adr/0003-eigene-hitboxen.md und docs/adr/0004-kampfregeln.md.

signal exited
signal player_died
signal boss_awake(boss: Enemy)
signal boss_defeated
signal message(text: String, color: Color)

var index := 0
var def := {}
var run: RunState
var player: Player
var enemies: Array[Enemy] = []
var projectiles: Array[Projectile] = []
var solids: Array[Rect2] = []
var platforms: Array[Rect2] = []
var floor_y := RoomData.FLOOR_Y
var width := 2400.0
var fx: Effects
var terrain: Terrain
var bg: RoomBackground
var actors_layer: Node2D
var proj_layer: Node2D
var camera: Camera2D
var canvas_mod: CanvasModulate
var wave := -1
var wave_delay := 0.0
var cleared := false
var gate_open := 0.0
var gate_rect := Rect2()
var hitstop_t := 0.0
var shake_amt := 0.0
var boss: Enemy = null
var done := false
var death_reported := false
var cam_x := 0.0
var beat_t := 0.0
var stats := {"blocks": 0, "parries": 0, "dodges": 0, "hits_taken": 0, "taken_by": {}}
var last_hit_by := ""          ## Name des Bakteriums, das zuletzt getroffen hat (Todesbildschirm)


func build(p_index: int, p_run: RunState, p_player: Player) -> void:
	index = p_index
	run = p_run
	def = RoomData.get_room(index)
	width = float(def["width"])
	var zone := RoomData.zone(index)
	# Kollision
	solids = [
		Rect2(-600, floor_y, width + 1200, 800),
		Rect2(-600, -2000, 600, 2000 + floor_y),
		Rect2(width, -2000, 600, 2000 + floor_y),
	]
	if index != RoomData.BOSS_ROOM:
		gate_rect = Rect2(width - 70, -2000, 70, 2000 + floor_y)
		solids.append(gate_rect)
	for p in def["platforms"]:
		platforms.append(Rect2(float(p[0]), float(p[1]), float(p[2]), 22.0))
	# Szene
	canvas_mod = CanvasModulate.new()
	add_child(canvas_mod)
	bg = RoomBackground.new()
	bg.setup(zone, width, floor_y)
	add_child(bg)
	terrain = Terrain.new()
	terrain.setup(width, floor_y, platforms, zone)
	if index == RoomData.BOSS_ROOM:
		terrain.gate_open = 0.0
	add_child(terrain)
	actors_layer = Node2D.new()
	add_child(actors_layer)
	proj_layer = Node2D.new()
	add_child(proj_layer)
	fx = Effects.new()
	add_child(fx)
	camera = Camera2D.new()
	camera.limit_left = -40
	camera.limit_right = int(width) + 40
	camera.limit_bottom = int(floor_y) + 100
	camera.limit_top = -400
	# Kamera folgt im Physik-Takt; mit Physik-Interpolation bleibt das Bild auch
	# auf 120/144-Hz-Bildschirmen flüssig (siehe docs/adr/0012).
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(camera)
	camera.make_current()
	# Spieler
	player = p_player
	player.room = self
	player.position = Vector2(140, floor_y)
	player.facing = 1
	player.on_floor = true
	actors_layer.add_child(player)
	cam_x = player.position.x + 300.0
	camera.position = Vector2(cam_x, floor_y - 260.0)
	_spawn_wave(0)
	# Startpositionen nicht von (0,0) her interpolieren
	reset_physics_interpolation.call_deferred()


# ---------------------------------------------------------------------------
# Hauptschleife
# ---------------------------------------------------------------------------
func step(delta: float) -> void:
	beat_t += delta
	var beat := maxf(0.0, sin(beat_t * TAU * 1.05)) ** 8
	canvas_mod.color = Color(1, 1, 1).darkened(0.07 * (1.0 - beat))
	if hitstop_t > 0.0:
		hitstop_t -= delta
		_update_camera(delta)
		return
	player.step(delta)
	for e in enemies:
		e.step(delta)
	for p in projectiles:
		p.step(delta)
	_push_bodies()
	_resolve_combat()
	var got := fx.step(delta, player, floor_y)
	if got > 0:
		_collect(got)
	_cleanup()
	_update_waves(delta)
	_update_gate(delta)
	_update_camera(delta)
	if player.dead and player.death_t > 2.2 and not death_reported:
		death_reported = true
		player_died.emit()
	if cleared and not done and index != RoomData.BOSS_ROOM and player.position.x > width - 90.0 and gate_open > 0.8:
		done = true
		exited.emit()


func _cleanup() -> void:
	var keep: Array[Enemy] = []
	for e in enemies:
		if e.dead and e.death_t > 0.95:
			e.removed = true
			e.queue_free()
		else:
			keep.append(e)
	enemies = keep
	var kp: Array[Projectile] = []
	for p in projectiles:
		if p.dead:
			p.queue_free()
		else:
			kp.append(p)
	projectiles = kp


# ---------------------------------------------------------------------------
# Körper auseinanderschieben
# ---------------------------------------------------------------------------
func _push_bodies() -> void:
	for e in enemies:
		if e.dead or e.spawn_t > 0.0:
			continue
		if not player.dead and not player.ghost:
			_separate(player, e)
	for i in enemies.size():
		var a := enemies[i]
		if a.dead:
			continue
		for j in range(i + 1, enemies.size()):
			var b := enemies[j]
			if b.dead:
				continue
			var ra := a.body_rect()
			var rb := b.body_rect()
			if ra.intersects(rb):
				var ov := minf(ra.end.x, rb.end.x) - maxf(ra.position.x, rb.position.x)
				var d := signf(a.position.x - b.position.x)
				if d == 0.0:
					d = 1.0 if i % 2 == 0 else -1.0
				a.position.x += d * ov * 0.25
				b.position.x -= d * ov * 0.25
				a.resolve_solids_x()
				b.resolve_solids_x()


## Spieler gegen Gegner. Ist der Spieler über dem Gegner (Sprung), wird nicht
## geschoben – so kann man über Bakterien hinwegspringen.
func _separate(a: Actor, e: Actor) -> void:
	var ra := a.body_rect()
	var rb := e.body_rect()
	if not ra.intersects(rb):
		return
	var v_overlap := minf(ra.end.y, rb.end.y) - maxf(ra.position.y, rb.position.y)
	if v_overlap < 18.0:
		return
	var ov := minf(ra.end.x, rb.end.x) - maxf(ra.position.x, rb.position.x)
	var dir := signf(a.position.x - e.position.x)
	if dir == 0.0:
		dir = float(a.facing)
	var total := a.heavy + e.heavy
	var pa := ov * e.heavy / total
	a.position.x += dir * pa
	a.resolve_solids_x()
	e.position.x -= dir * (ov - pa)
	e.resolve_solids_x()
	ra = a.body_rect()
	rb = e.body_rect()
	if ra.intersects(rb):  # Spieler an der Wand: Gegner weicht
		var rest := minf(ra.end.x, rb.end.x) - maxf(ra.position.x, rb.position.x)
		e.position.x -= dir * rest
		e.resolve_solids_x()


# ---------------------------------------------------------------------------
# Trefferauflösung
# ---------------------------------------------------------------------------
func _resolve_combat() -> void:
	var hbs: Array[Hitbox] = []
	var h := player.active_hitbox()
	if h != null:
		hbs.append(h)
	for e in enemies:
		h = e.active_hitbox()
		if h != null:
			hbs.append(h)
	for p in projectiles:
		h = p.current_hitbox()
		if h != null:
			hbs.append(h)
	for hb in hbs:
		var targets: Array[Actor] = []
		if hb.team == 0:
			for e in enemies:
				targets.append(e)
		else:
			targets.append(player)
		for t in targets:
			if t.dead or hb.has_hit(t):
				continue
			if t is Enemy and (t as Enemy).spawn_t > 0.0:
				continue
			if not hb.rect.intersects(t.hurtbox()):
				continue
			hb.mark_hit(t)
			if hb.attack.tag == "radial":
				var d := signf(t.position.x - player.position.x)
				hb.knockback.x = absf(hb.attack.knockback.x) * (d if d != 0.0 else 1.0)
			var res := t.receive_hit(hb)
			_on_hit(hb, t, res)
			if hb.source is Projectile:
				var pr := hb.source as Projectile
				if pr.dead or (pr.team != hb.team):
					break


func _on_hit(hb: Hitbox, target: Actor, res: String) -> void:
	var pos := hb.rect.intersection(target.hurtbox()).get_center()
	if pos == Vector2.ZERO:
		pos = target.center()
	var proj: Projectile = hb.source as Projectile if hb.source is Projectile else null
	match res:
		"hit", "killed":
			hitstop(hb.attack.hitstop * (1.8 if res == "killed" else 1.0))
			Audio.play(hb.attack.hit_sfx)
			if target == player:
				fx.burst(pos, Color(0.95, 0.95, 1.0), 14, 280.0, 3.5)
				shake(8.0)
				stats["hits_taken"] += 1
				var key := "%s/%s" % [hb.enemy_kind, hb.attack.id]
				stats["taken_by"][key] = int(stats["taken_by"].get(key, 0)) + 1
				last_hit_by = str(Enemy.NAMES.get(hb.enemy_kind, ""))
			else:
				var en := target as Enemy
				fx.burst(pos, en.main_color, 12, 300.0, 4.0)
				fx.burst(pos, Color(0.9, 1.0, 0.6), 4, 160.0, 2.0)
				shake(3.0 if hb.attack.hitstop < 0.07 else 6.0)
				if hb.source == player:
					player.atp = minf(player.max_atp, player.atp + 6.0)
			if proj != null and not proj.piercing:
				proj.dead = true
		"blocked":
			fx.burst(pos, player.color, 8, 220.0, 3.0)
			fx.ring(pos, 34.0, player.color, 0.22, 4.0)
			hitstop(0.045)
			shake(2.5)
			stats["blocks"] += 1
			if proj != null:
				proj.dead = true
		"guardbreak":
			shake(7.0)
			hitstop(0.08)
			fx.text(player.position + Vector2(0, -120), "Deckung gebrochen!", Color(1.0, 0.6, 0.3), 20)
			if proj != null:
				proj.dead = true
		"parried":
			fx.ring(pos, 70.0, Color(1, 0.95, 0.7), 0.35, 7.0)
			fx.burst(pos, Gfx.GOLD, 18, 420.0, 3.5)
			fx.text(player.position + Vector2(0, -124), "Parade!", Gfx.GOLD, 26)
			hitstop(0.13)
			shake(5.0)
			stats["parries"] += 1
			if proj != null:
				proj.reflect(_reflect_target(proj))
			elif hb.source is Enemy:
				(hb.source as Enemy).get_parried()
			if run and run.stacks("granules") > 0:
				_granule_blast()
		"dodged":
			if target == player:
				stats["dodges"] += 1
				fx.ring(player.center(), 40.0, Color(player.color.r, player.color.g, player.color.b, 0.6), 0.25, 3.0)


func on_damage_dealt(target: Actor, _hb: Hitbox, dmg: float) -> void:
	if not Settings.damage_numbers:
		return
	var c := Color(1.0, 0.35, 0.3) if target == player else Color(1.0, 0.95, 0.8)
	if _hb.crit:
		c = Gfx.GOLD
	fx.text(target.position + Vector2(0, -target.body_size.y - 20.0), str(int(round(dmg))), c, 24 if not _hb.crit else 32)


## Mutation „Granula-Entladung“: Explosion um die Zelle nach einer Parade.
## Nächster lebender Gegner in Flugrichtung zurück (für reflektierte Geschosse).
func _reflect_target(proj: Projectile):
	var dir := -signf(proj.vel.x)
	var best = null
	var best_d := 900.0
	for e in enemies:
		if e.dead:
			continue
		var dx: float = e.position.x - proj.position.x
		if signf(dx) == dir and absf(dx) < best_d:
			best_d = absf(dx)
			best = e.hurtbox().get_center()
	return best


func _granule_blast() -> void:
	var a := Attack.make({"id": "granule", "damage": 24.0 * player.dmg_mul, "knockback": Vector2(400, -200), "poise": 60.0,
		"hit_sfx": "hit", "tag": "radial", "hitstop": 0.04})
	var hb := Hitbox.new(player, a, 0)
	hb.damage = a.damage
	hb.rect = Rect2(player.center() - Vector2(130, 110), Vector2(260, 200))
	hb.source_pos = player.position
	fx.ring(player.center(), 130.0, player.color, 0.4, 8.0)
	Audio.play("pulse", -4.0)
	for e in enemies.duplicate():
		if not e.dead and hb.rect.intersects(e.hurtbox()):
			hb.knockback = Vector2(400.0 * signf(e.position.x - player.position.x), -200.0)
			_on_hit(hb, e, e.receive_hit(hb))


func _collect(n: int) -> void:
	run.biomass += n
	player.heal(4.0 * n * player.orb_heal_mul)
	player.atp = minf(player.max_atp, player.atp + 7.0 * n)
	Audio.play("pickup", -6.0)


# ---------------------------------------------------------------------------
# Gegner, Wellen, Schleuse
# ---------------------------------------------------------------------------
func _spawn_wave(i: int) -> void:
	wave = i
	var waves: Array = def["waves"]
	for entry in waves[i]:
		var x := float(entry[1])
		if i > 0 and absf(x - player.position.x) < 280.0:
			x = player.position.x + (320.0 if player.position.x < width * 0.5 else -320.0)
		spawn_enemy(str(entry[0]), x, entry.size() > 2, i > 0)
	if i > 0:
		message.emit("Welle %d von %d" % [i + 1, waves.size()], Color(1.0, 0.7, 0.6))
		Audio.play("warning", -10.0)


func spawn_enemy(p_kind: String, x: float, elite := false, emerge := true) -> Enemy:
	var e := Enemy.create(p_kind)
	e.room = self
	e.setup(index, run, elite)
	e.position = Vector2(clampf(x, 120.0, width - 160.0), floor_y)
	e.facing = -1
	e.on_floor = true
	if emerge:
		e.spawn_t = 0.6
		e.invuln = 0.6
		e.awake = true
		fx.burst(e.center(), Color(0.6, 0.15, 0.2), 20, 260.0, 5.0)
		fx.ring(e.position + Vector2(0, -10), 70.0, Color(0.9, 0.3, 0.3), 0.5, 5.0)
	actors_layer.add_child(e)
	e.reset_physics_interpolation()
	enemies.append(e)
	if p_kind == "boss":
		boss = e
	return e


func alive_enemies() -> int:
	var n := 0
	for e in enemies:
		if not e.dead:
			n += 1
	return n


func on_enemy_killed(e: Enemy) -> void:
	run.add_kill(e.kind)
	fx.spawn_orbs(e.center(), e.biomass)
	fx.burst(e.center(), e.main_color, 26, 360.0, 5.0)
	var lvl_before := Evolution.memory_level(int(run.memory.get(e.kind, 0)) - 1)
	var lvl_after := run.memory_level(e.kind)
	if lvl_after > lvl_before:
		message.emit("Immungedächtnis: %s Stufe %d" % [e.display_name, lvl_after], Color(0.6, 0.9, 1.0))
	if e == boss:
		for m in enemies:
			if m != e and not m.dead:
				m.die()
		fx.burst(e.center(), Color(0.7, 1.0, 0.3), 80, 620.0, 7.0)
		fx.ring(e.center(), 400.0, Color(1, 1, 1), 1.2, 14.0)
		shake(20.0)
		hitstop(0.4)
		boss_defeated.emit()


func on_boss_awake(b: Enemy) -> void:
	boss_awake.emit(b)


func _update_waves(delta: float) -> void:
	if cleared or player.dead:
		return
	if alive_enemies() > 0:
		wave_delay = 0.0
		return
	var waves: Array = def["waves"]
	if wave + 1 < waves.size():
		wave_delay += delta
		if wave_delay > 1.1:
			wave_delay = 0.0
			_spawn_wave(wave + 1)
	elif index != RoomData.BOSS_ROOM:
		cleared = true
		solids.erase(gate_rect)
		Audio.play("gate")
		message.emit("Die Membranschleuse öffnet sich", Color(0.6, 1.0, 0.7))


func _update_gate(delta: float) -> void:
	if cleared:
		gate_open = minf(1.0, gate_open + delta * 0.8)
	terrain.gate_open = gate_open


# ---------------------------------------------------------------------------
# Kamera
# ---------------------------------------------------------------------------
func shake(amount: float) -> void:
	shake_amt = maxf(shake_amt, amount)


func hitstop(t: float) -> void:
	hitstop_t = maxf(hitstop_t, t)


func _update_camera(delta: float) -> void:
	var target_x := player.position.x + float(player.facing) * 90.0
	cam_x = lerpf(cam_x, target_x, 1.0 - exp(-delta * 4.0))
	var view := get_viewport_rect().size
	var cy := minf(floor_y - 260.0, floor_y + 100.0 - view.y * 0.5)
	camera.position = Vector2(cam_x, cy)
	shake_amt = maxf(0.0, shake_amt - delta * 30.0)
	if Settings.screen_shake and shake_amt > 0.0:
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amt
	else:
		camera.offset = Vector2.ZERO
	var center := camera.get_screen_center_position()
	bg.follow(center - view * 0.5, view)


func left_limit() -> float:
	return 0.0


func right_limit() -> float:
	return width


func add_projectile(p: Projectile) -> void:
	p.room = self
	proj_layer.add_child(p)
	p.reset_physics_interpolation()
	projectiles.append(p)
