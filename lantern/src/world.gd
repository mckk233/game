extends RefCounted
# 3 公里见方的海域。种子一样，三台手机生成的地形、地点、资源就一样
const D := preload("res://src/data.gd")
const CELL := 4.0
const CN := 16
const CS := 64.0
const EDGE := 1330.0
const TOP := 10.0
var seed_v := 0
var nb := FastNoiseLite.new()
var nd := FastNoiseLite.new()
var nw := FastNoiseLite.new()
var poi: Array = []
var kinds := {}
var nodes: Array = []
var pgrid := {}
var ngrid := {}
var cache := {}
var ccol := {}

func _init(sd: int) -> void:
	seed_v = sd
	for q in [[nb, 0.011, 3, 0], [nd, 0.06, 2, 7], [nw, 0.004, 2, 13]]:
		q[0].seed = sd + q[3]
		q[0].frequency = q[1]
		q[0].fractal_octaves = q[2]
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for i in D.ST.size(): _poi(r, "st", i, D.ST[i].p, D.ST[i].n, 0.0)
	for k in ["beacon", "wreck", "fac", "mine", "cave", "fall"]:
		for i in D.POI[k].size(): _poi(r, k, i, D.POI[k][i], D.POI_N[k][i], 24.0)
	for i in poi.size(): _place(i)
	for i in poi.size(): _build(i)
	_scatter(r)

func _poi(r: RandomNumberGenerator, k: String, i: int, c: Vector2, nm: String, jit: float) -> void:
	var p := c + Vector2(r.randf_range(-jit, jit), r.randf_range(-jit, jit))
	var a := r.randf() * TAU
	if k == "st": a = [PI, 0.6, 2.2, 1.2, 3.8, 5.0][i]
	var q := {"k": k, "i": i, "n": nm, "p": Vector3(p.x, 0, p.y), "a": a, "r": {"st": 46.0, "beacon": 22.0, "wreck": 34.0, "fac": 32.0, "mine": 34.0, "cave": 78.0, "fall": 24.0}[k], "box": [], "id": poi.size()}
	if k == "cave":
		var big: bool = i in [0, 2, 4, 6, 8]
		q.w = 15.0 if big else 8.5
		q.H = 19.0 if big else 10.0
		q.L = 130.0
		q.M = 46.0 if big else 34.0
		q.amp = 7.0
		q.ph = r.randf() * TAU
		q.big = big
	if not kinds.has(k): kinds[k] = []
	kinds[k].append(poi.size())
	poi.append(q)

func _place(i: int) -> void:
	var q: Dictionary = poi[i]
	q.lv = _ground(q.p.x, q.p.z)[0]
	q.p.y = q.lv
	q.bio = biome(q.p.x, q.p.z)
	q.d = D.BIO[q.bio].d
	var R: float = q.r * 1.75
	for gx in range(floori((q.p.x - R) / 200), floori((q.p.x + R) / 200) + 1):
		for gz in range(floori((q.p.z - R) / 200), floori((q.p.z + R) / 200) + 1):
			var key := Vector2i(gx, gz)
			if not pgrid.has(key): pgrid[key] = []
			pgrid[key].append(i)

func near_poi(x: float, z: float) -> Array:
	return pgrid.get(Vector2i(floori(x / 200), floori(z / 200)), [])

func _warp(x: float, z: float) -> Vector2:
	return Vector2(x + nw.get_noise_2d(x, z) * 190.0, z + nw.get_noise_2d(z + 900.0, x - 500.0) * 190.0)

func biome(x: float, z: float) -> int:
	var q := _warp(x, z)
	var b := 0
	var m := 1e9
	for i in 8:
		var e: float = q.distance_squared_to(D.BIO[i].c)
		if e < m:
			m = e
			b = i
	return b

# 返回 [高度, 地面色]
func _ground(x: float, z: float) -> Array:
	var q := _warp(x, z)
	var ds := PackedFloat32Array()
	var m := 1e9
	for i in 8:
		var e: float = q.distance_to(D.BIO[i].c)
		ds.append(e)
		m = minf(m, e)
	var ws := 0.0
	var y := 0.0
	var a := 0.0
	var c := Vector3.ZERO
	for i in 8:
		var e := ds[i] - m
		if e > 260.0: continue
		var w := exp(-e / 55.0)
		var b: Dictionary = D.BIO[i]
		ws += w
		y += w * b.y
		a += w * b.a
		c += w * Vector3(b.f.r, b.f.g, b.f.b)
	c /= ws
	y = y / ws + nb.get_noise_2d(x, z) * a / ws * 1.6 + nd.get_noise_2d(x, z) * 3.0
	var ed := maxf(absf(x), absf(z)) - EDGE
	if ed > 0.0: y += minf(ed * 1.6, 190.0)
	return [y, Color(c.x, c.y, c.z)]

func cave_uv(q: Dictionary, x: float, z: float) -> Vector2:
	var dx: float = x - q.p.x
	var dz: float = z - q.p.z
	var s := sin(q.a)
	var c := cos(q.a)
	return Vector2(dx * c + dz * s, -dx * s + dz * c)
func cave_xz(q: Dictionary, u: float, v: float) -> Vector2:
	var s := sin(q.a)
	var c := cos(q.a)
	return Vector2(q.p.x + u * c - v * s, q.p.z + u * s + v * c)
func cave_par(q: Dictionary, u: float) -> Vector3:
	var b := exp(-u * u / 280.0)
	return Vector3(q.amp * sin(u * 0.045 + q.ph) - q.amp * sin(q.ph), q.w + 8.0 * b, q.H + 6.0 * b)
func cave_mount(q: Dictionary, u: float, v: float) -> float:
	var e: float = u * u / (q.L * q.L * 0.25) + v * v / 4200.0
	return q.M * smoothstep(1.05, 0.35, e)

func raw(x: float, z: float) -> Array:
	var g := _ground(x, z)
	var y: float = g[0]
	var col: Color = g[1]
	for i in near_poi(x, z):
		var q: Dictionary = poi[i]
		var d := Vector2(x - q.p.x, z - q.p.z).length()
		if d > q.r * 1.7: continue
		y = lerpf(q.lv + nd.get_noise_2d(x, z) * 0.8, y, smoothstep(q.r, q.r * 1.7, d))
		if q.k == "cave":
			var uv := cave_uv(q, x, z)
			var par := cave_par(q, uv.x)
			var m := y + cave_mount(q, uv.x, uv.y)
			var e := absf(uv.y - par.x)
			var fl := lerpf(y, minf(y, q.lv + nd.get_noise_2d(x * 1.5, z * 1.5) * 1.2), smoothstep(q.L * 0.5 + 30.0, q.L * 0.5, absf(uv.x)))
			if e < par.y: y = fl
			elif e < par.y + 6.0: y = lerpf(fl, m, (e - par.y) / 6.0)
			else: y = m
		elif q.k == "mine" and d < q.r:
			y -= 7.0 * smoothstep(q.r, q.r * 0.45, d)
			col = col.darkened(0.25)
	return [y, col]

func chunk(key: Vector2i) -> PackedFloat32Array:
	if cache.has(key): return cache[key]
	var a := PackedFloat32Array()
	var cs := PackedColorArray()
	a.resize((CN + 1) * (CN + 1))
	cs.resize(a.size())
	var k := 0
	for j in CN + 1:
		for i in CN + 1:
			var r := raw(key.x * CS + i * CELL, key.y * CS + j * CELL)
			a[k] = r[0]
			cs[k] = r[1]
			k += 1
	cache[key] = a
	ccol[key] = cs
	return a

# 和画面三角面完全一致的高度
func h(x: float, z: float) -> float:
	var cx := floori(x / CS)
	var cz := floori(z / CS)
	var a := chunk(Vector2i(cx, cz))
	var fx := (x - cx * CS) / CELL
	var fz := (z - cz * CS) / CELL
	var i := mini(int(fx), CN - 1)
	var j := mini(int(fz), CN - 1)
	fx -= i
	fz -= j
	var o := j * (CN + 1) + i
	var A := a[o]
	var B := a[o + 1]
	var DD := a[o + CN + 1]
	var C := a[o + CN + 2]
	if fx > fz: return A + fx * (B - A) + fz * (C - B)
	return A + fz * (DD - A) + fx * (C - DD)

func normal(x: float, z: float) -> Vector3:
	return Vector3(h(x - 2, z) - h(x + 2, z), 4.0, h(x, z - 2) - h(x, z + 2)).normalized()

# 洞顶：返回 (底, 顶)，没有则 x 很大
func lid(x: float, z: float) -> Vector2:
	for i in near_poi(x, z):
		var q: Dictionary = poi[i]
		if q.k != "cave": continue
		var uv := cave_uv(q, x, z)
		if absf(uv.x) > q.L * 0.5: continue
		var par := cave_par(q, uv.x)
		if absf(uv.y - par.x) > par.y + 8.0: continue
		if cave_mount(q, uv.x, par.x) < par.z + 5.0: continue
		var b: float = q.lv + par.z
		return Vector2(b, maxf(b + 3.0, q.lv + cave_mount(q, uv.x, uv.y)))
	return Vector2(1e6, 1e6)
func in_cave(p: Vector3) -> bool:
	return p.y < lid(p.x, p.z).x and lid(p.x, p.z).x < 1e5

# 把半径 r 的球从地形、洞顶、建筑里推出来
func solve(p: Vector3, r: float) -> Vector3:
	p = push(p, r)
	var l := lid(p.x, p.z)
	if l.x < 1e5:
		if p.y > l.x - r and p.y < (l.x + l.y) * 0.5: p.y = l.x - r
		elif p.y >= (l.x + l.y) * 0.5 and p.y < l.y + r: p.y = l.y + r
	var g := h(p.x, p.z) + r
	if p.y < g:
		# 陡坡沿法线推，缓坡直接抬
		var n := normal(p.x, p.z)
		if n.y < 0.55 and g - p.y > 0.5:
			p += Vector3(n.x, 0, n.z).normalized() * minf(0.35, g - p.y)
			p.y = maxf(p.y, minf(h(p.x, p.z) + r, p.y + 0.25))
		else: p.y = g
	p.y = minf(p.y, TOP)
	return p
func push(p: Vector3, r: float) -> Vector3:
	for i in near_poi(p.x, p.z):
		var q: Dictionary = poi[i]
		if q.box.is_empty() or Vector2(p.x - q.p.x, p.z - q.p.z).length() > q.r * 1.3 + r: continue
		for b in q.box:
			if not b.s: continue
			var e: Vector3 = b.h
			var l: Vector3 = b.inv * p
			if absf(l.x) > e.x + r or absf(l.y) > e.y + r or absf(l.z) > e.z + r: continue
			var c := l.clamp(-e, e)
			var dv := l - c
			var dl := dv.length()
			if dl >= r: continue
			if dl > 0.001: l = c + dv / dl * r
			else:
				var g := e - l.abs()
				if g.x < g.y and g.x < g.z: l.x = signf(l.x) * (e.x + r)
				elif g.y < g.z: l.y = signf(l.y) * (e.y + r)
				else: l.z = signf(l.z) * (e.z + r)
			p = b.xf * l
	return p

# ---------- 建筑 ----------
func _b(q: Dictionary, x: Transform3D, size: Vector3, at: Vector3, col: Color, rot := Vector3.ZERO, solid := true, glow := false) -> void:
	var t := x * Transform3D(Basis.from_euler(rot), at)
	q.box.append({"xf": t, "inv": t.affine_inverse(), "h": size * 0.5, "c": col, "s": solid, "g": glow})
func node(k: String, it: String, n: int, p: Vector3, off: float, pi: int, fix := false, cd := 900.0) -> int:
	var i := nodes.size()
	nodes.append({"k": k, "it": it, "n": n, "p": p, "o": off, "poi": pi, "ok": fix, "cd": cd})
	var key := Vector2i(floori(p.x / 64), floori(p.z / 64))
	if not ngrid.has(key): ngrid[key] = []
	ngrid[key].append(i)
	return i
func np(i: int) -> Vector3:
	var q: Dictionary = nodes[i]
	if not q.ok:
		q.p.y = h(q.p.x, q.p.z) + q.o
		q.ok = true
	return q.p
func nodes_near(p: Vector3, r: float) -> Array:
	var a := []
	for gx in range(floori((p.x - r) / 64), floori((p.x + r) / 64) + 1):
		for gz in range(floori((p.z - r) / 64), floori((p.z + r) / 64) + 1):
			for i in ngrid.get(Vector2i(gx, gz), []):
				if np(i).distance_squared_to(p) < r * r: a.append(i)
	return a

func _ore_of(b: int, r: RandomNumberGenerator, only := false) -> String:
	var t: Dictionary = D.BIO[b].ore
	var s := 0
	for k in t:
		if only and k in ["scrap", "gel"]: continue
		s += t[k]
	var v := r.randi() % maxi(1, s)
	for k in t:
		if only and k in ["scrap", "gel"]: continue
		v -= t[k]
		if v < 0: return k
	return "copper"

func _build(i: int) -> void:
	var q: Dictionary = poi[i]
	var r := RandomNumberGenerator.new()
	r.seed = seed_v + 97 * i + 5
	var x := Transform3D(Basis(Vector3.UP, q.a), q.p)
	var steel := Color("6f7f86")
	var rust := Color("8a5a40")
	var dark := Color("30383e")
	match q.k:
		"st":
			var col: Color = D.ST[q.i].col
			for sx in [-1, 1]:
				for sz in [-1, 1]: _b(q, x, Vector3(2.2, 20, 2.2), Vector3(9 * sx, 8, 9 * sz), dark, Vector3(0.12 * sz, 0, -0.12 * sx))
			_b(q, x, Vector3(26, 2, 26), Vector3(0, 17, 0), steel)
			_b(q, x, Vector3(13, 16, 13), Vector3(0, 26, 0), steel.lightened(0.1))
			_b(q, x, Vector3(17, 2.5, 17), Vector3(0, 27, 0), col.darkened(0.45))
			_b(q, x, Vector3(8, 6, 8), Vector3(0, 37, 0), steel)
			_b(q, x, Vector3(1, 10, 1), Vector3(0, 44, 0), dark)
			_b(q, x, Vector3(2.4, 2.4, 2.4), Vector3(0, 50, 0), col, Vector3(0.6, 0.6, 0), true, true)
			for k in 4:
				var a := k * PI / 2
				_b(q, x, Vector3(9, 1.2, 0.3), Vector3(sin(a) * 6.7, 30, cos(a) * 6.7), Color("ffdf9a"), Vector3(0, a, 0), false, true)
				_b(q, x, Vector3(9, 1.2, 0.3), Vector3(sin(a) * 6.7, 22, cos(a) * 6.7), Color("ffdf9a"), Vector3(0, a, 0), false, true)
			_b(q, x, Vector3(7, 7, 9), Vector3(-15, 21, 5), rust)
			_b(q, x, Vector3(6, 5, 6), Vector3(4, 20.5, -15), steel.darkened(0.2))
			# 停靠臂沿本地 +X 伸出
			_b(q, x, Vector3(17, 3.4, 4), Vector3(15, 22, 0), steel.lightened(0.05))
			_b(q, x, Vector3(1.2, 4.6, 5.2), Vector3(23.6, 22, 0), col.darkened(0.2))
			for k in 5: _b(q, x, Vector3(0.5, 0.5, 0.5), Vector3(8 + k * 4, 24.1, 1.8), col, Vector3.ZERO, false, true)
			var dp := x * Vector3(29.4, 20.8, 0)
			# 船的右舷 (+X) 朝向站点
			q.dock = dp
			q.dyaw = q.a + PI
		"beacon": pass
		"wreck":
			var L := r.randf_range(36, 48)
			var tilt := Vector3(r.randf_range(-0.06, 0.06), 0, r.randf_range(-0.16, 0.16))
			var y := x * Transform3D(Basis.from_euler(tilt), Vector3(0, 1.0, 0))
			var c0: Color = [Color("8a5a40"), Color("5f6f6a"), Color("7a6a50"), Color("6a4f5e")][r.randi() % 4]
			_b(q, y, Vector3(10, 0.6, L), Vector3(0, 0, 0), c0.darkened(0.3))
			var seg := int(L / 6)
			for s in seg:
				var z := -L / 2 + 3 + s * (L / seg)
				var sl := L / seg
				for sx in [-1, 1]:
					if r.randf() < 0.72: _b(q, y, Vector3(0.4, 4.2, sl), Vector3(5 * sx, 2.1, z), c0.darkened(r.randf() * 0.25))
					if r.randf() < 0.6: _b(q, y, Vector3(0.4, 4.0, sl), Vector3(5.2 * sx, 6.3, z), c0.darkened(r.randf() * 0.25), Vector3(0, 0, 0.08 * sx))
					_b(q, y, Vector3(0.5, 9, 0.5), Vector3(5.3 * sx, 4.4, z - sl / 2), dark)
				if r.randf() < 0.6: _b(q, y, Vector3(10, 0.4, sl), Vector3(0, 8.6, z), c0.darkened(0.15))
				if s > 0 and s % 2 == 0:
					for sx in [-1, 1]: _b(q, y, Vector3(3.2, 8.2, 0.4), Vector3(3.4 * sx, 4.2, z - sl / 2), c0.darkened(0.35))
			_b(q, y, Vector3(8, 5, 7), Vector3(0, 11.2, L / 2 - 6), c0.lightened(0.08))
			_b(q, y, Vector3(8.2, 1.2, 0.3), Vector3(0, 12, L / 2 - 9.6), Color("4fd8c4"), Vector3.ZERO, false, true)
			_b(q, y, Vector3(1, 14, 1), Vector3(0, 14, -L / 4), dark, Vector3(0.25, 0, 0.1))
			for k in 4: node("crate", "", 0, y * Vector3(r.randf_range(-3, 3), 0.9, lerpf(-L / 2 + 5, L / 2 - 5, k / 3.0)), 0, i, true, 1500.0)
			for k in 3: node("ore", "scrap", 3, x * Vector3(r.randf_range(8, 16) * (1 if k % 2 else -1), 0, r.randf_range(-L / 2, L / 2)), 0.3, i)
			q.spot = y * Vector3(0, 1.4, L / 2 - 4)
		"fac":
			var wall := Color("8fa0a4")
			for m in 3:
				var o := Vector3((m - 1) * 15.0, 0, (m % 2) * 9.0)
				_b(q, x, Vector3(11, 0.6, 11), o + Vector3(0, 0.6, 0), dark)
				_b(q, x, Vector3(11.6, 0.8, 11.6), o + Vector3(0, 7.2, 0), wall.darkened(0.1))
				for sx in [-1, 1]:
					_b(q, x, Vector3(0.5, 6.4, 3.4), o + Vector3(5.4 * sx, 3.8, 3.8), wall)
					_b(q, x, Vector3(0.5, 6.4, 3.4), o + Vector3(5.4 * sx, 3.8, -3.8), wall)
					_b(q, x, Vector3(0.5, 2.0, 4.4), o + Vector3(5.4 * sx, 6.0, 0), wall)
				_b(q, x, Vector3(11, 6.4, 0.5), o + Vector3(0, 3.8, -5.4), wall.darkened(0.08))
				_b(q, x, Vector3(3.4, 6.4, 0.5), o + Vector3(3.8, 3.8, 5.4), wall)
				_b(q, x, Vector3(3.4, 6.4, 0.5), o + Vector3(-3.8, 3.8, 5.4), wall)
				_b(q, x, Vector3(9, 0.25, 0.2), o + Vector3(0, 6.6, -5.0), Color("6fe3cf"), Vector3.ZERO, false, true)
				node("crate", "", 0, x * (o + Vector3(r.randf_range(-3, 3), 1.3, -3.8)), 0, i, true, 1500.0)
			_b(q, x, Vector3(1, 26, 1), Vector3(-2, 14, -10), dark)
			_b(q, x, Vector3(6, 0.5, 0.5), Vector3(-2, 24, -10), dark)
			q.gen = node("gen", "", 0, x * Vector3(0, 1.9, 7.0), 0, i, true, 0.0)
			_b(q, x, Vector3(2.4, 2.2, 1.6), Vector3(0, 2.0, 8.2 - 3.2 + 0.3), rust)
			q.spot = x * Vector3(-15, 1.8, 0)
		"mine":
			for k in 3:
				var a := k * TAU / 3
				var o := Vector3(cos(a) * 19, -2, sin(a) * 19)
				for sx in [-1, 1]:
					for sz in [-1, 1]: _b(q, x, Vector3(0.6, 14, 0.6), o + Vector3(2.4 * sx, 4, 2.4 * sz), rust)
				_b(q, x, Vector3(7, 0.6, 7), o + Vector3(0, 11, 0), dark)
				_b(q, x, Vector3(1.4, 0.8, 1.4), o + Vector3(0, 11.8, 0), Color("ffcf4a"), Vector3.ZERO, false, true)
			_b(q, x, Vector3(2.4, 1, 40), Vector3(0, 8.6, 0), dark, Vector3(0, 0.5, 0))
			_b(q, x, Vector3(6, 5, 8), Vector3(23, 0.6, 14), rust.lightened(0.1))
			for k in 10:
				var a := r.randf() * TAU
				var d := r.randf_range(4, 27)
				node("ore", _ore_of(q.bio, r, true) if q.i != 0 else "copper", 4, x * Vector3(cos(a) * d, 0, sin(a) * d), 0.3, i)
			for k in 2: node("crate", "", 0, x * Vector3(-10 + k * 16, 0, 9), 0.6, i, false, 1500.0)
			q.spot = x * Vector3(0, -4, 0)
		"cave":
			for k in 9:
				var u := lerpf(-46, 46, k / 8.0)
				var par := cave_par(q, u)
				var sd := 1.0 if k % 2 else -1.0
				var c := cave_xz(q, u, par.x + sd * (par.y - 2.0))
				node("ore", _ore_of(q.bio, r, true), 4, Vector3(c.x, 0, c.y), 0.3, i)
			for k in 3:
				var u: float = [-20.0, 4.0, 24.0][k]
				var par := cave_par(q, u)
				var c := cave_xz(q, u, par.x + [4.0, -5.0, 2.0][k])
				node("crate" if k != 1 else "relic", "" if k != 1 else "relic", 1, Vector3(c.x, 0, c.y), 0.7, i, false, 1800.0)
			var cc := cave_xz(q, 0, cave_par(q, 0).x)
			q.spot = Vector3(cc.x, q.lv + 2.0, cc.y)
		"fall":
			for k in 9:
				var z := -14.0 + k * 3.4
				var s := 1.0 - absf(k - 4) * 0.12
				for sx in [-1, 1]:
					_b(q, x, Vector3(0.7, 9 * s, 0.7), Vector3(5.0 * s * sx, 3.6 * s, z), Color("d9d2bd"), Vector3(0, 0, 0.35 * sx))
				_b(q, x, Vector3(1.6, 1.4, 3), Vector3(0, 7.8 * s, z), Color("cfc7ae"))
			_b(q, x, Vector3(6, 4, 8), Vector3(0, 1.8, -21), Color("d9d2bd"))
			for k in 8: node("plant", "gel", 3, x * Vector3(r.randf_range(-8, 8), 0, r.randf_range(-14, 14)), 0.4, i, false, 600.0)
			node("crate", "", 0, x * Vector3(0, 0, 2), 0.6, i, false, 1800.0)
			q.spot = x * Vector3(0, 2, 8)

func _scatter(r: RandomNumberGenerator) -> void:
	for i in 300:
		var x := r.randf_range(-1290, 1290)
		var z := r.randf_range(-1290, 1290)
		var skip := false
		for k in near_poi(x, z):
			if Vector2(x - poi[k].p.x, z - poi[k].p.z).length() < poi[k].r * 1.2: skip = true
		if skip: continue
		var it := _ore_of(biome(x, z), r)
		if it == "gel": node("plant", "gel", 2, Vector3(x, 0, z), 0.4, -1, false, 600.0)
		else: node("ore", it, 3, Vector3(x, 0, z), 0.3, -1)
	for i in 110:
		node("salv", "scrap", 4, Vector3(r.randf_range(-1290, 1290), 0, r.randf_range(-1290, 1290)), r.randf_range(9, 20), -1, false, 700.0)
