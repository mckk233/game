class_name World
extends Node3D
## 关卡运行时：静态碰撞(可挖洞)、传送门、信号、射线、凝胶、实体与物体

const SOLID := 1
const GLASS := 2
const GRATE := 4
const OBJ := 8
const PLAYER := 16
const BRIDGE := 32
const DOOR := 64
const FIELD := 128
const HELD := 256        # 被拿在手里的物体(不挡玩家，但挡激光/子弹)
const GRAV := 16.0
const NPLAYERS := 3

signal finished
signal event(kind: String, data: Array)      # 供表现层(音效/特效)

var data: LevelData
var authority := true        # 本机是否主机(负责逻辑)
var time := 0.0
var sig := {}
var sig_names: Array[String] = []
var ents: Array = []
var ent_by_id := {}
var objs: Array = []          # PhysObj
var obj_by_id := {}
var players: Array = []       # Player x3
var portals: Array[PortalGate] = []
var portal_rev := 0
var boxes: Array = []         # 静态碰撞 {aabb, layer, shapes, holes}
var bodies := {}
var paint := {}               # Vector4i -> 1蓝 2橙 3白
var paint_dirty := {}
var paint_rev := 0
var flip_on := {}             # [cell,dir] -> bool
var plane_field_rids := []
var done := false
var started := false
var visuals := true
var orbs := {}                # id -> 能量球
var stats := {"deaths": 0, "portals": 0}
var emit_portal := Callable()  # 主机->联机层
var emit_paint := Callable()

func _init() -> void:
	for i in NPLAYERS:
		var a := PortalGate.new(); var b := PortalGate.new()
		a.who = i; b.who = i; b.slot = 1; a.other = b; b.other = a
		portals.append(a); portals.append(b)

func build(d: LevelData) -> void:
	data = d
	_build_collision()
	for e in d.ents:
		var n = EntFactory.make(e.type)
		if n == null:
			push_error("未知实体 " + e.type); continue
		n.w = self; n.d = e; n.id = e.id
		n.name = "E_" + e.id
		ents.append(n); ent_by_id[e.id] = n
		add_child(n)
		n.setup()
	sig_names.sort()

func reg_sig(n: String) -> void:
	if not sig_names.has(n):
		sig_names.append(n)
	sig[n] = false

func set_sig(n: String, v: bool) -> void:
	## 只有主机会真正写入
	if authority and sig.get(n) != v:
		sig[n] = v
		event.emit("sig", [n, v])

func sig_mask() -> int:
	var m := 0
	for i in sig_names.size():
		if sig[sig_names[i]]:
			m |= 1 << i
	return m

func apply_mask(m: int) -> void:
	for i in sig_names.size():
		var v := (m >> i) & 1 == 1
		if sig[sig_names[i]] != v:
			sig[sig_names[i]] = v
			event.emit("sig", [sig_names[i], v])

func spawn_pos(who: int) -> Vector3:
	var keys := ["A", "B", "C"]
	return data.pos(keys[(who + data.index) % 3])

# ==================== 静态碰撞 ====================
func _build_collision() -> void:
	for l in [SOLID, GLASS, GRATE]:
		var b := StaticBody3D.new()
		b.collision_layer = l; b.collision_mask = 0
		b.set_meta("k", l)
		add_child(b); bodies[l] = b
	var need := {}
	for c: Vector3i in data.open:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var n := c + Vector3i(dx, dy, dz)
					if not data.open.has(n):
						need[n] = true
	# 贪心合并
	var keys := need.keys()
	keys.sort_custom(func(a, b): return [a.y, a.z, a.x] < [b.y, b.z, b.x])
	for c: Vector3i in keys:
		if not need.has(c):
			continue
		var x1 := c.x
		while need.has(Vector3i(x1 + 1, c.y, c.z)): x1 += 1
		var z1 := c.z
		while _row(need, c.x, x1, c.y, z1 + 1): z1 += 1
		var y1 := c.y
		while _slab(need, c.x, x1, y1 + 1, c.z, z1): y1 += 1
		for x in range(c.x, x1 + 1):
			for y in range(c.y, y1 + 1):
				for z in range(c.z, z1 + 1):
					need.erase(Vector3i(x, y, z))
		_add_box(AABB(Vector3(c) * 2.0, Vector3(x1 - c.x + 1, y1 - c.y + 1, z1 - c.z + 1) * 2.0), SOLID)
	for p in data.panes:
		_add_box(AABB(p.center - p.size * 0.5, p.size), GLASS if p.kind == "glass" else GRATE)

func _row(n: Dictionary, x0: int, x1: int, y: int, z: int) -> bool:
	for x in range(x0, x1 + 1):
		if not n.has(Vector3i(x, y, z)): return false
	return true

func _slab(n: Dictionary, x0: int, x1: int, y: int, z0: int, z1: int) -> bool:
	for z in range(z0, z1 + 1):
		if not _row(n, x0, x1, y, z): return false
	return true

func _add_box(a: AABB, layer: int) -> void:
	var e := {"aabb": a, "layer": layer, "shapes": [], "holes": []}
	boxes.append(e)
	_fill(e, [a])

func _fill(e: Dictionary, parts: Array) -> void:
	for s in e.shapes:
		s.free()
	e.shapes = []
	for a: AABB in parts:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = a.size
		b.margin = 0.01
		cs.shape = b; cs.position = a.get_center()
		bodies[e.layer].add_child(cs)
		e.shapes.append(cs)

static func _cut(a: AABB, h: AABB) -> Array:
	var i := a.intersection(h)
	if i.size.x < 0.001 or i.size.y < 0.001 or i.size.z < 0.001:
		return [a]
	var out := []
	var lo := a.position; var hi := a.end
	var p := i.position; var q := i.end
	if p.y > lo.y + 0.001: out.append(AABB(lo, Vector3(hi.x - lo.x, p.y - lo.y, hi.z - lo.z)))
	if q.y < hi.y - 0.001: out.append(AABB(Vector3(lo.x, q.y, lo.z), Vector3(hi.x - lo.x, hi.y - q.y, hi.z - lo.z)))
	var yh := q.y - p.y
	if p.x > lo.x + 0.001: out.append(AABB(Vector3(lo.x, p.y, lo.z), Vector3(p.x - lo.x, yh, hi.z - lo.z)))
	if q.x < hi.x - 0.001: out.append(AABB(Vector3(q.x, p.y, lo.z), Vector3(hi.x - q.x, yh, hi.z - lo.z)))
	if p.z > lo.z + 0.001: out.append(AABB(Vector3(p.x, p.y, lo.z), Vector3(q.x - p.x, yh, p.z - lo.z)))
	if q.z < hi.z - 0.001: out.append(AABB(Vector3(p.x, p.y, q.z), Vector3(q.x - p.x, yh, hi.z - q.z)))
	return out

func _refresh_holes() -> void:
	var holes: Array[AABB] = []
	for p in portals:
		if p.open and p.ramp == "":
			var depth := p.hole_depth()
			var a := AABB(p.xf.origin, Vector3.ZERO)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					for z in [0.0, -depth]:
						a = a.expand(p.xf * Vector3(sx * PortalGate.HW, sy * PortalGate.HH, z))
			holes.append(a)
	for e in boxes:
		if e.layer != SOLID:
			continue
		var hs := []
		for h in holes:
			var i: AABB = e.aabb.intersection(h)
			if i.size.x > 0.001 and i.size.y > 0.001 and i.size.z > 0.001:
				hs.append(h)
		if hs == e.holes:
			continue
		e.holes = hs
		var parts := [e.aabb]
		for h in hs:
			var np := []
			for a in parts:
				np.append_array(_cut(a, h))
			parts = np
		_fill(e, parts)
	for n in ents:
		if n.d.type == "ramp":
			n.refresh_hole()

# ==================== 传送门 ====================
func portal(who: int, slot: int) -> PortalGate:
	return portals[who * 2 + slot]

func set_portal(who: int, slot: int, t: Transform3D, ramp := "") -> void:
	var p := portal(who, slot)
	p.place(t, ramp)
	_relink(p)
	event.emit("portal", [who, slot, t.origin])

func clear_portal(who: int, slot: int, quiet := false) -> void:
	var p := portal(who, slot)
	if not p.active:
		return
	p.active = false
	_relink(p)
	if not quiet:
		event.emit("portal_off", [who, slot, p.xf.origin])

func clear_portals(who: int) -> void:
	clear_portal(who, 0); clear_portal(who, 1)

func _relink(p: PortalGate) -> void:
	var o := p.other
	var op := p.active and o.active
	p.open = op; o.open = op
	if op:
		p.link = o.xf * PortalGate.FLIP * p.inv
		o.link = p.xf * PortalGate.FLIP * o.inv
	portal_rev += 1
	_refresh_holes()

func cross(a: Vector3, b: Vector3, grow := 0.0) -> Dictionary:
	## 线段 a->b 是否从正面穿过某扇连通的门
	var best := {}
	var bt := 2.0
	for p in portals:
		if not p.open:
			continue
		var la := p.inv * a
		var lb := p.inv * b
		if la.z < 0.0 or lb.z > 0.0 or la.z - lb.z < 1e-7:
			continue
		var t := la.z / (la.z - lb.z)
		var h := la.lerp(lb, t)
		if absf(h.x) <= PortalGate.HW + grow and absf(h.y) <= PortalGate.HH + grow and t < bt:
			bt = t
			best = {"p": p, "t": t, "point": a.lerp(b, t)}
	return best

func ray(from: Vector3, to: Vector3, mask: int, excl := []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = excl
	q.hit_from_inside = false
	return get_world_3d().direct_space_state.intersect_ray(q)

func trace(from: Vector3, dir: Vector3, maxd: float, mask: int, excl := [], through := true) -> Dictionary:
	## 可穿越传送门的射线。返回 segs(每段[a,b]), end, dir, hit, xf(累计变换), portal(未穿过时)
	var segs := []
	var xf := Transform3D.IDENTITY
	var left := maxd
	for i in 24:
		var hit := ray(from, from + dir * left, mask, excl)
		var e: Vector3 = hit.position if hit else from + dir * left
		var pc := cross(from, e + dir * 0.03)
		if pc:
			var pt: Vector3 = pc.point
			segs.append([from, pt])
			if not through:
				return {"segs": segs, "end": pt, "dir": dir, "hit": {"position": pt, "normal": pc.p.normal(), "collider": null}, "xf": xf, "portal": pc.p}
			var p: PortalGate = pc.p
			left -= from.distance_to(pt)
			from = p.link * pt + p.other.normal() * 0.01
			dir = (p.link.basis * dir).normalized()
			xf = p.link * xf
			if left <= 0.02:
				return {"segs": segs, "end": from, "dir": dir, "hit": {}, "xf": xf}
			continue
		segs.append([from, e])
		return {"segs": segs, "end": e, "dir": dir, "hit": hit, "xf": xf}
	return {"segs": segs, "end": from, "dir": dir, "hit": {}, "xf": xf}

func face_white(p: Vector3, n: Vector3) -> bool:
	## p 是墙面上的点, n 是朝房间的法线
	var ni := Vector3i(n.round())
	var q := p + n * 0.1
	var c := Vector3i((q / 2.0).floor())
	if not data.is_open(c):
		return false
	var k := [c, -ni]
	if data.blocked_faces.has(k) or data.mat_at(c, -ni) == 0:
		return false
	if flip_on.has(k):
		return flip_on[k]
	if data.mat_at(c, -ni) == 2:
		return true
	return paint.get(pkey(p, ni), 0) == 3

func portal_fits(t: Transform3D) -> bool:
	for u in [-0.55, 0.0, 0.55]:
		for v in [-0.95, -0.5, 0.0, 0.5, 0.95]:
			if not face_white(t * Vector3(u, v, 0), t.basis.z):
				return false
	# 门前不能有别的东西(门板/玻璃)
	var a := t * Vector3(0, 0, 0.04)
	for u in [-0.55, 0.55]:
		for v in [-0.95, 0.95]:
			if ray(a, t * Vector3(u, v, 0.04), GLASS | GRATE | DOOR):
				return false
	return true

func find_spot(who: int, slot: int, hit: Dictionary, view: Vector3) -> Dictionary:
	## 计算开门位置(自动吸附到 1m 格点)。失败返回 {}
	var n: Vector3 = hit.normal
	var pos: Vector3 = hit.position
	var col = hit.get("collider")
	if col and col.has_meta("ramp"):
		var e = ent_by_id[col.get_meta("ramp")]
		var t: Transform3D = e.plane()
		if t.basis.z.dot(n) < 0.9 or _hits_other(who, slot, t):
			return {}
		return {"xf": t, "ramp": e.id}
	if col and not bodies.values().has(col):
		return {}
	if hit.get("portal") and hit.portal.ramp != "":
		return {}
	n = n.round()
	if absf(n.x) + absf(n.y) + absf(n.z) != 1.0:
		return {}
	var up := Vector3.UP
	if absf(n.y) > 0.5:
		up = Vector3(view.x, 0, view.z)
		up = Vector3(signf(up.x), 0, 0) if absf(up.x) > absf(up.z) else Vector3(0, 0, signf(up.z) if up.z != 0.0 else -1.0)
		if n.y < 0.0:
			up = -up
	var right := up.cross(n)
	var best := {}
	var bd := 1e9
	var ax := [0, 1, 2].filter(func(i): return absf(n[i]) < 0.5)
	var base := pos.round()
	base[[0, 1, 2].filter(func(i): return absf(n[i]) > 0.5)[0]] = pos[[0, 1, 2].filter(func(i): return absf(n[i]) > 0.5)[0]]
	for i in range(-2, 3):
		for j in range(-2, 3):
			var c := base
			c[ax[0]] += i; c[ax[1]] += j
			var dd := (c - pos).length()
			if int(absf(c[ax[0]])) % 2 == 0: dd += 0.3
			if int(absf(c[ax[1]])) % 2 == 0: dd += 0.3
			if dd > 2.1 or dd >= bd:
				continue
			var t := Transform3D(Basis(right, up, n), c)
			if _hits_other(who, slot, t) or not portal_fits(t):
				continue
			bd = dd
			best = {"xf": t, "ramp": ""}
	return best

func _hits_other(who: int, slot: int, t: Transform3D) -> bool:
	for p in portals:
		if (p.who != who or p.slot != slot) and p.overlaps(t):
			return true
	return false

func validate_portals() -> void:
	if not authority:
		return
	for p in portals:
		if p.active and p.ramp == "" and not portal_fits(p.xf):
			if emit_portal.is_valid():
				emit_portal.call(p.who, p.slot, null, "")
			else:
				clear_portal(p.who, p.slot)

# ==================== 凝胶 ====================
static func pkey(p: Vector3, n: Vector3i) -> Vector4i:
	var q := (p + Vector3(n) * 0.1) * 2.0
	var di := 0
	if n.x != 0: di = 0 if n.x > 0 else 1
	elif n.y != 0: di = 2 if n.y > 0 else 3
	else: di = 4 if n.z > 0 else 5
	return Vector4i(floori(q.x), floori(q.y), floori(q.z), di)

const PN := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

func splat(p: Vector3, nrm: Vector3, kind: int, radius := 1.3) -> void:
	## 主机：在表面涂抹。kind 4=清水
	var ni := Vector3i(nrm.round())
	if absi(ni.x) + absi(ni.y) + absi(ni.z) != 1:
		return
	var ch := []
	var ax := [0, 1, 2].filter(func(i): return ni[i] == 0)
	for i in range(-3, 4):
		for j in range(-3, 4):
			var q := p
			q[ax[0]] = (floorf(p[ax[0]] * 2.0) + 0.5 + i) * 0.5
			q[ax[1]] = (floorf(p[ax[1]] * 2.0) + 0.5 + j) * 0.5
			if q.distance_to(p) > radius:
				continue
			var k := pkey(q, ni)
			var c := Vector3i(floori(k.x / 4.0), floori(k.y / 4.0), floori(k.z / 4.0))
			if not data.is_open(c) or data.mat_at(c, -ni) == 0:
				continue
			var cur: int = paint.get(k, 0)
			if (kind == 4 and cur != 0) or (kind != 4 and cur != kind):
				ch.append(k)
	if ch.is_empty():
		return
	set_paint(ch, kind)
	if emit_paint.is_valid():
		emit_paint.call(ch, kind)

func set_paint(keys: Array, kind: int) -> void:
	var white := false
	for k in keys:
		var old: int = paint.get(k, 0)
		if old == 3 or kind == 3: white = true
		if kind == 4: paint.erase(k)
		else: paint[k] = kind
	paint_rev += 1
	if white:
		validate_portals()

func gel_at(p: Vector3, n: Vector3) -> int:
	if paint.is_empty() or absf(n.x) + absf(n.y) + absf(n.z) > 1.2:
		return 0
	return paint.get(pkey(p, Vector3i(n.round())), 0)

# ==================== 主循环 ====================
func _physics_process(dt: float) -> void:
	if not started or done:
		return
	time += dt
	for e in ents:
		e.tick(dt)
	for p in players:
		p.tick(dt)
	for o in objs:
		o.tick(dt)

func _process(dt: float) -> void:
	for p in portals:
		p.born += dt
	if visuals:
		for e in ents:
			e.frame(dt)

func finish() -> void:
	if not done and authority:
		done = true
		finished.emit()

func in_goo(p: Vector3) -> bool:
	if data.goo.is_empty():
		return false
	var c := Vector3i((p / 2.0).floor())
	return data.goo.has(c) and p.y - c.y * 2.0 < 1.0
