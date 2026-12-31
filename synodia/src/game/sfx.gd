class_name Sfx
extends Node
## 程序合成的音效；日后可换成录音素材

const RATE := 22050
static var _bank := {}
var _pool: Array[AudioStreamPlayer] = []
var _i := 0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _bank.is_empty():
		_make()
	for k in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8
		add_child(p)
		_pool.append(p)
	var w := AudioStreamPlayer.new()
	w.stream = _bank["wind"]
	w.volume_db = -24
	w.autoplay = true
	add_child(w)

func play(n: String) -> void:
	if _pool.is_empty() or not _bank.has(n):
		return
	_i = (_i + 1) % _pool.size()
	_pool[_i].stream = _bank[n]
	_pool[_i].pitch_scale = randf_range(0.97, 1.03)
	_pool[_i].play()

static func _wav(dur: float, f: Callable, loop := false) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n:
		b.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w

static func _bell(t: float, f: float, d: float) -> float:
	return (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.01 * t) * exp(-t * 3) + 0.25 * sin(TAU * f * 3.98 * t) * exp(-t * 7)) * exp(-t * d) * minf(1.0, t * 300) * 0.4

static func _make() -> void:
	var lp := [0.0]
	var nz := func(k: float) -> float:
		lp[0] = lerpf(lp[0], randf_range(-1, 1), k)
		return lp[0]
	_bank["tick"] = _wav(0.08, func(t): return sin(TAU * 1400 * t) * exp(-t * 60) * 0.4)
	_bank["pick"] = _wav(0.22, func(t): return (nz.call(0.4) * 0.5 + sin(TAU * (180 + 500 * t) * t)) * exp(-t * 16) * 0.5)
	_bank["place"] = _wav(0.28, func(t): return (nz.call(0.25) + sin(TAU * (120 - 160 * t) * t)) * exp(-t * 18) * 0.7)
	_bank["step"] = _wav(0.12, func(t): return nz.call(0.2) * exp(-t * 40))
	_bank["open"] = _wav(0.9, func(t): return (_bell(t, 392, 4) + _bell(maxf(0, t - 0.09), 587, 4)) * 0.7 + nz.call(0.06) * exp(-t * 4) * 0.5)
	_bank["close"] = _wav(0.8, func(t): return (_bell(t, 330, 5) + _bell(maxf(0, t - 0.09), 220, 4)) * 0.7 + nz.call(0.06) * exp(-t * 4) * 0.5)
	_bank["swap"] = _wav(0.7, func(t): return sin(TAU * (300 + 900 * t * t) * t) * sin(PI * t / 0.7) * 0.35 + _bell(maxf(0, t - 0.35), 880, 8) * 0.4)
	_bank["launch"] = _wav(0.8, func(t): return nz.call(0.12 + 0.3 * t) * sin(PI * t / 0.8) * 1.4)
	_bank["gaze"] = _wav(1.1, func(t): return (sin(TAU * 74 * t) + sin(TAU * 78.5 * t) + 0.6 * signf(sin(TAU * 37 * t))) * exp(-t * 2.4) * 0.35)
	_bank["ping"] = _wav(0.6, func(t): return _bell(t, 1046, 7) * 0.8)
	_bank["win"] = _wav(4.0, func(t):
		var s := 0.0
		var k := 0
		for f in [261.6, 392.0, 523.3, 659.3, 784.0, 1046.5]:
			s += _bell(maxf(0.0, t - k * 0.16), f, 1.3) * (1.0 if t >= k * 0.16 else 0.0)
			k += 1
		return s * 0.4)
	var a := [0.0, 0.0]
	_bank["wind"] = _wav(6.0, func(t):
		a[0] = lerpf(a[0], randf_range(-1, 1), 0.02 + 0.012 * sin(TAU * t / 6.0))
		a[1] = lerpf(a[1], a[0], 0.2)
		return a[1] * 2.2 * (0.7 + 0.3 * sin(TAU * t / 3.0)) * minf(1.0, minf(t, 6.0 - t) * 4.0), true)
