extends Node
## 音效 (autoload "Sfx")
var cache := {}
var pool: Array = []
var pool2: Array = []
var mus: AudioStreamPlayer
var muted := false
var last := {}

func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 7.0; p.max_distance = 60.0; p.attenuation_filter_db = 0.0
		add_child(p); pool.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new(); add_child(p); pool2.append(p)
	mus = AudioStreamPlayer.new(); add_child(mus)
	process_mode = Node.PROCESS_MODE_ALWAYS
	muted = DisplayServer.get_name() == "headless"

func _stream(k: String) -> AudioStream:
	if not cache.has(k):
		var f := "res://assets/sfx/%s.wav" % k
		cache[k] = load(f) if ResourceLoader.exists(f) else null
	return cache[k]

func at(k: String, pos, pitch := 1.0, db := 0.0) -> void:
	if muted or Settings.sfx <= 0.01: return
	var now := Time.get_ticks_msec()
	if now - last.get(k, 0) < 35: return
	last[k] = now
	var s := _stream(k)
	if s == null: return
	var v := linear_to_db(Settings.sfx) + db
	if pos == null:
		for p in pool2:
			if not p.playing:
				p.stream = s; p.volume_db = v; p.pitch_scale = pitch; p.play(); return
		return
	for p in pool:
		if not p.playing:
			p.stream = s; p.volume_db = v; p.pitch_scale = pitch; p.global_position = pos; p.play(); return

func ui(k := "click") -> void: at(k, null, 1.0, -4)

func music(k: String) -> void:
	if muted: return
	var s := _stream(k)
	if s == null or (mus.stream == s and mus.playing): return
	if s is AudioStreamWAV: s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate)
	mus.stream = s
	set_music_vol()
	mus.play()

func set_music_vol() -> void:
	mus.volume_db = linear_to_db(maxf(Settings.music, 0.0001)) - 6.0
