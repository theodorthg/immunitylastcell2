extends Node
## Kampf- und Trefferzonen-Tests (headless, deterministisch, ohne Echtzeit):
##   Godot --headless --path . --script res://tests/runner.gd -- res://tests/combat_test.gd
##
## Geprüft wird für JEDEN Angriff jeder Bakterienart:
##   * trifft ungeschützt (Hitbox erreicht den Spieler)          -> Schaden > 0
##   * Blocken von vorn bei blockbaren Angriffen                  -> 0 Schaden
##   * Blocken mit leerer Ausdauer (Deckung bricht)               -> 0 Schaden
##   * Parade im richtigen Moment                                 -> 0 Schaden, Gegner taumelt
##   * Ausweichrolle durch den Angriff (I-Frames)                 -> 0 Schaden
## Außerdem: über Gegner springen, durch Gegner rollen, Reichweite der eigenen
## Klinge, Puls, Antikörper, Schockwelle überspringen, Mutationen, Speichern.
## Exit-Code 0 = alle Prüfungen bestanden.

const DT := 1.0 / 60.0

var fails := 0
var passes := 0


func _ready() -> void:
	_run.call_deferred()


func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  ok    ", msg)
	else:
		fails += 1
		printerr("  FEHLER ", msg)


func make_room(index := 0) -> Room:
	var run := RunState.create("Test", 0, 1)
	var p := Player.new()
	p.apply_run(run)
	p.reset_for_room()
	p.ctrl.human = false
	var r := Room.new()
	get_tree().root.add_child(r)
	r.build(index, run, p)
	for e in r.enemies:
		e.queue_free()
	r.enemies.clear()
	r.boss = null
	r.cleared = true
	return r


func free_room(r: Room) -> void:
	r.queue_free()


func steps(r: Room, n: int, each := Callable()) -> void:
	for i in n:
		if each.is_valid():
			each.call()
		r.step(DT)


## Platziert Gegner und Spieler so, dass der Angriff `a` den Spieler mittig trifft.
func setup_duel(r: Room, kind: String, a_id: String) -> Enemy:
	var p := r.player
	p.position = Vector2(600, r.floor_y)
	p.facing = 1
	var e := r.spawn_enemy(kind, 900, false, false)
	e.awake = true
	e.cd = 999.0
	var a := _attack(e, a_id)
	var dist := 90.0
	if a.damage > 0.0:
		dist = clampf(a.box.get_center().x, 40.0, 400.0)
	elif a.tag == "spit":
		dist = 300.0
	elif a.tag == "spikes":
		dist = 200.0
	if a.lunge > 0.0:
		dist = clampf(a.box.end.x + a.lunge * (a.startup * (1.0 - a.lunge_from) + 0.03), 60.0, 380.0)
	e.position = Vector2(p.position.x + dist, r.floor_y)
	e.facing = -1
	return e


func _attack(e: Enemy, id: String) -> Attack:
	for a in e.attacks:
		if a.id == id:
			return a
	return null


## Führt den Angriff aus. mode: "none", "block", "lowstam", "parry", "dodge".
## Gibt [Schaden, Ergebnisse] zurück.
func duel(kind: String, a_id: String, mode: String) -> Array:
	var r := make_room(RoomData.BOSS_ROOM if kind == "boss" else 4)
	var p := r.player
	var e := setup_duel(r, kind, a_id)
	var a := _attack(e, a_id)
	var hp0 := p.hp
	var results := {}
	var c := p.ctrl
	c.reset()
	var block_from := 0
	if mode == "block" or mode == "lowstam":
		c.block_held = true
		steps(r, 20)  # Block steht schon länger (keine Parade)
	e.start_attack(a, e.dmg_mul)
	var total := int((a.total() + 2.2) / DT)
	var parry_at := int((a.startup - 0.06) / DT)
	var dodge_at := int((a.startup - 0.12) / DT)
	for i in total:
		e.cd = 999.0
		c.clear_edges()
		if mode == "lowstam":
			p.stamina = 1.0
		elif mode == "block":
			p.stamina = p.max_stamina
		if mode == "parry":
			p.stamina = p.max_stamina
			if a.tag == "spit" or a.tag == "rain":
				# Geschosse: Block erst kurz vor dem Einschlag heben
				var near := false
				for pr in r.projectiles:
					if pr.team == 1 and pr.is_active() and absf(pr.position.x - p.position.x) < 70.0 and pr.position.y > p.position.y - 200.0:
						near = true
				if near and not c.block_held:
					c.block_held = true
			else:
				c.block_held = i >= parry_at
		if mode == "dodge" and a.tag == "rain":
			# Regen: reaktiv vor dem fallenden Tropfen wegrollen
			for pr in r.projectiles:
				if pr.kind == "rain" and pr.t >= pr.delay and absf(pr.position.x - p.position.x) < 70.0 and pr.position.y > p.position.y - 260.0 and p.state == "free":
					c.dodge_pressed = true
					c.move = -1.0 if pr.position.x > p.position.x else 1.0
		elif mode == "dodge" and i == dodge_at:
			c.dodge_pressed = true
			c.move = 1.0
		if mode == "dodge" and i > dodge_at and a.tag != "rain":
			c.move = 0.0
			# Schockwellen nach dem Stampfer: darüber springen
			for pr in r.projectiles:
				if pr.kind == "shockwave" and absf(pr.position.x - p.position.x) < 110.0 and p.on_floor and (p.state == "free" or p.state == "dodge"):
					c.jump_pressed = true
					c.jump_held = true
		if mode == "none" and p.mercy > 0.0:
			break
		r.step(DT)
		if p.last_hit_result != "":
			results[p.last_hit_result] = true
			p.last_hit_result = ""
	var dmg := hp0 - p.hp
	var staggered := e.stagger > 0.0 or results.has("parried")
	free_room(r)
	return [dmg, results, staggered]


func _run() -> void:
	print("Autoloads: ", get_tree().root.get_node_or_null("Settings") != null, get_tree().root.get_node_or_null("Audio") != null)
	print("== Kampftests ==")
	seed(42)
	var kinds := ["coccus", "bacillus", "spirillum", "flagellate", "brute", "boss"]
	for kind in kinds:
		var probe := Enemy.create(kind)
		for a in probe.attacks:
			if a.tag == "summon":
				continue
			var name := "%s/%s" % [kind, a.id]
			var hit := duel(kind, a.id, "none")
			check(float(hit[0]) > 0.0, "%s trifft ungeschützt (Schaden %.1f)" % [name, hit[0]])
			if a.blockable:
				var blk := duel(kind, a.id, "block")
				check(is_zero_approx(blk[0]) and (blk[1] as Dictionary).has("blocked"), "%s wird geblockt: 0 Schaden %s" % [name, (blk[1] as Dictionary).keys()])
				var low := duel(kind, a.id, "lowstam")
				check(is_zero_approx(low[0]), "%s bei leerer Ausdauer: Deckung bricht, trotzdem 0 Schaden %s" % [name, (low[1] as Dictionary).keys()])
				if a.parryable:
					var par := duel(kind, a.id, "parry")
					check(is_zero_approx(par[0]) and (par[1] as Dictionary).has("parried"), "%s wird pariert %s" % [name, (par[1] as Dictionary).keys()])
			else:
				var ub := duel(kind, a.id, "block")
				check(float(ub[0]) > 0.0, "%s ist NICHT blockbar (rot) – Block schützt nicht" % name)
			var dg := duel(kind, a.id, "dodge")
			check(is_zero_approx(dg[0]), "%s: Ausweichrolle verhindert Schaden %s" % [name, (dg[1] as Dictionary).keys()])
		probe.free()

	print("== Bewegung ==")
	_test_jump_over("coccus")
	_test_jump_over("bacillus")
	_test_jump_over("brute")
	_test_roll_through("coccus")
	_test_roll_through("brute")
	_test_blocked_without_jump()
	_test_block_from_behind()
	_test_shockwave_jump()

	print("== Spielerangriffe ==")
	_test_player_reach()
	_test_combo()
	_test_pulse()
	_test_antibody()
	_test_parry_riposte()
	_test_heal()

	print("== Systeme ==")
	_test_mutations()
	_test_memory()
	_test_save_roundtrip()
	_test_scores()

	print("")
	print("Ergebnis: %d bestanden, %d fehlgeschlagen" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------------------
func _dormant(r: Room, kind: String, x: float) -> Enemy:
	var e := r.spawn_enemy(kind, x, false, false)
	e.awake = false
	e.aggro_range = 0.0
	e.cd = 999.0
	return e


func _test_jump_over(kind: String) -> void:
	var r := make_room(4)
	var p := r.player
	p.position = Vector2(400, r.floor_y)
	var e := _dormant(r, kind, 400 + 30 + e_half(kind) + 60)
	var c := p.ctrl
	var hp0 := p.hp
	for i in 90:
		c.clear_edges()
		c.move = 1.0
		c.jump_held = true
		if i == 2:
			c.jump_pressed = true
		r.step(DT)
	check(p.position.x > e.position.x + 30.0 and is_equal_approx(p.hp, hp0), "Sprung über %s (Spieler x=%.0f, Gegner x=%.0f)" % [kind, p.position.x, e.position.x])
	free_room(r)


func e_half(kind: String) -> float:
	var e := Enemy.create(kind)
	var h := e.body_size.x * 0.5
	e.free()
	return h


func _test_roll_through(kind: String) -> void:
	var r := make_room(4)
	var p := r.player
	p.position = Vector2(500, r.floor_y)
	var e := _dormant(r, kind, 500 + 17 + e_half(kind) + 4)
	var c := p.ctrl
	for i in 50:
		c.clear_edges()
		c.move = 1.0 if i < 1 else 0.0
		if i == 1:
			c.dodge_pressed = true
			c.move = 1.0
		r.step(DT)
	check(p.position.x > e.position.x, "Ausweichrolle durch %s hindurch (Spieler x=%.0f, Gegner x=%.0f)" % [kind, p.position.x, e.position.x])
	free_room(r)


func _test_blocked_without_jump() -> void:
	var r := make_room(4)
	var p := r.player
	p.position = Vector2(400, r.floor_y)
	var e := _dormant(r, "coccus", 520)
	for i in 90:
		p.ctrl.move = 1.0
		r.step(DT)
	check(p.position.x < e.position.x, "Ohne Sprung kommt man nicht durch den Gegner (x=%.0f < %.0f)" % [p.position.x, e.position.x])
	free_room(r)


func _test_block_from_behind() -> void:
	var r := make_room(4)
	var p := r.player
	var e := setup_duel(r, "coccus", "club")
	p.facing = -1   # schaut weg
	p.ctrl.block_held = true
	steps(r, 20, func() -> void: p.facing = -1)
	var hp0 := p.hp
	e.start_attack(_attack(e, "club"), e.dmg_mul)
	steps(r, 60, func() -> void:
		e.cd = 999.0
		if p.state == "free":
			p.facing = -1)
	check(p.hp < hp0, "Block schützt nur von vorn: Treffer von hinten verursacht Schaden")
	free_room(r)


func _test_shockwave_jump() -> void:
	var r := make_room(4)
	var p := r.player
	p.position = Vector2(600, r.floor_y)
	var pr := Projectile.new()
	pr.setup_shockwave(Vector2(900, r.floor_y), -1, 16.0, "brute")
	r.add_projectile(pr)
	var hp0 := p.hp
	var c := p.ctrl
	for i in 90:
		c.clear_edges()
		c.jump_held = true
		if i == int((300.0 - 60.0) / 430.0 / DT):
			c.jump_pressed = true
		r.step(DT)
	check(is_equal_approx(p.hp, hp0), "Schockwelle des Kolosses kann übersprungen werden")
	free_room(r)


func _test_player_reach() -> void:
	for d in [50.0, 90.0, 120.0]:
		var r := make_room(4)
		var p := r.player
		p.position = Vector2(500, r.floor_y)
		var e := _dormant(r, "coccus", 500 + d)
		var hp0 := e.hp
		steps(r, 3)
		p.ctrl.attack_pressed = true
		steps(r, 40)
		check(e.hp < hp0, "Klinge trifft Gegner in %d px Abstand" % int(d))
		free_room(r)
	var r2 := make_room(4)
	r2.player.position = Vector2(500, r2.floor_y)
	var far := _dormant(r2, "coccus", 700)
	var h2 := far.hp
	steps(r2, 3)
	r2.player.ctrl.attack_pressed = true
	steps(r2, 40)
	check(is_equal_approx(far.hp, h2), "Klinge trifft NICHT in 200 px Abstand (keine Phantomtreffer)")
	free_room(r2)


func _test_combo() -> void:
	var r := make_room(4)
	var p := r.player
	p.position = Vector2(500, r.floor_y)
	var e := _dormant(r, "brute", 590)
	e.max_hp = 9999.0
	e.hp = 9999.0
	var seen := {}
	for i in 90:
		p.ctrl.clear_edges()
		if i % 9 == 0:
			p.ctrl.attack_pressed = true
		r.step(DT)
		if p.cur_attack != null:
			seen[p.cur_attack.id] = true
	check(seen.has("slash1") and seen.has("slash2") and seen.has("thrust"), "Dreier-Kombo läuft durch %s" % [seen.keys()])
	free_room(r)


func _test_pulse() -> void:
	var r := make_room(4)
	var p := r.player
	p.position = Vector2(600, r.floor_y)
	var a := _dormant(r, "coccus", 480)
	var b := _dormant(r, "coccus", 720)
	p.atp = 100.0
	p.ctrl.skill1_pressed = true
	steps(r, 40)
	check(a.hp < a.max_hp and b.hp < b.max_hp and p.atp < 100.0, "Zytokin-Puls trifft Gegner auf beiden Seiten und kostet ATP")
	free_room(r)


func _test_antibody() -> void:
	var r := make_room(4)
	var p := r.player
	p.position = Vector2(300, r.floor_y)
	var e := _dormant(r, "bacillus", 700)
	p.atp = 100.0
	p.ctrl.skill2_pressed = true
	steps(r, 60)
	check(e.hp < e.max_hp, "Antikörper-Wurf trifft Gegner in 400 px Entfernung")
	free_room(r)


func _test_parry_riposte() -> void:
	var res := duel("coccus", "club", "parry")
	check(bool(res[2]), "Parade bringt den Gegner ins Taumeln")
	# reflektierte Toxinblase trifft den Speier
	var r := make_room(4)
	var p := r.player
	var e := setup_duel(r, "flagellate", "spit")
	var hp0 := e.hp
	e.start_attack(_attack(e, "spit"), e.dmg_mul)
	var reflected := false
	var raised := false
	for i in 200:
		e.cd = 999.0
		for pr in r.projectiles:
			if pr.team == 1 and not raised and absf(pr.position.x - p.position.x) < 70.0:
				p.ctrl.block_held = true
				raised = true
			if pr.reflected:
				reflected = true
		r.step(DT)
	check(reflected and e.hp < hp0, "Parierte Toxinblase fliegt zurück und trifft den Geißel-Speier")
	free_room(r)


func _test_heal() -> void:
	var r := make_room(4)
	var p := r.player
	p.hp = 30.0
	var ch := p.heal_charges
	steps(r, 3)
	p.ctrl.heal_pressed = true
	steps(r, 60)
	check(p.hp > 60.0 and p.heal_charges == ch - 1, "Zellreparatur heilt 40 %% und verbraucht eine Ladung (LP %.0f)" % p.hp)
	free_room(r)


func _test_mutations() -> void:
	var run := RunState.create("M", 0, 1)
	run.add_mutation("membrane")
	run.add_mutation("lysosome")
	run.add_mutation("flagellum")
	run.add_mutation("pseudopod")
	var p := Player.new()
	p.apply_run(run)
	check(is_equal_approx(p.max_hp, 125.0) and p.dmg_mul > 1.1 and p.double_jump and p.reach_mul > 1.1, "Mutationen verändern die Werte der Zelle")
	p.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var stacks := {}
	for i in 30:
		var ch := Evolution.roll_choices(stacks, 3, rng)
		if ch.is_empty():
			break
		var uniq := {}
		for id in ch:
			uniq[id] = true
		if uniq.size() != ch.size():
			check(false, "Mutationsauswahl ohne Doppelte")
		stacks[ch[0]] = int(stacks.get(ch[0], 0)) + 1
	var over := false
	for id in stacks:
		if int(stacks[id]) > int(Evolution.MUTATIONS[id]["max"]):
			over = true
	check(not over, "Mutationen überschreiten nie ihre Maximalstufe")
	# Doppelsprung
	var r := make_room(4)
	r.player.free()
	var p2 := Player.new()
	var run2 := RunState.create("J", 0, 1)
	run2.add_mutation("flagellum")
	p2.apply_run(run2)
	p2.reset_for_room()
	p2.ctrl.human = false
	free_room(r)
	var r2 := Room.new()
	get_tree().root.add_child(r2)
	r2.build(0, run2, p2)
	for e in r2.enemies:
		e.queue_free()
	r2.enemies.clear()
	r2.cleared = true
	p2.ctrl.jump_held = true
	p2.ctrl.jump_pressed = true
	steps(r2, 1)
	steps(r2, 20)
	var y1 := p2.position.y
	p2.ctrl.jump_pressed = true
	steps(r2, 12)
	check(p2.position.y < y1 - 40.0, "Geißel-Mutation erlaubt Doppelsprung")
	free_room(r2)


func _test_memory() -> void:
	var run := RunState.create("G", 0, 1)
	for i in 9:
		run.add_kill("coccus")
	check(run.memory_level("coccus") == 3, "Immungedächtnis: 9 Kokken = Stufe 3")
	var r := make_room(4)
	r.run.memory["coccus"] = 9
	var e := _dormant(r, "coccus", 560)
	r.player.position = Vector2(500, r.floor_y)
	var hp0 := e.hp
	r.player.ctrl.attack_pressed = true
	steps(r, 30)
	var dmg := hp0 - e.hp
	check(dmg > 14.0 * 1.2, "Immungedächtnis erhöht den Schaden gegen bekannte Arten (%.1f)" % dmg)
	free_room(r)


func _test_save_roundtrip() -> void:
	var run := RunState.create("Speicher", 3, 2)
	run.room_index = 6
	run.time = 1234.5
	run.deaths = 4
	run.add_mutation("burst")
	run.add_kill("brute")
	var d := RunState.from_dict(run.to_dict())
	check(d.room_index == 6 and d.deaths == 4 and d.stacks("burst") == 1 and int(d.memory["brute"]) == 1 and d.difficulty == 2 and is_equal_approx(d.time, 1234.5),
		"Spielstand übersteht Speichern/Laden")


func _test_scores() -> void:
	var saved: Array = SaveData.scores.duplicate()
	SaveData.scores = []
	var r1: int = SaveData.add_score({"name": "B", "time": 900.0, "deaths": 1, "difficulty": 1})
	var r2: int = SaveData.add_score({"name": "A", "time": 600.0, "deaths": 0, "difficulty": 1})
	check(r1 == 1 and r2 == 1 and SaveData.scores[0]["name"] == "A", "Bestenliste sortiert nach Spielzeit")
	for i in 12:
		SaveData.add_score({"name": "X%d" % i, "time": 2000.0 + i, "deaths": 0, "difficulty": 1})
	check(SaveData.scores.size() == 10, "Bestenliste behält die besten zehn")
	SaveData.scores = saved
	SaveData._write("scores", "list", saved)
