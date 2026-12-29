extends RefCounted
# 海沟地形：由种子生成，三台手机结果一致
const BEACON_Z := [-260.0, -540.0, -820.0]
const GATE_Z := -980.0
const SALVAGE_N := 22
var n := FastNoiseLite.new()
var p1 := 0.0
var p2 := 0.0
var pillars := {}
var beacons: Array[Vector3] = []
var salvage: Array[Vector3] = []
var gate := Vector3.ZERO

func _init(sd: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	n.seed = sd
	n.frequency = 0.03
	n.fractal_octaves = 3
	p1 = r.randf() * TAU
	p2 = r.randf() * TAU
	var z := -70.0
	while z > -960.0:
		var near := false
		for b in BEACON_Z:
			if absf(z - b) < 40.0: near = true
		if not near:
			var x := cx(z) + r.randf_range(-20, 20)
			var k := int(floor(z / 40.0))
			if not pillars.has(k): pillars[k] = []
			pillars[k].append([x, z, r.randf_range(4, 7), r.randf_range(18, 38)])
		z -= r.randf_range(45, 80)
	for bz in BEACON_Z:
		var bx := cx(bz) + r.randf_range(-12, 12)
		beacons.append(Vector3(bx, h(bx, bz), bz))
	for i in SALVAGE_N:
		var sz := -40.0 - i * 41.0 + r.randf_range(-12, 12)
		var sx := cx(sz) + r.randf_range(-20, 20)
		salvage.append(Vector3(sx, h(sx, sz) + r.randf_range(4, 10), sz))
	gate = Vector3(cx(GATE_Z), base(GATE_Z) + 24.0, GATE_Z)

func cx(z: float) -> float:
	return 30.0 * (sin(z * 0.008 + p1) - sin(p1)) + 12.0 * (sin(z * 0.021 + p2) - sin(p2))

func base(z: float) -> float:
	return -36.0 + 0.11 * z

func h(x: float, z: float) -> float:
	var d := absf(x - cx(z)) - (34.0 + 7.0 * sin(z * 0.013))
	var y := base(z) + n.get_noise_2d(x, z) * 9.0
	if d > 0.0:
		y += minf(pow(d, 1.25) * 1.7, 105.0) + n.get_noise_2d(x * 2.0, z * 2.0) * minf(d, 12.0)
	var k := int(floor(z / 40.0))
	for kk in [k - 1, k, k + 1]:
		if pillars.has(kk):
			for p in pillars[kk]:
				var q := Vector2(x - p[0], z - p[1]).length()
				if q < p[2] * 2.0:
					y += p[3] * smoothstep(p[2] * 2.0, p[2] * 0.7, q)
	return y

func normal(x: float, z: float) -> Vector3:
	return Vector3(h(x - 2, z) - h(x + 2, z), 4.0, h(x, z - 2) - h(x, z + 2)).normalized()
