extends Node
# 音效与音乐
const NAMES := ["tap", "jump", "land", "swim", "switch", "conj", "lift", "bow", "hook", "no", "swing", "hit", "hurt", "rush", "clang", "die", "bossdie", "poof", "down", "revive", "rescue", "coin", "heal", "secret", "key", "check", "win", "crumble", "chip", "break", "plate", "lever", "gear", "door", "bell", "chime", "fire", "burn", "jet", "slam", "boom", "drum", "snap", "splash", "roar"]
const GAIN := {"land": -9.0, "jump": -11.0, "swing": -7.0, "coin": -9.0, "tap": -8.0, "door": -7.0, "plate": -6.0, "jet": -9.0, "slam": -4.0, "crumble": -8.0, "swim": -8.0, "burn": -7.0, "fire": -7.0, "lift": -8.0, "switch": -6.0, "chip": -8.0, "bow": -5.0, "hit": -4.0}
var st := {}
var pl: Array[AudioStreamPlayer] = []
var last := {}
var mus: Array[AudioStreamPlayer] = []
var cur := 0
var now := ""
var vs := 0.8
var vm := 0.6
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES: st[n] = load("res://assets/sfx/%s.wav" % n)
	for i in 14:
		var a := AudioStreamPlayer.new()
		add_child(a)
		pl.append(a)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.volume_db = -80
		add_child(a)
		mus.append(a)
func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	if vs <= 0.01 or vol <= 0.02 or not st.has(n): return
	var t := Time.get_ticks_msec()
	if t - last.get(n, -999) < 45: return
	last[n] = t
	var best := pl[0]
	for a in pl:
		if not a.playing: best = a; break
		if a.get_playback_position() > best.get_playback_position(): best = a
	best.stream = st[n]
	best.pitch_scale = pitch * (randf_range(0.96, 1.04) if not n in ["bell", "coin", "tap", "win"] else 1.0)
	best.volume_db = linear_to_db(vs * vol) + GAIN.get(n, -3.0)
	best.play()
func music(n: String) -> void:
	if n == now: return
	now = n
	cur = 1 - cur
	var a := mus[cur]
	var s: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % n)
	s.loop = true
	a.stream = s
	a.volume_db = -60
	a.play()
func _process(dt: float) -> void:
	for i in 2:
		var a := mus[i]
		if not a.playing: continue
		var want := vm * 0.62 if i == cur else 0.0
		var l := move_toward(db_to_linear(a.volume_db), want, dt * 0.45)
		a.volume_db = linear_to_db(maxf(l, 0.0005))
		if i != cur and l <= 0.001: a.stop()
