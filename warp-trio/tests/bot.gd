class_name Bot
extends RefCounted
## 通关机器人：用真实的移动/射击/拾取接口执行脚本，验证关卡可解
var g: Game
var steps: Array = []
var i := 0
var t := 0.0
var map := {}          # "A"->char
var goals := {}        # who -> {pos, tol, stop}
var fail := ""
var log_on := false
var holdj := {}
var sub_state := {}
var mine := Callable()       # 联机测试: 该角色是否归本进程操控
var gate := Callable()       # 联机测试: 全员到齐才进入下一步

func _init(game: Game, s: Array) -> void:
	g = game
	for l: String in s:
		for q in l.split(";"):
			if q.strip_edges() != "": steps.append(q.strip_edges())
	for c in 3:
		map[["A", "B", "C"][(c + g.w.data.index) % 3]] = c

func done() -> bool: return i >= steps.size()

func target(s: String) -> Vector3:
	## m.N = 标记格北墙中心  m=地面中心  x,y,z=世界坐标
	var d := g.w.data
	if s.contains("/"):       # 格子坐标 x/y/z(可带小数) 或 x/y/z.N
		var dr := ""
		if s[-1] in "NSEWUD": dr = s[-1]; s = s.substr(0, s.length() - 2)
		var q := s.split("/")
		var c := Vector3(float(q[0]), float(q[1]), float(q[2])) * 2.0 + Vector3(1, 0, 1)
		return c + Vector3.UP + Vector3(LevelData.DIRS[dr]) if dr != "" else c
	if s.contains(","):
		var p := s.split_floats(",")
		return Vector3(p[0], p[1], p[2])
	if s.contains("."):
		var c := d.cell(s.get_slice(".", 0))
		var dr: Vector3i = LevelData.DIRS[s.get_slice(".", 1)]
		return LevelData.center(c) + Vector3(dr)
	return d.pos(s)

func tick(dt: float) -> void:
	for who in goals: _move(who)
	for who in holdj: g.w.players[who].in_jump = holdj[who]
	if g.finished: i = steps.size()
	if done() or fail != "": return
	t += dt
	var st: String = steps[i]
	var all := true
	var parts := st.split("&")
	for k in parts.size():
		if sub_state.get(k, false): continue
		if mine.is_valid() and not _is_mine(parts[k].strip_edges()): sub_state[k] = true; continue
		if _do(parts[k].strip_edges(), k): sub_state[k] = true
		else: all = false
		if fail != "": return
	if all and gate.is_valid() and not gate.call(i):
		if t > 60.0: fail = "等不到队友: 第%d步 `%s`" % [i, st]
		return
	if all:
		if log_on: print("  [%.1f] ok: %s" % [g.elapsed, st])
		i += 1; t = 0.0; sub_state = {}; tmp = {}
	elif t > 25.0:
		fail = "超时: 第%d步 `%s`" % [i, st]

var tmp := {}

func _is_mine(s: String) -> bool:
	var a := s.split(" ", false)
	var n: String = a[0]
	if n in ["wait", "assert"]: n = a[1].get_slice("@", 0).get_slice(".", 0)
	return mine.call(map[n]) if map.has(n) else true

func _move(who: int) -> void:
	var p: Player = g.w.players[who]
	var q: Dictionary = goals[who]
	var dst: Vector3 = q.pos
	var jumped: bool = q.get("last", p.global_position).distance_to(p.global_position) > 1.8
	q["last"] = p.global_position
	if jumped:
		if q.get("push", false): goals.erase(who); p.in_move = Vector2.ZERO; return
		q.erase("path")
	if not q.has("path") and q.tol < 0.6 and p.grounded: q["path"] = _path(p, q.pos)
	var pt: Array = q.get("path", [])
	while not pt.is_empty():
		var dd: Vector3 = pt[0] - p.global_position; dd.y = 0
		if dd.length() < 0.35: pt.pop_front()
		else: break
	if not pt.is_empty(): dst = pt[0]
	var dv: Vector3 = dst - p.global_position
	dv.y = 0
	if not pt.is_empty():
		var l0 := Basis(Vector3.UP, -p.yaw) * dv.normalized() * minf(q.get("sp", 1.0), clampf(dv.length() * 1.5, 0.45, 1.0))
		p.in_move = Vector2(l0.x, -l0.z)
		return
	if q.get("arr", false) and dv.length() < 0.3:
		p.in_move = Vector2.ZERO
		return
	if dv.length() < q.tol: q.arr = true; p.in_move = Vector2.ZERO; return
	q.arr = false
	var sp := clampf(dv.length() * 2.5, 0.12, 1.0) if q.stop else 1.0
	if q.has("sp"): sp = minf(sp, q.sp)
	var l := Basis(Vector3.UP, -p.yaw) * dv.normalized() * sp
	p.in_move = Vector2(l.x, -l.z)

func _path(p: Player, to: Vector3) -> Array:
	## 格子 BFS(8 邻，不穿墙角)，避开静止物体；到不了就直走
	var d := g.w.data
	var a := Vector3i(((p.global_position + Vector3(0, 0.5, 0)) / 2.0).floor())
	var b := Vector3i(floori(to.x / 2.0), a.y, floori(to.z / 2.0))
	if a == b: return []
	var bad := {}
	for o in g.w.objs:
		if o.alive and o.holder < 0: bad[Vector3i((o.mid() / 2.0).floor())] = true
	for e in g.w.ents:
		if e is EPedestal: bad[e.d.cell] = true
	var ok := func(c: Vector3i) -> bool:
		return d.open.has(c) and not d.open.has(c + Vector3i.DOWN) and (not bad.has(c) or c == b)
	var hot := {}            # 激光经过的格子代价高
	for e in g.w.ents:
		if e is EPlate and e.d.cell != b: bad[e.d.cell] = true
		if e is ELaser and e.on:
			for sg in e.segs:
				var n0 := int(sg[0].distance_to(sg[1]) / 0.5) + 1
				for z in n0 + 1:
					var c0 := Vector3i((sg[0].lerp(sg[1], float(z) / n0) / 2.0).floor())
					if c0.y == a.y: hot[c0] = true
	var from := {a: a}; var cost := {a: 0.0}; var q := [a]
	while not q.is_empty():
		var bi := 0
		for z in q.size():
			if cost[q[z]] < cost[q[bi]]: bi = z
		var c: Vector3i = q[bi]; q.remove_at(bi)
		if c == b: break
		for v in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(1, 0, 1), Vector3i(-1, 0, 1), Vector3i(1, 0, -1), Vector3i(-1, 0, -1)]:
			var n: Vector3i = c + v
			if not ok.call(n): continue
			if v.x != 0 and v.z != 0 and not (ok.call(c + Vector3i(v.x, 0, 0)) and ok.call(c + Vector3i(0, 0, v.z))): continue
			var nc: float = cost[c] + Vector3(v).length() + (6.0 if hot.has(n) else 0.0)
			if not cost.has(n) or nc < cost[n] - 0.001:
				if not cost.has(n): q.append(n)
				cost[n] = nc; from[n] = c
	if not from.has(b): return []
	var out := []
	var c := b
	while from[c] != c:
		c = from[c]
		if from[c] != c: out.push_front(LevelData.floor_pos(c))
	return out

func look(who: int, tp: Vector3) -> void:
	var p: Player = g.w.players[who]
	var dv := tp - p.eye()
	p.yaw = atan2(-dv.x, -dv.z); p.pitch = clampf(atan2(dv.y, Vector2(dv.x, dv.z).length()), -1.54, 1.54)
	p.roll = 0.0

func _do(s: String, k: int) -> bool:
	var a := s.split(" ", false)
	var w := g.w
	if a[0] == "wait": return _wait(a)
	if a[0] == "assert":
		if not _wait(a): fail = "断言失败: `%s`" % s
		return true
	if a[0] == "gel":      # gel x/y/z 打印地面凝胶
		print("   gel %s = %d" % [a[1], w.gel_at(target(a[1]), Vector3.UP)]); return true
	if a[0] == "log":
		for p in w.players: print("   P%d %s vel %s yaw %.2f grounded %s hp %d" % [p.who, p.global_position, p.vel, p.yaw, p.grounded, p.hp])
		for o in w.objs: print("   %s %s alive %s holder %d" % [o.id, o.global_position, o.alive, o.holder])
		print("   sig ", w.sig, " portals ", w.portals.filter(func(x): return x.active).map(func(x): return [x.who, x.slot, x.xf.origin, x.xf.basis.z]))
		return true
	if not map.has(a[0]):
		fail = "语法: " + s; return true
	var who: int = map[a[0]]
	var p: Player = w.players[who]
	match a[1]:
		"go", "run", "slow":
			var tp := target(a[2])
			if a.size() > 4: tp += Vector3(float(a[3]), 0, float(a[4]))
			if not tmp.has(k):
				tmp[k] = true
				goals[who] = {"pos": tp, "tol": 0.12 if a[1] != "run" else 0.5, "stop": a[1] != "run"}
				if a[1] == "slow": goals[who].sp = 0.35
				return false
			var dv := tp - p.global_position; dv.y = 0
			if p.fly_t > 0.0 and w.data.plate_cells().has(Vector3i((tp / 2.0).floor())):   # 踩上弹射板即算到达
				goals.erase(who); p.in_move = Vector2.ZERO; return true
			return dv.length() < (0.15 if a[1] != "run" else 0.6)
		"stop":
			goals.erase(who); p.in_move = Vector2.ZERO; return true
		"push":   # 持续朝某方向移动
			var dr := Vector3(LevelData.DIRS[a[2]])
			goals[who] = {"pos": p.global_position + dr * 100.0, "tol": 0.1, "stop": false, "push": true}
			return true
		"p1", "p2":
			var tp := target(a[2])
			if a.size() > 5: tp += Vector3(float(a[3]), float(a[4]), float(a[5]))
			look(who, tp)
			if not g.shoot(who, int(a[1][1]) - 1):
				if g.shot_cd[who] > 0.21:
					var tr := w.trace(p.eye(), p.view_dir(), 150.0, World.SOLID | World.GLASS | World.DOOR | World.FIELD, [], false)
					fail = "开门失败: `%s` 命中 %s 期望 %s (站位 %s)" % [s, tr.end, tp, p.global_position]
					return true
				return false
			var pt := w.portal(who, int(a[1][1]) - 1)
			if pt.xf.origin.distance_to(tp) > 0.8:
				fail = "门位置偏离: `%s` 实际 %s 期望 %s" % [s, pt.xf.origin, tp]
			return true
		"clear": g.clear(who); return true
		"look":
			look(who, target(a[2]) + (Vector3(float(a[3]), float(a[4]), float(a[5])) if a.size() > 5 else Vector3.ZERO)); return true
		"yaw": p.yaw = deg_to_rad(float(a[2])); p.pitch = float(a[3]) if a.size() > 3 else 0.0; return true
		"tug":    # C tug A 9 r B@n:0.5  反复踩/松反向按钮 r，把光束里的 A 稳在第 9 格，直到条件成立
			var pr: Player = w.players[map[a[2]]]; var c := target(a[4])
			if _wait(PackedStringArray(["wait", a[5].get_slice(":", 0), a[5].get_slice(":", 1)])):
				goals[who] = {"pos": c + Vector3(0, 0, 2), "tol": 0.12, "stop": true}
				tmp.erase(k); return true
			var on := pr.global_position.x > float(a[3]) * 2.0 + 1.0
			if not tmp.has(k) or tmp[k] != on:
				tmp[k] = on; goals[who] = {"pos": c + Vector3(0, 0, 0 if on else 2), "tol": 0.12, "stop": true, "path": []}
			return false
		"jump": p.jump_edge = true; return true
		"holdjump": holdj[who] = a[2] == "1"; return true
		"grab":
			if p.holding: return true
			var o: PhysObj = w.obj_by_id[a[2]]
			look(who, o.mid())
			g.interact(who)
			if p.holding == null and t > 2.0: fail = "抓取失败: `%s` 物体在 %s 玩家 %s" % [s, o.global_position, p.global_position]
			return p.holding == o
		"drop":
			if p.holding: g.interact(who)
			return p.holding == null
		"put":      # put m [面向方向 N/E/S/W] 站在目标格另一侧放下
			var tp := target(a[2])
			var dr := Vector3.ZERO
			if a.size() > 3 and a[3].begins_with(">"):    # put m >目标 : 折射方块朝向目标
				dr = ((target(a[3].substr(1)) - tp) * Vector3(1, 0, 1)).normalized()
			else: dr = Vector3(LevelData.DIRS[a[3]]) if a.size() > 3 else ((tp - p.global_position) * Vector3(1, 0, 1)).normalized()
			if a.size() > 4 and a[4].begins_with("@"):   # put m N @W 站北向放置, 折射口朝西
				p.hold_rot = dr.signed_angle_to(Vector3(LevelData.DIRS[a[4][1]]), Vector3.UP)
			if not tmp.has(k):
				tmp[k] = tp - dr * 1.45
				goals[who] = {"pos": tmp[k], "tol": 0.06, "stop": true}
				return false
			if not goals[who].get("arr", false): return false
			look(who, tp + Vector3(0, 0.45, 0))
			p.yaw = atan2(-dr.x, -dr.z)
			tmp[str(k) + "n"] = tmp.get(str(k) + "n", 0) + 1
			if tmp[str(k) + "n"] < 6: return false
			p.vel = Vector3.ZERO
			p.pitch = minf(p.pitch, -0.5)
			if p.holding: g._on_event("req_release", [who, p.holding.idx, Transform3D(p.hold_xf.basis, tp + Vector3(0, 0.6, 0)) if p.hold_xf.origin.distance_to(tp + Vector3(0, 0.42, 0)) < 0.9 else p.hold_xf, Vector3.ZERO])
			return true
		"use":
			var e: Ent = w.ent_by_id[a[2]]
			if not e is EPedestal:
				fail = "不是按钮: " + a[2]; return true
			look(who, e.global_position + Vector3(0, 0.95, 0))
			if g.interact(who) != "use": fail = "够不到按钮: `%s` 玩家 %s" % [s, p.global_position]
			return true
	fail = "未知指令: " + s
	return true

func _wait(a: PackedStringArray) -> bool:
	var s := a[1]
	if s.is_valid_float(): return t >= float(s)
	if s.contains("@"):      # A@m 或 o1@m
		var n := s.get_slice("@", 0); var m := s.get_slice("@", 1)
		var tp := target(m)
		var pos: Vector3
		if map.has(n): pos = g.w.players[map[n]].global_position
		else: pos = g.w.obj_by_id[n].global_position
		var r := pos - tp
		var lim := float(a[2]) if a.size() > 2 else 1.0
		return absf(r.x) <= lim and absf(r.z) <= lim and r.y > -0.6 and r.y < 1.6
	if s.ends_with(".ground"):
		return g.w.players[map[s.get_slice(".", 0)]].grounded
	if s.ends_with(".dead"): return not g.w.players[map[s.get_slice(".", 0)]].alive
	if s.ends_with(".alive"): return g.w.players[map[s.get_slice(".", 0)]].alive
	if s.contains(".y>"): return g.w.players[map[s.get_slice(".", 0)]].global_position.y > float(s.get_slice(">", 1))
	if s.contains(".y<"): return g.w.players[map[s.get_slice(".", 0)]].global_position.y < float(s.get_slice("<", 1))
	if s == "finish": return g.finished
	if s.begins_with("!"): return not g.w.sig.get(s.substr(1), false)
	if not g.w.sig.has(s):
		fail = "没有信号 " + s; return true
	return g.w.sig[s]
