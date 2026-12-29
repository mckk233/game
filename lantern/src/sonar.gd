extends RefCounted
# 声呐画面。主动：每次脉冲扫出地形、建筑轮廓和回波，回波一律同色同形，不分敌我；被动：只显示正在动的东西和远处的响动
const D := preload("res://src/data.gd")
const Eco := preload("res://src/eco.gd")
const ECHO := Color("f4fff8")
const N := 52
const LV := [0.0, -12.0, -25.0, -40.0, -60.0] # 离船越深的地形线越暗
const SEA := Color("6fe3cf")
const AMB := Color("ffc46b")
var w
var seg := _empty()
var nseg := []
var boxes := PackedVector2Array()
var nboxes := PackedVector2Array()
var echo := []
var dots := []
var trail := {} # 怪物 id -> 最近几处位置，被动声呐画尾迹
var trail_t := 0.0
var grid := PackedFloat32Array()
var row := -1
var c0 := Vector3.ZERO
var r0 := 100.0
var at := -99.0

static func _empty() -> Array:
	var a := []
	for i in LV.size(): a.append(PackedVector2Array())
	return a
func clear() -> void:
	seg = _empty()
	boxes = PackedVector2Array()
	echo = []
	dots = []
	trail = {}
	row = -1
	at = -99.0

func ping(sim, now: float) -> void:
	w = sim.w
	c0 = sim.pos
	r0 = sim.sonar_r()
	at = now
	row = 0
	grid.resize((N + 1) * (N + 1))
	nseg = _empty()
	echo = []
	dots = []
	# 回波只有位置和大小：怪物、鱼群、队友、商船看起来都一样，要靠自己判断
	var inv: Transform3D = sim.xf().affine_inverse()
	var fake := 0
	for m in sim.mobs.values():
		if m.st == 3 or (m.t == D.WYRM and m.st == 0) or m.p.distance_to(c0) > r0 * 1.05: continue
		if m.t == D.ECHO: fake += 4
		if Eco.hull_d(inv * m.p) < 1.6 or (m.st == 2 and m.t in D.LATCH): continue # 贴在船壳上的和船身是同一个回波
		echo.append([m.p, Eco.rad(m)])
	for c in sim.crew.values():
		if c.out and Eco.hull_d(inv * c.p) > 1.6 and c.p.distance_to(c0) < r0: echo.append([c.p, 1.0])
	if sim.trader_t > 0.0 and sim.trader.distance_to(c0) < r0: echo.append([sim.trader, 7.0])
	for i in mini(fake, 8): # 回声母造出的假回波
		var fp := Vector2.from_angle(randf() * TAU) * randf_range(0.25, 0.95) * r0
		echo.append([c0 + Vector3(fp.x, 0, fp.y), randf_range(1.0, 7.0)])
	for i in w.nodes_near(c0, r0):
		if not sim.gone(i) and w.nodes[i].k in ["ore", "salv", "crate"]: dots.append([w.np(i), w.nodes[i].k])
	nboxes = PackedVector2Array()
	for q in w.poi:
		if Vector2(q.p.x - c0.x, q.p.z - c0.z).length() > r0 + q.r: continue
		if q.k == "beacon":
			for k in 12: for e in 2: nboxes.append(Vector2(q.p.x, q.p.z) + Vector2.from_angle((k + e) * TAU / 12) * 4.5)
		for b in q.box:
			if b.g: continue
			var ax := []
			for v in [b.xf.basis.x * b.h.x, b.xf.basis.y * b.h.y, b.xf.basis.z * b.h.z]: ax.append(Vector2(v.x, v.z))
			ax.sort_custom(func(x, y): return x.length_squared() > y.length_squared())
			if ax[0].length() < 0.9: continue
			var o := Vector2(b.xf.origin.x, b.xf.origin.z)
			var cs := [o + ax[0] + ax[1], o + ax[0] - ax[1], o - ax[0] - ax[1], o - ax[0] + ax[1]]
			for k in 4:
				nboxes.append(cs[k])
				nboxes.append(cs[(k + 1) % 4])

# 数值大于 0 表示这里挡住船
func _f(x: float, z: float) -> float:
	var v: float = w.h(x, z) - (c0.y - 1.9)
	var l: Vector2 = w.lid(x, z)
	if l.x < 1e5: v = maxf(v, minf(c0.y + 4.6 - l.x, l.y - c0.y + 1.9))
	return v
# 分几帧算完，避免手机卡顿
func step() -> void:
	if row < 0: return
	var st := r0 * 2.0 / N
	for k in 4:
		for i in N + 1: grid[row * (N + 1) + i] = _f(c0.x - r0 + i * st, c0.z - r0 + row * st)
		if row > 0:
			for i in N:
				var ctr := Vector2((i + 0.5) * st - r0, (row - 0.5) * st - r0)
				if ctr.length() > r0 - st * 0.5: continue
				var o := (row - 1) * (N + 1) + i
				var v := [grid[o], grid[o + 1], grid[o + N + 2], grid[o + N + 1]]
				var p := [Vector2(i, row - 1), Vector2(i + 1, row - 1), Vector2(i + 1, row), Vector2(i, row)]
				var lo: float = v.min()
				var hi: float = v.max()
				for q in LV.size():
					var L: float = LV[q]
					if lo >= L or hi < L: continue
					var x := []
					for e in 4:
						var a: float = v[e] - L
						var b: float = v[(e + 1) % 4] - L
						if (a < 0.0) != (b < 0.0): x.append(Vector2(c0.x - r0, c0.z - r0) + p[e].lerp(p[(e + 1) % 4], a / (a - b)) * st)
					for e in x.size(): nseg[q].append(x[e])
		row += 1
		if row > N:
			row = -1
			seg = nseg
			boxes = nboxes
			return

func _at(p: Vector3, pos: Vector3, yaw: float) -> Vector2: return Vector2(p.x - pos.x, p.z - pos.z).rotated(yaw)
# 回波：一团不规则亮斑，只看得出大小
func _blip(ci: CanvasItem, c: Vector2, k: float, R: float, pos: Vector3, yaw: float, p: Vector3, r: float, al: float) -> void:
	var v := _at(p, pos, yaw) * k
	if v.length() > R - 4.0: return
	var s := clampf(r * k * 1.2, 4.5, 26.0)
	var a := PackedVector2Array()
	for i in 9: a.append(c + v + Vector2.from_angle(i * TAU / 9) * s * (1.0 + 0.22 * sin(i * 2.6 + p.x)))
	ci.draw_colored_polygon(a, Color(ECHO, 0.55 * al))
	ci.draw_circle(c + v, s * 0.45, Color(ECHO, 0.9 * al))
# 会动的东西能被听到多远：巨型的老远就能听见
static func loud(t: int) -> float: return 3.0 if t in D.BIG or t in D.BOSSES else 1.5
func hear(sim, now: float) -> void:
	if now - trail_t < 0.35 and now >= trail_t: return
	if now - trail_t > 1.5: trail = {} # 有一阵没看屏幕，旧尾迹作废
	trail_t = now
	for id in trail.keys(): if not sim.mobs.has(id): trail.erase(id)
	for id in sim.mobs:
		if not trail.has(id): trail[id] = []
		trail[id].append(sim.mobs[id].p)
		if trail[id].size() > 7: trail[id].pop_front()
# 被动声呐此刻听得到的东西：[id, 位置, 半径, 距离, 是否巨型]
func heard(sim, pos: Vector3) -> Array:
	var a := []
	var rg: float = sim.sonar_r() * (1.0 - minf(0.45, absf(sim.speed) / 18.0)) # 自己开得越快，听得越近
	for id in sim.mobs:
		var m: Dictionary = sim.mobs[id]
		if m.st == 3 or not m.get("mv", false): continue
		var d := Vector2(m.p.x - pos.x, m.p.z - pos.z).length()
		if d < rg * loud(m.t): a.append([id, m.p, Eco.rad(m), d, loud(m.t) > 2.0])
	return a

func draw(ci: CanvasItem, c: Vector2, R: float, sim, pos: Vector3, yaw: float, now: float, goals: Array, font: Font, big: bool) -> void:
	var act: bool = sim.sonar == 1
	hear(sim, now)
	var k: float = R / sim.sonar_r()
	ci.draw_circle(c, R, Color(0.01, 0.05, 0.06, 0.94))
	for q in [0.33, 0.66, 1.0]: ci.draw_arc(c, R * q, 0, TAU, 48, Color(SEA, 0.22), 1, true)
	if sim.storm > 0.0:
		for i in 90: ci.draw_circle(c + Vector2.from_angle(randf() * TAU) * randf() * R, 2, Color(SEA, 0.6))
	elif act:
		var age := now - at
		var al := clampf(1.25 - age / 9.0, 0.25, 1.0)
		var m := Transform2D(Vector2(cos(yaw), sin(yaw)) * k, Vector2(-sin(yaw), cos(yaw)) * k, Vector2.ZERO)
		m.origin = c - m.basis_xform(Vector2(pos.x, pos.z))
		ci.draw_set_transform_matrix(m)
		for q in LV.size():
			if seg[q].size() > 1: ci.draw_multiline(seg[q], Color(SEA, [1.0, 0.8, 0.62, 0.46, 0.34][q] * al), [3.6, 2.6, 2.1, 1.8, 1.6][q] / k)
		if boxes.size() > 1: ci.draw_multiline(boxes, Color(AMB, 0.9 * al), 2.0 / k)
		ci.draw_set_transform(Vector2.ZERO)
		for q in dots:
			var v := Vector2(q[0].x - pos.x, q[0].z - pos.z).rotated(yaw) * k
			if v.length() < R - 5: ci.draw_arc(c + v, 3.0 if q[1] == "ore" else 4.5, 0, TAU, 4 if q[1] != "salv" else 10, Color(Color("d6b0ff") if q[1] == "ore" else AMB, al), 1.5)
		for e in echo: _blip(ci, c, k, R, pos, yaw, e[0], e[1], al)
		if age < 1.3: ci.draw_arc(c, R * age / 1.3, 0, TAU, 60, Color(SEA, 0.9 * (1.3 - age)), 3, true)
	else:
		for i in 3: ci.draw_arc(c, R * fmod(now * 0.12 + i / 3.0, 1.0), 0, TAU, 48, Color(AMB, 0.07), 1.5, true)
		for h in heard(sim, pos):
			var v := _at(h[1], pos, yaw) * k
			var ph := fmod(now * 0.9 + h[0] * 0.37, 1.0)
			if v.length() < R - 5.0:
				var tr: Array = trail.get(h[0], [])
				var pts := PackedVector2Array()
				for q in tr: pts.append(c + (_at(q, pos, yaw) * k).limit_length(R - 3))
				pts.append(c + v)
				if pts.size() > 1: ci.draw_polyline(pts, Color(AMB, 0.55), 2.0, true) # 尾迹
				var s := maxf(h[2] * k, 3.5)
				ci.draw_circle(c + v, s * 0.7, Color(AMB, 0.95))
				ci.draw_arc(c + v, s + ph * 14.0, 0, TAU, 20, Color(AMB, 0.8 * (1.0 - ph)), 1.8, true)
			else: # 圈外的响动：圈边亮弧指出方向，巨型的又宽又亮
				var a := v.angle()
				var wd := 0.24 if h[4] else 0.09
				ci.draw_arc(c, R - 4.0, a - wd, a + wd, 12, Color(AMB, (0.95 if h[4] else 0.55) * (1.0 - 0.6 * ph)), 6.0 if h[4] else 3.0, true)
	for s in sim.crew:
		if sim.crew[s].out and not act: # 主动声呐里队友也只是普通回波
			var v := (Vector2(sim.crew[s].p.x - pos.x, sim.crew[s].p.z - pos.z).rotated(yaw) * k).limit_length(R - 5)
			ci.draw_circle(c + v, 4, [Color("ffb347"), Color("5fe0c0"), Color("ff7a90")][s])
	# 自己的船
	var hull := PackedVector2Array()
	for q in [[0, -12], [2.6, -9.5], [3.2, 6], [1.2, 13], [-1.2, 13], [-3.2, 6], [-2.6, -9.5], [0, -12]]: hull.append(c + Vector2(q[0], q[1]) * maxf(k, 0.7))
	ci.draw_polyline(hull, Color.WHITE, 1.8, true)
	# 目标方位：贴在圈边
	for g in goals:
		var v := Vector2(g[0].x - pos.x, g[0].z - pos.z).rotated(yaw)
		var d := v.length()
		var e := (v * k).limit_length(R - 2)
		var n := v.normalized()
		var tip := c + e
		ci.draw_colored_polygon(PackedVector2Array([tip, tip - n * 11 + n.orthogonal() * 6, tip - n * 11 - n.orthogonal() * 6]), g[2])
		if big: ci.draw_string(font, tip - n * 30 + Vector2(-50, 5), "%s %d米" % [(g[1] as String).left(8), int(d)], HORIZONTAL_ALIGNMENT_CENTER, 100, 13, g[2])
