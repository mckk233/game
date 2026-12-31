class_name Mover
extends RefCounted
## 连续走位：每一步都只允许进入规则核心认可的相邻格，因此实时操作不会绕过谜题

const R := 0.36
const SPEED := 4.4

var p := Vector3.ZERO
var vy := 0.0
var cell := 0
var crossed: Array[int] = [] ## 本帧依次跨入的格子
var bump := "" ## 本帧被什么挡住（用于提示）
var fly_t := -1.0
var fly_a := Vector3.ZERO
var fly_b := Vector3.ZERO
var speed_now := 0.0

func warp(w: World, c: int) -> void:
	cell = c
	fly_t = -1.0
	vy = 0.0
	p = w.pos(c, w.surf_y(c))

func fly(w: World, c: int) -> void:
	cell = c
	fly_a = p
	fly_b = w.pos(c, w.surf_y(c))
	fly_t = 0.0

func flying() -> bool:
	return fly_t >= 0.0

func enter_ok(core: PuzzleCore, c: int, holding: bool) -> bool:
	if c < 0:
		return false
	var ce := core.lv.cells[c]
	if ce.kind != LevelData.Kind.FLOOR or not core.gate_ok(c):
		return false
	if ce.veil and holding:
		bump = "veil"
		return false
	if core.surf(c) > core.surf(cell) + 1:
		bump = "high"
		return false
	return true

func step(w: World, wish: Vector2, holding: bool, dt: float) -> void:
	crossed.clear()
	bump = ""
	if fly_t >= 0.0:
		var dur := 0.45 + fly_a.distance_to(fly_b) * 0.045
		fly_t += dt / dur
		if fly_t >= 1.0:
			fly_t = -1.0
			p = fly_b
		else:
			p = World.arc(fly_a, fly_b, fly_t)
		return
	var core := w.core
	var gy := w.surf_y(cell)
	var lag := gy - p.y
	var sp := SPEED * (0.35 if lag > 0.35 else 1.0)
	var v := wish.limit_length(1.0) * sp
	speed_now = v.length()
	# 分两小步以免高速穿角
	for _i in 2:
		_axis(w, core, 0, v.x * dt * 0.5, holding)
		_axis(w, core, 2, v.y * dt * 0.5, holding)
	_unstick(w, core, holding, dt)
	if v.length() < 0.1 and core.boxes(cell) > 0:
		# 站在箱子上时不要悬在边缘外
		var o := p - w.pos(cell)
		p.x -= clampf(o.x - clampf(o.x, -0.55, 0.55), -dt * 2, dt * 2)
		p.z -= clampf(o.z - clampf(o.z, -0.55, 0.55), -dt * 2, dt * 2)
	gy = w.surf_y(cell)
	if p.y < gy:
		p.y = minf(gy, p.y + maxf(5.5, (gy - p.y) * 9.0) * dt)
		vy = 0.0
	elif p.y > gy + 0.001:
		vy -= 22.0 * dt
		p.y = maxf(gy, p.y + vy * dt)
		if p.y == gy:
			vy = 0.0

func _axis(w: World, core: PuzzleCore, ax: int, d: float, holding: bool) -> void:
	if absf(d) < 1e-6:
		return
	var s := signf(d)
	var q := p
	q[ax] += d
	var oth := 2 - ax
	var lim := INF
	for side in [-1.0, 0.0, 1.0]:
		var e := q
		e[ax] += s * R
		e[oth] += side * R * 0.92
		var c := w.cell_at(e)
		if c == cell:
			continue
		# 侧向已经贴着的格子不参与本轴判定
		var b := p
		b[oth] += side * R * 0.92
		if side != 0.0 and w.cell_at(b) == c:
			continue
		var ok := false
		if side == 0.0 or w.cell_at(b) == cell:
			ok = enter_ok(core, c, holding)
		else:
			ok = c >= 0 and _diag_ok(core, c, holding)
		if not ok:
			var cx := roundi(p[ax] / World.T) * World.T
			lim = minf(lim, (cx + s * (World.T * 0.5 - R)) * s)
	if q[ax] * s > lim:
		q[ax] = maxf(lim, p[ax] * s) * s
	var nc := w.cell_at(q)
	if nc != cell:
		if nc < 0 or not enter_ok(core, nc, holding):
			return
		cell = nc
		crossed.append(nc)
	p = q

func _diag_ok(core: PuzzleCore, c: int, holding: bool) -> bool:
	var ce := core.lv.cells[c]
	return ce.kind == LevelData.Kind.FLOOR and core.gate_ok(c) and not (ce.veil and holding) and core.surf(c) <= core.surf(cell) + 1

## 门在身边关上、箱子放到脚边时，把身体轻轻推回本格
func _unstick(w: World, core: PuzzleCore, holding: bool, dt: float) -> void:
	var o := p - w.pos(cell)
	var m := World.T * 0.5 - R
	var b := bump
	for ax in [0, 2]:
		if absf(o[ax]) > m:
			var e := Vector3.ZERO
			e[ax] = signf(o[ax]) * World.T
			var c := w.cell_at(w.pos(cell) + e)
			if c < 0 or not _diag_ok(core, c, holding):
				p[ax] -= signf(o[ax]) * minf(absf(o[ax]) - m, dt * 3.0)
	bump = b
