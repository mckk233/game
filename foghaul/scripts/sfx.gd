extends Node
var _c := {}
var _p2: Array[AudioStreamPlayer] = []
var _p3: Array[AudioStreamPlayer3D] = []
var _i := 0
var _j := 0
var _mus: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _cur := ""
var _acur := ""
var _last := {}
func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_p2.append(p)
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 5.0
		p.max_distance = 45.0
		p.attenuation_filter_cutoff_hz = 6000
		p.panning_strength = 1.3
		add_child(p)
		_p3.append(p)
	_mus = AudioStreamPlayer.new()
	add_child(_mus)
	_amb = AudioStreamPlayer.new()
	_amb.volume_db = -8
	add_child(_amb)
func st(n: String) -> AudioStream:
	if not _c.has(n):
		var o := "res://assets/sfx/%s.ogg" % n
		if ResourceLoader.exists(o):
			_c[n] = load(o)
			_c[n].loop = true
		else:
			_c[n] = load("res://assets/sfx/%s.wav" % n)
	return _c[n]
func ui(n: String, v := 0.0, pitch := 1.0) -> void:
	var p := _p2[_i]
	_i = (_i + 1) % _p2.size()
	p.stream = st(n)
	p.volume_db = v
	p.pitch_scale = pitch
	p.play()
func at(n: String, pos: Vector3, v := 0.0, pitch := 0.0) -> void:
	var t := Time.get_ticks_msec()
	if t - _last.get(n, -999) < 45:
		return
	_last[n] = t
	var p := _p3[_j]
	_j = (_j + 1) % _p3.size()
	p.stream = st(n)
	p.global_position = pos
	p.volume_db = v
	p.pitch_scale = pitch if pitch > 0 else randf_range(.92, 1.08)
	p.play()
func music(n: String) -> void:
	if n == _cur:
		return
	_cur = n
	var tw := create_tween()
	tw.tween_property(_mus, "volume_db", -50.0, .8)
	tw.tween_callback(func():
		_mus.stop()
		if n != "": _mus.stream = st(n); _mus.volume_db = linear_to_db(maxf(.001, Store.s.mus)) - 5; _mus.play())
func amb(n: String) -> void:
	if n == _acur:
		return
	_acur = n
	_amb.stop()
	if n != "":
		_amb.stream = st(n)
		_amb.play()
