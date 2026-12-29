extends Node
# 全部音效由代码合成
const R := 22050
var snd := {}
var pool: Array[AudioStreamPlayer] = []
var hum := AudioStreamPlayer.new()
var leak := AudioStreamPlayer.new()
var alarm := AudioStreamPlayer.new()
func _gen(sec: float, f: Callable, loop := false) -> AudioStreamWAV:
	var n := int(sec * R)
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n: b.encode_s16(i * 2, int(clampf(f.call(float(i) / R), -1, 1) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = R
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w
func _ready() -> void:
	var nz := func() -> float: return randf() * 2 - 1
	snd.shot = _gen(0.35, func(t): return (sin(TAU * (700 * t - 700 * t * t)) * 0.4 + nz.call() * 0.35) * exp(-t * 14))
	snd.hit = _gen(0.9, func(t): return (sin(TAU * 55 * t) * 0.7 + sin(TAU * 143 * t) * 0.3 + nz.call() * 0.4 * exp(-t * 18)) * exp(-t * 5))
	snd.click = _gen(0.06, func(t): return sin(TAU * 900 * t) * exp(-t * 70) * 0.5)
	snd.door = _gen(0.5, func(t): return (sin(TAU * 90 * t) * 0.4 + nz.call() * 0.12) * sin(PI * t / 0.5))
	snd.craft = _gen(0.4, func(t): return sin(TAU * (520 if t < 0.15 else 780) * t) * 0.35 * exp(-fmod(t, 0.15) * 12))
	snd.lit = _gen(1.8, func(t): return (sin(TAU * 392 * t) + sin(TAU * 494 * t) * float(t > 0.2) + sin(TAU * 587 * t) * float(t > 0.4)) * 0.22 * exp(-t * 1.6))
	snd.roar = _gen(1.1, func(t): return (sin(TAU * 70 * t + 6 * sin(TAU * 11 * t)) * 0.55 + nz.call() * 0.08) * sin(PI * t / 1.1))
	snd.kill = _gen(0.6, func(t): return (sin(TAU * (260 - 300 * t) * t) * 0.4 + nz.call() * 0.2) * exp(-t * 6))
	snd.fix = _gen(0.12, func(t): return nz.call() * 0.18 * exp(-t * 20))
	snd.boom = _gen(1.0, func(t): return (sin(TAU * (80 - 45 * t) * t) * 0.6 + nz.call() * 0.5 * exp(-t * 7)) * exp(-t * 4))
	snd.coin = _gen(0.3, func(t): return sin(TAU * (880 if t < 0.09 else 1320) * t) * 0.25 * exp(-t * 9))
	snd.level = _gen(0.9, func(t): return sin(TAU * [523, 659, 784, 1046][mini(3, int(t / 0.14))] * t) * 0.25 * exp(-maxf(0, t - 0.4) * 5))
	snd.spit = _gen(0.4, func(t): return (nz.call() * 0.25 + sin(TAU * (300 - 400 * t) * t) * 0.3) * exp(-t * 8))
	snd.ping = _gen(0.8, func(t): return sin(TAU * 1180 * t) * 0.22 * exp(-t * 5))
	hum.stream = _gen(2.0, func(t): return sin(TAU * 48 * t) * 0.3 + sin(TAU * 96 * t) * 0.12 + sin(TAU * 73 * t) * 0.1 * sin(TAU * 0.5 * t), true)
	leak.stream = _gen(1.0, func(_t): return nz.call() * 0.16, true)
	alarm.stream = _gen(1.2, func(t): return sin(TAU * (430 if t < 0.6 else 330) * t) * 0.14, true)
	for p in [hum, leak, alarm]: add_child(p)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
func play(n: String, db := 0.0, pitch := 1.0) -> void:
	if not snd.has(n): return
	for p in pool:
		if not p.playing:
			p.stream = snd[n]
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return
func loop(p: AudioStreamPlayer, on: bool, db := 0.0, pitch := 1.0) -> void:
	if on != p.playing: p.playing = on
	p.volume_db = db
	p.pitch_scale = maxf(0.1, pitch)
