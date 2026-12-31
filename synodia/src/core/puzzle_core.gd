class_name PuzzleCore
extends RefCounted
## 谜题规则核心：纯逻辑、确定性、不依赖场景。
## 与 tools/solver/src/core.rs 逐条对应；tests/run_tests.gd 会用求解器生成的脚本校验两边一致。
##
## 坐标：格子编号 = y * w + x。高度单位：1 = 一个箱子高。光路高度用“半单位”整数表示。

const NO := -1
const HELD := 1000 ## item_cell >= HELD 表示被 (item_cell - HELD) 号身体拿着
const BODIES := 3

var lv: LevelData
var n := 0
var body_cell: PackedInt32Array = [NO, NO, NO]
var body_hold: PackedInt32Array = [NO, NO, NO]
var body_ride: PackedInt32Array = [NO, NO, NO]
var item_cell: PackedInt32Array = []
var link_nodes: PackedInt32Array = [] ## 连接器 -> 固定光节点（位掩码）
var link_items: PackedInt32Array = [] ## 连接器 <-> 连接器/火种（位掩码）
var jam_target: PackedInt32Array = []
var ember_color: PackedInt32Array = []
var dev_on := 0 ## 装置通电位掩码
var tilt := 0 ## 每架天平 2 位：0 平衡 1 左重 2 右重
var has_eye := false
var has_light := false
var has_chronos := false
## 最近一次光路求解的结果，供渲染使用：[{a,b,za,zb,ca,cb,ta,tb}]
var beams: Array = []
var lit := 0
var item_light: PackedInt32Array = [] ## 每个连接器当前的颜色

var _paths := {}

func _init(level: LevelData) -> void:
	lv = level
	n = lv.cells.size()
	for d in lv.devs:
		if d.kind == LevelData.Dev.EYE:
			has_eye = true
	for nd in lv.nodes:
		if nd.emitter < 0:
			has_light = true
	for p in lv.plates:
		if p.chronos:
			has_chronos = true
	reset()

func reset() -> void:
	body_cell = [NO, NO, NO]
	body_hold = [NO, NO, NO]
	body_ride = [NO, NO, NO]
	for b in BODIES:
		body_cell[b] = lv.spawns[b]
	var m := lv.items.size()
	item_cell.resize(m)
	link_nodes.resize(m)
	link_items.resize(m)
	jam_target.resize(m)
	ember_color.resize(m)
	item_light.resize(m)
	for i in m:
		item_cell[i] = lv.items[i].cell
		link_nodes[i] = 0
		link_items[i] = 0
		jam_target[i] = NO
		ember_color[i] = lv.items[i].color
	for p in lv.presets:
		var i: int = p[0]
		for k in lv.nodes.size():
			if (p[1] as String).contains(lv.cells[lv.nodes[k].cell].ch):
				link_nodes[i] |= 1 << k
		for j in m:
			if j != i and (p[1] as String).contains(lv.cells[lv.items[j].cell].ch):
				link_items[i] |= 1 << j
				link_items[j] |= 1 << i
	dev_on = 0
	tilt = 0
	settle()

# ———————————————————————— 查询 ————————————————————————

func is_on(d: int) -> bool:
	return dev_on >> d & 1 == 1

func kind(i: int) -> int:
	return lv.items[i].kind

func placed(i: int) -> bool:
	return item_cell[i] < HELD

func holder(i: int) -> int:
	return item_cell[i] - HELD if item_cell[i] >= HELD else NO

func boxes(c: int) -> int:
	var k := 0
	for i in item_cell.size():
		if item_cell[i] == c and lv.items[i].kind == LevelData.Item.BOX:
			k += 1
	return k

func small_at(c: int) -> int:
	for i in item_cell.size():
		if item_cell[i] == c and lv.items[i].kind != LevelData.Item.BOX:
			return i
	return NO

func top_item(c: int) -> int:
	var s := small_at(c)
	if s != NO:
		return s
	# 两个箱子叠放时，后放的在上面；对规则而言两者等价
	for i in item_cell.size():
		if item_cell[i] == c:
			return i
	return NO

## 地面高度（不含箱子）
func ground(c: int) -> int:
	var ce := lv.cells[c]
	if ce.scale >= 0:
		var s := lv.scales[ce.scale]
		match tilt >> (2 * ce.scale) & 3:
			0: return (s.lo + s.hi) / 2
			1: return s.lo if ce.side == 0 else s.hi
			_: return s.lo if ce.side == 1 else s.hi
	return ce.h + (1 if ce.kind == LevelData.Kind.ALTAR else 0)

func surf(c: int) -> int:
	return ground(c) + boxes(c)

func gate_ok(c: int) -> bool:
	var g := lv.cells[c].gate
	return g < 0 or is_on(g)

func opaque(c: int) -> bool:
	var ce := lv.cells[c]
	return ce.kind == LevelData.Kind.WALL or (ce.gate >= 0 and lv.devs[ce.gate].kind == LevelData.Dev.DOOR and not is_on(ce.gate))

func neighbors(c: int) -> PackedInt32Array:
	var r: PackedInt32Array = []
	var x := c % lv.w
	var y := c / lv.w
	if y > 0: r.append(c - lv.w)
	if x + 1 < lv.w: r.append(c + 1)
	if y + 1 < lv.h: r.append(c + lv.w)
	if x > 0: r.append(c - 1)
	return r

func root(b: int) -> int:
	while body_ride[b] != NO:
		b = body_ride[b]
	return b

func rider_of(b: int) -> int:
	for r in BODIES:
		if body_ride[r] == b:
			return r
	return NO

## 身体脚下的高度
func height(b: int) -> int:
	return height(body_ride[b]) + 2 if body_ride[b] != NO else surf(body_cell[b])

func cell_of(b: int) -> int:
	return body_cell[root(b)]

# ———————————————————————— 光 ————————————————————————

func _path(a: int, b: int) -> Array:
	var key := a * n + b
	if _paths.has(key):
		return _paths[key]
	var w := lv.w
	var ax := a % w
	var ay := a / w
	var bx := b % w
	var by := b / w
	var dx := 2 * (bx - ax)
	var dy := 2 * (by - ay)
	var dxa := 1 if dx == 0 else absi(dx)
	var dya := 1 if dy == 0 else absi(dy)
	var d := dxa * dya
	var segs := []
	for cy in range(mini(ay, by), maxi(ay, by) + 1):
		for cx in range(mini(ax, bx), maxi(ax, bx) + 1):
			var c := cy * w + cx
			if c == a or c == b:
				continue
			var lo := 0
			var hi := d
			if dx != 0:
				var m := signi(dx) * 2 * (cx - ax)
				lo = maxi(lo, (m - 1) * dya)
				hi = mini(hi, (m + 1) * dya)
			if dy != 0:
				var m := signi(dy) * 2 * (cy - ay)
				lo = maxi(lo, (m - 1) * dxa)
				hi = mini(hi, (m + 1) * dxa)
			if lo <= hi:
				segs.append([c, lo, hi])
	var r := [d, segs]
	_paths[key] = r
	return r

## 视线：从格 a 高 za 到格 b 高 zb（半单位）
func los(a: int, za: int, b: int, zb: int) -> bool:
	if a == b:
		return true
	var p := _path(a, b)
	var d: int = p[0]
	var dz := zb - za
	for g in p[1]:
		var c: int = g[0]
		if opaque(c):
			return false
		var k := lv.cells[c].kind
		if k == LevelData.Kind.GRILLE or k == LevelData.Kind.WATER:
			continue
		var t: int = g[1] if dz >= 0 else g[2]
		if za * d + dz * t < 2 * surf(c) * d:
			return false
	return true

func item_z(i: int) -> int:
	return 2 * surf(item_cell[i]) + 3

func dev_z(d: int, c: int) -> int:
	var dv := lv.devs[d]
	match dv.kind:
		LevelData.Dev.EYE: return 2 * dv.h + 3
		LevelData.Dev.EMITTER: return lv.nodes[lv.cells[c].node].z
	return 2 * lv.cells[c].h + 3

func dev_los(a: int, za: int, d: int) -> bool:
	for c in lv.devs[d].cells:
		if los(a, za, c, dev_z(d, c)):
			return true
	return false

func _src(is_node: bool, k: int) -> int:
	if is_node:
		var e := lv.nodes[k].emitter
		return lv.nodes[k].color if e >= 0 and is_on(e) else 0
	return ember_color[k] if lv.items[k].kind == LevelData.Item.EMBER else 0

static func _less(a: Vector2i, b: Vector2i) -> bool:
	return a.x * b.y < b.x * a.y

func solve_light() -> int:
	beams = []
	item_light.fill(0)
	# 每条边: [u, 是否固定节点, v, 格a, 格b, za, zb]
	var es := []
	var m := item_cell.size()
	for i in m:
		if lv.items[i].kind != LevelData.Item.CONNECTOR or not placed(i):
			continue
		var a := item_cell[i]
		var za := item_z(i)
		for k in lv.nodes.size():
			if link_nodes[i] >> k & 1 == 1 and los(a, za, lv.nodes[k].cell, lv.nodes[k].z):
				es.append([i, true, k, a, lv.nodes[k].cell, za, lv.nodes[k].z])
		for j in m:
			if link_items[i] >> j & 1 == 1 and placed(j) and (lv.items[j].kind == LevelData.Item.EMBER or j > i):
				var b := item_cell[j]
				var zb := item_z(j)
				if los(a, za, b, zb):
					es.append([i, false, j, a, b, za, zb])
	if es.is_empty():
		return 0
	var xs := _crossings(es)
	var cuts := []
	var acc := []
	cuts.resize(xs.size())
	cuts.fill(false)
	acc.resize(xs.size())
	acc.fill(false)
	var col: PackedInt32Array = []
	col.resize(m)
	var it := 0
	var ecut := []
	while true:
		ecut = []
		for e in es.size():
			var c := false
			for k in xs.size():
				if cuts[k] and (xs[k][0] == e or xs[k][1] == e):
					c = true
			ecut.append(c)
		var par := range(m)
		for k in es.size():
			var e: Array = es[k]
			if not ecut[k] and not e[1] and lv.items[e[2]].kind == LevelData.Item.CONNECTOR:
				par[_find(par, e[0])] = _find(par, e[2])
		var cc := []
		cc.resize(m)
		cc.fill(0)
		for k in es.size():
			if ecut[k]:
				continue
			var c := _src(es[k][1], es[k][2])
			if c != 0:
				cc[_find(par, es[k][0])] |= c
		for i in m:
			col[i] = cc[_find(par, i)]
		if it >= 32 or xs.is_empty():
			break
		var nw := []
		for k in xs.size():
			var x: Array = xs[k]
			var ra := _reach(es, xs, cuts, col, x[0], x[2], k)
			var rb := _reach(es, xs, cuts, col, x[1], x[3], k)
			var hit := false
			for p in ra:
				for q in rb:
					if p != 0 and q != 0 and p != q:
						hit = true
			nw.append(hit)
		if nw == cuts:
			break
		it += 1
		if it >= 24:
			for k in nw.size():
				acc[k] = acc[k] or nw[k]
		cuts = acc.duplicate() if it >= 32 else nw
	var out := 0
	for k in es.size():
		var e: Array = es[k]
		if e[1] and lv.nodes[e[2]].emitter < 0 and not ecut[k] and col[e[0]] == lv.nodes[e[2]].color:
			out |= 1 << e[2]
		_emit_beam(e, k, xs, cuts, col)
	for i in m:
		item_light[i] = col[i]
	return out

func _end_colors(e: Array, col: PackedInt32Array) -> Vector2i:
	var ca := col[e[0]]
	var cb := 0
	if e[1]:
		if lv.nodes[e[2]].emitter >= 0:
			ca = 0
		cb = _src(true, e[2])
	elif lv.items[e[2]].kind == LevelData.Item.EMBER:
		ca = 0
		cb = ember_color[e[2]]
	else:
		cb = col[e[2]]
	return Vector2i(ca, cb)

func _reach(es: Array, xs: Array, cuts: Array, col: PackedInt32Array, e: int, t: Vector2i, skip: int) -> Array:
	var c := _end_colors(es[e], col)
	var ra := c.x
	var rb := c.y
	for q in xs.size():
		if q == skip or not cuts[q]:
			continue
		var tt: Vector2i
		if xs[q][0] == e:
			tt = xs[q][2]
		elif xs[q][1] == e:
			tt = xs[q][3]
		else:
			continue
		if _less(tt, t):
			ra = 0
		if _less(t, tt):
			rb = 0
	return [ra, rb]

func _emit_beam(e: Array, k: int, xs: Array, cuts: Array, col: PackedInt32Array) -> void:
	var c := _end_colors(e, col)
	var ta := 1.0
	var tb := 0.0
	for q in xs.size():
		if not cuts[q]:
			continue
		var tt: Vector2i
		if xs[q][0] == k:
			tt = xs[q][2]
		elif xs[q][1] == k:
			tt = xs[q][3]
		else:
			continue
		var f := float(tt.x) / float(tt.y)
		ta = minf(ta, f)
		tb = maxf(tb, f)
	beams.append({"a": e[3], "b": e[4], "za": e[5], "zb": e[6], "ca": c.x, "cb": c.y, "ta": ta, "tb": tb})

static func _find(p: Array, i: int) -> int:
	while p[i] != i:
		i = p[i]
	return i

static func _cr(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.y - a.y * b.x

func _crossings(es: Array) -> Array:
	var xs := []
	for e in es.size():
		for f in range(e + 1, es.size()):
			var p := lv.xy(es[e][3])
			var p2 := lv.xy(es[e][4])
			var q := lv.xy(es[f][3])
			var q2 := lv.xy(es[f][4])
			var r := p2 - p
			var d := q2 - q
			var qp := q - p
			var rs := _cr(r, d)
			# te / tf 用 (分子, 分母) 表示；Vector2i 为 32 位，关卡尺寸下不会溢出
			var ten: int
			var ted: int
			var tfn: int
			var tfd: int
			if rs != 0:
				ten = _cr(qp, d)
				tfn = _cr(qp, r)
				ted = rs
				if ted < 0:
					ten = -ten
					tfn = -tfn
					ted = -ted
				tfd = ted
				if ten < 0 or ten > ted or tfn < 0 or tfn > ted:
					continue
				if (ten == 0 or ten == ted) and (tfn == 0 or tfn == ted):
					continue
			else:
				if _cr(qp, r) != 0:
					continue
				var rr := r.x * r.x + r.y * r.y
				var t0 := qp.x * r.x + qp.y * r.y
				var e2 := q2 - p
				var t1 := e2.x * r.x + e2.y * r.y
				var lo := maxi(mini(t0, t1), 0)
				var hi := mini(maxi(t0, t1), rr)
				if lo >= hi:
					continue
				var dd := d.x * d.x + d.y * d.y
				ten = lo + hi
				ted = 2 * rr
				tfn = 2 * rr * (-(qp.x * d.x + qp.y * d.y)) + (lo + hi) * (r.x * d.x + r.y * d.y)
				tfd = 2 * rr * dd
			var ze: int = es[e][5] * ted + (es[e][6] - es[e][5]) * ten
			var zf: int = es[f][5] * tfd + (es[f][6] - es[f][5]) * tfn
			if absi(ze * tfd - zf * ted) < ted * tfd:
				xs.append([e, f, Vector2i(ten, ted), Vector2i(tfn, tfd)])
	return xs

# ———————————————————————— 结算 ————————————————————————

func body_weight(b: int) -> int:
	var w := 1 + (1 if body_hold[b] != NO else 0)
	for r in BODIES:
		if body_ride[r] == b:
			w += body_weight(r)
	return w

func weight(c: int) -> int:
	var w := 0
	for i in item_cell.size():
		if item_cell[i] == c:
			w += 1
	for b in BODIES:
		if body_cell[b] == c:
			w += body_weight(b)
	return w

func weight_sum(cs: Array) -> int:
	var w := 0
	for c in cs:
		w += weight(c)
	return w

func frozen() -> bool:
	if not has_chronos:
		return false
	for p in lv.plates:
		if p.chronos and weight_sum(p.cells) >= p.need:
			return true
	return false

func plate_down(i: int) -> bool:
	return weight_sum(lv.plates[i].cells) >= lv.plates[i].need

func _eval(e, sg: int) -> bool:
	if e is bool:
		return e
	if e is int:
		return sg >> e & 1 == 1
	match e[0]:
		"!": return not _eval(e[1], sg)
		"&": return _eval(e[1], sg) and _eval(e[2], sg)
	return _eval(e[1], sg) or _eval(e[2], sg)

## 结算到稳定。返回 false 表示出现自相矛盾的回路（相关机关断电）
func settle() -> bool:
	var ok := true
	for _outer in 12:
		if not frozen():
			var stable := false
			var pd := dev_on
			for _k in 32:
				lit = solve_light()
				var nt := 0
				for k in lv.scales.size():
					var l := weight_sum(lv.scales[k].cells[0])
					var r := weight_sum(lv.scales[k].cells[1])
					nt |= (1 if l > r else (2 if r > l else 0)) << (2 * k)
				var sg := 0
				for i in lv.sigs.size():
					var g: Array = lv.sigs[i]
					var v := false
					match g[0]:
						"plate": v = plate_down(g[1])
						"recv": v = lit >> g[1] & 1 == 1
						_: v = (nt >> (2 * g[1]) & 3) == g[2]
					if v:
						sg |= 1 << i
				var nd := 0
				for d in lv.devs.size():
					var v := _eval(lv.devs[d].expr, sg)
					for i in item_cell.size():
						if lv.items[i].kind == LevelData.Item.JAMMER and placed(i) and jam_target[i] == d and dev_los(item_cell[i], item_z(i), d):
							v = lv.devs[d].kind == LevelData.Dev.GATE
					if v:
						nd |= 1 << d
				if nd == dev_on and nt == tilt:
					stable = true
					break
				pd = dev_on
				dev_on = nd
				tilt = nt
			if not stable:
				ok = false
				dev_on &= pd
		var ch := false
		for i in item_cell.size():
			if lv.items[i].kind == LevelData.Item.EMBER and placed(i):
				var f := lv.cells[item_cell[i]].fire
				if f >= 0 and is_on(f) and ember_color[i] != lv.devs[f].color:
					ember_color[i] = lv.devs[f].color
					ch = true
		for d in lv.devs.size():
			var dv := lv.devs[d]
			if dv.kind != LevelData.Dev.VENT or not is_on(d):
				continue
			for c in dv.cells:
				for b in BODIES:
					if body_cell[b] == c:
						body_cell[b] = dv.to
						ch = true
				for want_box in [true, false]:
					for i in item_cell.size():
						if item_cell[i] == c and (lv.items[i].kind == LevelData.Item.BOX) == want_box:
							if small_at(dv.to) == NO and (not want_box or boxes(dv.to) < 2):
								item_cell[i] = dv.to
								ch = true
		if not ch:
			break
	lit = solve_light() # 让渲染数据对应最终状态
	return ok

# ———————————————————————— 行走 ————————————————————————

## 凝视覆盖的格子
func danger() -> PackedByteArray:
	var d: PackedByteArray = []
	d.resize(n)
	if not has_eye:
		return d
	for k in lv.devs.size():
		var dv := lv.devs[k]
		if dv.kind != LevelData.Dev.EYE or not is_on(k):
			continue
		var p := lv.xy(dv.cells[0])
		while true:
			p += dv.dir
			if p.x < 0 or p.y < 0 or p.x >= lv.w or p.y >= lv.h:
				break
			var c := lv.idx(p.x, p.y)
			var kd := lv.cells[c].kind
			if opaque(c) or (kd != LevelData.Kind.WATER and kd != LevelData.Kind.GRILLE and surf(c) > dv.h):
				break
			d[c] = 1
	return d

func walkable(c: int, holding: bool, dg: PackedByteArray) -> bool:
	var ce := lv.cells[c]
	return ce.kind == LevelData.Kind.FLOOR and gate_ok(c) and not (ce.veil and holding) and dg[c] == 0

func step_ok(a: int, b: int, holding: bool, dg: PackedByteArray) -> bool:
	return walkable(b, holding, dg) and surf(b) <= surf(a) + 1

# ———————————————————————— 操作 ————————————————————————

func can_pick(b: int, t: int) -> bool:
	if body_hold[b] != NO:
		return false
	var i := top_item(t)
	if i == NO:
		return false
	var bx := kind(i) == LevelData.Item.BOX
	var riding := body_ride[b] != NO
	var r := cell_of(b)
	if r == t:
		if bx or riding:
			return false
	elif not neighbors(r).has(t):
		return false
	if bx:
		for o in BODIES:
			if body_cell[o] == t:
				return false
	if lv.cells[r].veil and not riding:
		return false
	return absi(surf(t) - (1 if bx else 0) - height(b)) <= 1

func pick(b: int, t: int) -> bool:
	if not can_pick(b, t):
		return false
	var i := top_item(t)
	item_cell[i] = HELD + b
	body_hold[b] = i
	link_nodes[i] = 0
	link_items[i] = 0
	jam_target[i] = NO
	for j in item_cell.size():
		link_items[j] &= ~(1 << i)
	settle()
	return true

func place_ok(i: int, t: int) -> bool:
	var ce := lv.cells[t]
	if (ce.kind != LevelData.Kind.FLOOR and ce.kind != LevelData.Kind.ALTAR) or ce.veil or ce.nodrop or ce.gate >= 0:
		return false
	var k := kind(i)
	if ce.fire >= 0 and k != LevelData.Item.EMBER:
		return false
	if small_at(t) != NO:
		return false
	if k == LevelData.Item.BOX:
		if boxes(t) >= 2:
			return false
		for o in BODIES:
			if body_cell[o] == t:
				return false
	return true

func can_place(b: int, t: int) -> bool:
	var i := body_hold[b]
	if i == NO or rider_of(b) != NO:
		return false
	var r := cell_of(b)
	if r == t:
		if kind(i) == LevelData.Item.BOX or body_ride[b] != NO:
			return false
	elif not neighbors(r).has(t):
		return false
	return place_ok(i, t) and surf(t) <= height(b) + 1

## 若把手中物品放在 t，能连到哪些目标：[节点掩码, 物品掩码, 可干扰装置掩码]
func targets_from(i: int, t: int) -> Array:
	var z := 2 * surf(t) + 3
	var f := 0
	var m := 0
	var j := 0
	if kind(i) == LevelData.Item.CONNECTOR:
		for k in lv.nodes.size():
			if los(t, z, lv.nodes[k].cell, lv.nodes[k].z):
				f |= 1 << k
		for o in item_cell.size():
			if o != i and placed(o) and (kind(o) == LevelData.Item.CONNECTOR or kind(o) == LevelData.Item.EMBER) and los(t, z, item_cell[o], item_z(o)):
				m |= 1 << o
	elif kind(i) == LevelData.Item.JAMMER:
		for d in lv.devs.size():
			if lv.devs[d].kind in [LevelData.Dev.GATE, LevelData.Dev.VENT, LevelData.Dev.EYE, LevelData.Dev.EMITTER] and dev_los(t, z, d):
				j |= 1 << d
	return [f, m, j]

## 放下。want_* 是玩家预选的目标；放下的位置看不见的会被忽略
func place(b: int, t: int, want_nodes := 0, want_items := 0, want_dev := NO) -> bool:
	if not can_place(b, t):
		return false
	var i := body_hold[b]
	var v := targets_from(i, t)
	item_cell[i] = t
	body_hold[b] = NO
	link_nodes[i] = want_nodes & v[0]
	link_items[i] = want_items & v[1]
	for j in item_cell.size():
		if link_items[i] >> j & 1 == 1:
			link_items[j] |= 1 << i
	jam_target[i] = want_dev if want_dev != NO and v[2] >> want_dev & 1 == 1 else NO
	settle()
	return true

func can_mount(b: int, k: int) -> bool:
	if b == k or body_ride[b] != NO or rider_of(b) != NO or rider_of(k) != NO:
		return false
	if body_hold[k] == NO or kind(body_hold[k]) != LevelData.Item.BOX or root(k) == b:
		return false
	return neighbors(body_cell[b]).has(cell_of(k)) and height(k) + 2 <= height(b) + 1

func mount(b: int, k: int) -> bool:
	if not can_mount(b, k):
		return false
	body_ride[b] = k
	body_cell[b] = NO
	settle()
	return true

func can_dismount(b: int, t: int) -> bool:
	if body_ride[b] == NO or not neighbors(cell_of(b)).has(t):
		return false
	return walkable(t, body_hold[b] != NO, danger()) and surf(t) <= height(b) + 1

func dismount(b: int, t: int) -> bool:
	if not can_dismount(b, t):
		return false
	body_ride[b] = NO
	body_cell[b] = t
	settle()
	return true

func pad_partner(c: int) -> int:
	var d := lv.cells[c].pad if c >= 0 else -1
	if d < 0 or lv.devs[d].cells.size() < 2:
		return NO
	return lv.devs[d].cells[1] if lv.devs[d].cells[0] == c else lv.devs[d].cells[0]

func occupied(c: int) -> bool:
	return weight(c) > 0

func can_swap(b: int) -> bool:
	if body_ride[b] != NO:
		return false
	var q := pad_partner(body_cell[b])
	return q != NO and is_on(lv.cells[q].pad) and occupied(q) and _swap_landing_ok(body_cell[b], q)

## 有人拿着东西被换到紫幕里是不允许的
func _swap_landing_ok(p: int, q: int) -> bool:
	for b in BODIES:
		if body_hold[b] != NO:
			if body_cell[b] == p and lv.cells[q].veil:
				return false
			if body_cell[b] == q and lv.cells[p].veil:
				return false
	return true

func swap(b: int) -> bool:
	if not can_swap(b):
		return false
	var p := body_cell[b]
	var q := pad_partner(p)
	for i in item_cell.size():
		if item_cell[i] == p:
			item_cell[i] = q
		elif item_cell[i] == q:
			item_cell[i] = p
	for o in BODIES:
		if body_cell[o] == p:
			body_cell[o] = q
		elif body_cell[o] == q:
			body_cell[o] = p
	settle()
	return true

## 身体走到 c（调用者保证连续可达）
func move_body(b: int, c: int) -> void:
	if body_ride[b] != NO or body_cell[b] == c:
		return
	body_cell[b] = c
	settle()

func won() -> bool:
	for g in lv.goals:
		if not body_cell.has(g):
			return false
	return true

# ———————————————————————— 快照（联机同步） ————————————————————————

func snapshot() -> Array:
	# 数组按引用传递，必须复制，否则快照会跟着状态一起变
	return [body_cell.duplicate(), body_hold.duplicate(), body_ride.duplicate(), item_cell.duplicate(), link_nodes.duplicate(), link_items.duplicate(), jam_target.duplicate(), ember_color.duplicate(), dev_on, tilt]

func restore(s: Array) -> void:
	body_cell = s[0].duplicate()
	body_hold = s[1].duplicate()
	body_ride = s[2].duplicate()
	item_cell = s[3].duplicate()
	link_nodes = s[4].duplicate()
	link_items = s[5].duplicate()
	jam_target = s[6].duplicate()
	ember_color = s[7].duplicate()
	dev_on = s[8]
	tilt = s[9]
	lit = solve_light()

## 与求解器比对用的指纹
func fingerprint() -> String:
	var o := "dev=%d tilt=%d items=" % [dev_on, tilt]
	for i in item_cell.size():
		if item_cell[i] >= HELD:
			o += "b%d|" % (item_cell[i] - HELD)
		else:
			o += "%d:%d|" % [item_cell[i], ember_color[i]]
	return o + " lit=%d" % solve_light()
