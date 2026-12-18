class_name PerfOverlay
extends CanvasLayer
## Bildraten-Anzeige (Einstellung „Bildrate anzeigen“) und Messmodus.
## Im Browser schreibt `index.html?perf` jede Sekunde Messwerte in die
## Konsole (FPS, mittlere/maximale Frame-Zeit, Draw-Calls) – so lässt sich die
## Leistung im Browser ohne Entwicklerwerkzeuge in Godot prüfen.

var label: Label
var log_console := false
var acc := 0.0
var frames := 0
var worst := 0.0
var last_us := 0
var text := ""
var start_room := -1     ## Messmodus: `?perf&room=9` startet direkt in Raum 9
## Messmodus: `&off=bg,actors,hud,fx,terrain` schaltet Zeichenbereiche ab, um
## ihren Anteil an der Frame-Zeit zu bestimmen (nur zur Analyse).
static var off := {}


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = Label.new()
	label.position = Vector2(8, 4)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		log_console = q is String and (q as String).contains("perf")
		if log_console and (q as String).contains("off="):
			for k in (q as String).get_slice("off=", 1).get_slice("&", 0).split(","):
				off[k] = true
		if log_console and (q as String).contains("room="):
			start_room = clampi(int((q as String).get_slice("room=", 1).get_slice("&", 0)) - 1, -1, RoomData.BOSS_ROOM)  # room=0: Titelbild
	last_us = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - last_us) / 1000.0
	last_us = now
	acc += ms
	frames += 1
	worst = maxf(worst, ms)
	if acc >= 1000.0:
		var fps := frames * 1000.0 / acc
		text = "FPS %d  ·  %.1f ms  (max %.1f)  ·  Draw-Calls %d  ·  Skript %.1f ms + Physik %.1f ms" % [roundi(fps), acc / frames, worst,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]
		if log_console:
			var extra := ""
			var g = get_parent().get("game")
			if g is Game and (g as Game).player:
				var pl := (g as Game).player
				extra = "  ·  Spieler x=%d Zustand=%s Drücke=%d" % [int(pl.position.x), pl.state, pl.ctrl.presses_taken]
			print("[perf] ", text, extra)
		acc = 0.0
		frames = 0
		worst = 0.0
	label.visible = Settings.show_fps or log_console
	if label.visible:
		label.text = text
