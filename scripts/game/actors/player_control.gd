class_name PlayerControl
extends RefCounted
## Eingabequelle des Spielers. Entkoppelt die Spielfigur von der Hardware:
## `human = true` liest die InputMap (Tastatur, Gamepad, Touch-Overlay; Maus wird
## von game.gd als Aktion eingespeist), `human = false` wird von Tests und dem
## Autopiloten (Video-Aufnahme, Tests) direkt gesetzt.

var human := true
var move := 0.0
var down := false
var jump_held := false
var block_held := false
var attack_held := false
# einmalige Auslöser (pro Physik-Frame)
var jump_pressed := false
var attack_pressed := false
var dodge_pressed := false
var skill1_pressed := false
var skill2_pressed := false
var heal_pressed := false

## Ereignis-Puffer gegen verschluckte Tastendrücke: Jeder Druck wird beim
## Eintreffen des InputEvents vermerkt (feed) und beim nächsten Physik-Schritt
## der Figur verbraucht (poll) – auch wenn dazwischen ein Treffer-Stopp lag
## oder die Taste kürzer als ein Frame gedrückt war.
const EDGE_ACTIONS := ["jump", "attack", "dodge", "skill1", "skill2", "heal"]
const LATCH_MAX_MS := 300   ## ältere, nie verbrauchte Drücke verfallen
var latched := {}           ## Aktion -> Zeitpunkt (ms) des Drucks
var presses_taken := 0      ## Zähler verbrauchter Drücke (für den Eingabetest)
var axis_down := {}         ## Analog-Trigger: nur der Übergang zählt als Druck


## Von game.gd für jedes Eingabeereignis während des Spiels aufgerufen.
func feed(event: InputEvent) -> void:
	if not human or event.is_echo():
		return
	var analog := event is InputEventJoypadMotion
	for a in EDGE_ACTIONS:
		if not event.is_action(a):
			continue
		if analog:
			# Trigger senden viele Bewegungsereignisse – nur das Überschreiten
			# der Schwelle ist ein Druck.
			var now := event.is_action_pressed(a)
			if now and not axis_down.get(a, false):
				latched[a] = Time.get_ticks_msec()
			axis_down[a] = now
		elif event.is_action_pressed(a):
			latched[a] = Time.get_ticks_msec()


## Verbraucht einen gepufferten Druck. Bewusst NICHT zusätzlich mit
## Input.is_action_just_pressed verknüpft: das meldete denselben Druck im
## Test teils in zwei Frames (Doppelauslösung).
func _take(action: String) -> bool:
	var hit := false
	if latched.has(action):
		hit = Time.get_ticks_msec() - int(latched[action]) <= LATCH_MAX_MS
		latched.erase(action)
	if hit:
		presses_taken += 1
	return hit


func poll() -> void:
	if not human:
		return
	move = Input.get_axis("move_left", "move_right")
	if absf(move) < 0.25:
		move = 0.0
	down = Input.is_action_pressed("move_down")
	jump_held = Input.is_action_pressed("jump")
	block_held = Input.is_action_pressed("block")
	attack_held = Input.is_action_pressed("attack")
	jump_pressed = _take("jump")
	attack_pressed = _take("attack")
	dodge_pressed = _take("dodge")
	skill1_pressed = _take("skill1")
	skill2_pressed = _take("skill2")
	heal_pressed = _take("heal")
	# Ein Sprung, der im selben Frame gedrückt und losgelassen wurde, soll
	# trotzdem ein kurzer Sprung sein (kein Abbruch im ersten Frame).
	if jump_pressed:
		jump_held = true


func clear_edges() -> void:
	jump_pressed = false
	attack_pressed = false
	dodge_pressed = false
	skill1_pressed = false
	skill2_pressed = false
	heal_pressed = false


func reset() -> void:
	clear_edges()
	latched.clear()
	axis_down.clear()
	move = 0.0
	down = false
	jump_held = false
	block_held = false
	attack_held = false
