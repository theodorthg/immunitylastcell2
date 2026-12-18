extends Node
## Autoload "Audio": Soundeffekte (Pool von Playern) und Musik mit Überblendung.
##
## Alle Klänge werden offline von tools/gen_audio.py synthetisiert (keine fremden
## Samples, keine Lizenzfragen) und liegen in assets/audio/.

const SFX := [
	"swing", "swing2", "hit", "hit_heavy", "block", "parry", "dodge", "jump", "land",
	"hurt", "player_death", "enemy_death", "spit", "slam", "pulse", "antibody", "pickup",
	"gate", "ui_move", "ui_select", "ui_back", "boss_roar", "evolve", "heal", "charge",
	"whip", "lunge", "warning", "victory",
]
const MUSIC := ["menu", "level", "boss"]
const POOL := 14

var _sfx := {}
var _music := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_music := ""
var _last_play := {}
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in SFX:
		var path := "res://assets/audio/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_sfx[n] = load(path)
	for n in MUSIC:
		var path := "res://assets/audio/music/%s.ogg" % n
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			_music[n] = s
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for m in [_music_a, _music_b]:
		m.bus = "Music"
		add_child(m)


## Spielt einen Effekt. pitch_var streut die Tonhöhe leicht, damit Wiederholungen
## nicht mechanisch klingen. Derselbe Effekt höchstens alle 40 ms.
func play(sfx_name: String, volume_db := 0.0, pitch_var := 0.08) -> void:
	if not _sfx.has(sfx_name):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sfx_name, -1000)) < 40:
		return
	_last_play[sfx_name] = now
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _sfx[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func play_music(music_name: String, fade := 1.2) -> void:
	if music_name == _current_music or not _music.has(music_name):
		return
	_current_music = music_name
	var old: AudioStreamPlayer = null
	if _music_a.playing:
		old = _music_a
	elif _music_b.playing:
		old = _music_b
	var nxt := _music_b if old == _music_a else _music_a
	nxt.stream = _music[music_name]
	nxt.volume_db = -40.0
	nxt.play()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var tw := create_tween().set_parallel(true)
	_tween = tw
	tw.tween_property(nxt, "volume_db", 0.0, fade)
	if old != null:
		tw.tween_property(old, "volume_db", -40.0, fade)
		tw.chain().tween_callback(old.stop)


func stop_music(fade := 1.0) -> void:
	_current_music = ""
	for m in [_music_a, _music_b]:
		if m.playing:
			var tw := create_tween()
			tw.tween_property(m, "volume_db", -40.0, fade)
			tw.tween_callback(m.stop)
