extends RefCounted
# 怪物生态。st：0 游荡/盘旋 1 攻击 2 附着/撤退 3 已进入舱内
const D := preload("res://src/data.gd")

# 船壳当成一根胶囊：返回船坐标里的点到船壳表面的距离（负数就是在壳里）
const HULL_R := 3.4
static func axis(l: Vector3) -> Vector3: return Vector3(0, 1.5, clampf(l.z, -9.0, 11.0))
static func hull_d(l: Vector3) -> float: return l.distance_to(axis(l)) - HULL_R
static func girth(rd: float) -> float: return rd * 1.35 # 模型比命中半径略大，按这个尺寸挡在船壳外
# 附着点贴着椭圆船壳，并避开上下灯炮的镜头
static func cling(l: Vector3, out: float) -> Vector3:
	var a := Vector2(l.x, l.y - 1.5)
	a = a.normalized() if a.length() > 0.05 else Vector2.RIGHT
	var z := clampf(l.z, -8.0, 8.0)
	if absf(a.y) > 0.5 and z > -8.5 and z < 1.0: a = Vector2(signf(a.x) if a.x != 0.0 else 1.0, 0.45 * signf(a.y)).normalized()
	return Vector3(a.x * (3.46 + out), 1.5 + a.y * (2.75 + out), z)
static func rad(m: Dictionary) -> float: return D.MOB[m.t].r * (1.5 if m.el else 1.0)
static func spawn(s, t: int, p: Vector3, el := false, qid := 0) -> int:
	if s.mobs.size() >= 32 and t not in D.BOSSES and t not in D.BIG and qid == 0: return -1
	p.y = maxf(p.y, s.w.h(p.x, p.z) + D.MOB[t].r + (0.0 if t in D.GROUND else 3.0))
	if t in D.GROUND: p.y = s.w.h(p.x, p.z) + D.MOB[t].r
	var id: int = s.next_id
	s.mobs[id] = {"t": t, "p": p, "yaw": s.rng.randf() * TAU, "hp": D.MOB[t].hp * (3.5 if el else 1.0), "el": el, "qid": qid, "stun": 0.0, "slow": 0.0, "dot": 0.0, "rec": 0.0, "mv": false, "st": 0, "cd": s.rng.randf_range(1, 4), "v": Vector3.ZERO, "off": Vector3.ZERO, "seen": 0.0, "home": p, "c2": s.rng.randf_range(4, 8), "grip": 0.0}
	s.next_id = s.next_id % 60000 + 1
	return id

static func pick(s, b: int, hostile: bool) -> int:
	var t: Dictionary = D.BIO[b].mob
	var sum := 0
	for k in t:
		if not (hostile and k in D.PASSIVE): sum += t[k]
	if sum == 0: return D.RAM
	var v: int = s.rng.randi() % sum
	for k in t:
		if hostile and k in D.PASSIVE: continue
		v -= t[k]
		if v < 0: return k
	return D.RAM

static func group(s, t: int, p: Vector3) -> void:
	var n: int = {D.NEEDLE: 4, D.SHADE: 3, D.SHOAL: 4, D.PUFF: 2, D.GUARD: 2, D.TICK: 4, D.DART: 2, D.LEECH: 3}.get(t, 1)
	for i in n: spawn(s, t, p + Vector3(i * 3.0, (i % 2) * 2.0, (i % 3) * 3.0))

static func wave(s, c: Vector3, n: int) -> void:
	var b: int = s.w.biome(c.x, c.z)
	for i in n:
		var a: float = s.rng.randf() * TAU
		var t := pick(s, b, true)
		if t in D.GROUND or t == D.ECHO: t = D.NEEDLE
		var id := spawn(s, t, c + Vector3(cos(a) * 50, s.rng.randf_range(6, 16), sin(a) * 50))
		if id >= 0: s.mobs[id].seen = 40.0

static func safe(s, p: Vector3) -> bool:
	for i in D.ST.size():
		if s.w.poi[s.w.kinds.st[i]].p.distance_to(p) < 130.0: return true
	for i in 7:
		if s.lit[i] >= 1.0 and s.beacon(i).distance_to(p) < 85.0: return true
	return false

static func explode(s, p: Vector3) -> void:
	s.ev("boom", p)
	var l: Vector3 = s.xf().affine_inverse() * p
	if absf(l.x) < 8.0 and absf(l.z) < 16.0 and absf(l.y - 1.4) < 8.0: s.hit_room(s.room_of(l.z), D.MOB[D.PUFF].dmg)
	for k in s.crew:
		if s.crew[k].out and s.crew[k].p.distance_to(p) < 7.0: s.hurt(k, 35.0)
	for id in s.mobs.keys():
		if s.mobs.has(id) and s.mobs[id].p.distance_to(p) < 8.0 and s.mobs[id].st != 3:
			s.damage(id, 45.0, -1)

# 开阔海域的巨型怪物：单独计时，不占小怪名额，从远处游来
static func giants(s, dt: float) -> void:
	if s.docked >= 0: return
	s.big_t -= dt
	if s.big_t > 0.0: return
	s.big_t = s.rng.randf_range(60, 110)
	var dg: int = D.BIO[s.w.biome(s.pos.x, s.pos.z)].d
	var n := 0
	for m in s.mobs.values(): if m.t in D.BIG or m.t in D.BOSSES: n += 1
	if n >= (2 if dg >= 4 else 1): return
	var a: float = s.rng.randf() * TAU
	var p: Vector3 = s.pos + Vector3(cos(a) * 165, s.rng.randf_range(4, 18), sin(a) * 165)
	if absf(p.x) > 1330 or absf(p.z) > 1330: return
	p.y = maxf(p.y, s.w.h(p.x, p.z) + 14.0)
	var tb: Dictionary = D.BIO[s.w.biome(p.x, p.z)].big
	var sum := 0
	for k in tb: sum += tb[k]
	var v: int = s.rng.randi() % sum
	var t: int = D.WHALE
	for k in tb:
		v -= tb[k]
		if v < 0: t = k; break
	if t not in D.PASSIVE and safe(s, s.pos): t = D.WHALE # 安全区附近只有温和的
	spawn(s, t, p)
	s.ev("big", [t, p])

# 中型怪物：自己的名额，不会被成群的小怪挤掉
static func mids(s, dt: float) -> void:
	if s.docked >= 0: return
	s.mid_t -= dt
	if s.mid_t > 0.0: return
	var dg: int = D.BIO[s.w.biome(s.pos.x, s.pos.z)].d
	s.mid_t = s.rng.randf_range(16, 26) * (1.0 if s.lights else 1.5)
	var room := 2 + ceili(dg * 0.5)
	for m in s.mobs.values(): if m.t in D.MID and m.qid == 0: room -= 1
	if room <= 0 or safe(s, s.pos): return
	var a: float = s.rng.randf() * TAU
	var p: Vector3 = s.pos + Vector3(cos(a) * 85, s.rng.randf_range(-6, 14), sin(a) * 85)
	if absf(p.x) > 1330 or absf(p.z) > 1330 or safe(s, p): return
	var tb: Dictionary = D.BIO[s.w.biome(p.x, p.z)].mid
	for i in mini(room, 1 + s.rng.randi() % 2):
		var v: int = s.rng.randi() % int(tb.values().reduce(func(x, y): return x + y))
		for k in tb:
			v -= tb[k]
			if v >= 0: continue
			var id := spawn(s, k, p + Vector3(i * 9.0, i * 3.0, 0))
			if id >= 0: s.mobs[id].mid = true
			break

static func director(s, dt: float) -> void:
	giants(s, dt)
	mids(s, dt)
	# 环境刷新：围绕船和远离船的潜水员
	s.spawn_t -= dt
	if s.spawn_t <= 0.0:
		var foc := [s.pos]
		for c in s.crew.values():
			if c.out and c.dead <= 0.0 and c.p.distance_to(s.pos) > 60.0: foc.append(c.p)
		var f: Vector3 = foc[s.rng.randi() % foc.size()]
		var b: int = s.w.biome(f.x, f.z)
		var dg: int = D.BIO[b].d
		s.spawn_t = s.rng.randf_range(9, 15) - dg * 1.2 + (0.0 if s.lights else 5.0) # 关灯安静得多
		var hos := 0
		var pas := 0
		for m in s.mobs.values():
			if m.t in D.BIG or m.has("mid"): continue
			if m.t in D.PASSIVE: pas += 1
			else: hos += 1
		var a: float = s.rng.randf() * TAU
		var p := f + Vector3(cos(a) * 80, s.rng.randf_range(-6, 14), sin(a) * 80)
		var pb: int = s.w.biome(p.x, p.z)
		var t := pick(s, pb, false)
		if t in D.PASSIVE:
			if pas < 6: group(s, t, p)
		elif s.docked < 0 and hos < 3 + dg * 2 + s.crew.size() and not safe(s, p) and not safe(s, f): group(s, t, p)
	# 地点守卫：靠近才出现，清掉后 8 分钟内不会再来
	if int(s.time) != int(s.time - dt) and s.docked < 0:
		for i in s.w.near_poi(s.pos.x, s.pos.z):
			var q: Dictionary = s.w.poi[i]
			if q.k in ["st", "beacon", "fac"] or s.guard_t.get(i, 0.0) > s.time or q.p.distance_to(s.pos) > 105.0: continue
			s.guard_t[i] = s.time + 480.0
			var n := 1 + int(q.d / 2.0)
			for k in n:
				var o: Vector3 = q.p + Vector3(s.rng.randf_range(-24, 24), 5, s.rng.randf_range(-24, 24))
				match q.k:
					"mine": spawn(s, D.GUARD, o)
					"cave":
						var u: float = s.rng.randf_range(-35, 35)
						var xz: Vector2 = s.w.cave_xz(q, u, s.w.cave_par(q, u).x)
						spawn(s, D.LURE, Vector3(xz.x, q.lv, xz.y))
					"wreck": spawn(s, D.SPIT if k == 0 and q.d > 1 else D.NEEDLE, o + Vector3(0, 8, 0))
					"fall": spawn(s, D.SHOAL, o + Vector3(0, 6, 0))
		for t in D.BOSS_AT:
			var hp: Vector2 = D.BOSS_AT[t]
			if s.P.boss.get(t, 0.0) > s.time or Vector2(s.pos.x, s.pos.z).distance_to(hp) > 130.0: continue
			var on := false
			for m in s.mobs.values():
				if m.t == t: on = true
			if not on:
				spawn(s, t, Vector3(hp.x, s.pos.y + 12.0, hp.y))
				s.ev("boss", t)

static func step(s, dt: float) -> void:
	_step(s, dt)
	# 被动声呐靠这个标记判断谁在动。房主自己不走网络解包，必须在这里更新
	for m in s.mobs.values(): m.mv = m.v.length() > 0.7 or m.st == 1
static func _step(s, dt: float) -> void:
	director(s, dt)
	for l in s.lures.duplicate():
		l[1] -= dt
		if l[1] <= 0.0: s.lures.erase(l)
	for q in s.shots.duplicate():
		q[2] -= dt
		if q[2] > 0.0: continue
		s.shots.erase(q)
		var l: Vector3 = s.xf().affine_inverse() * q[1]
		if q[3] < 0:
			if absf(l.x) < 6.5 and absf(l.z) < 15.0 and absf(l.y - 1.4) < 6.5: s.hit_room(s.room_of(l.z), D.MOB[q[4]].dmg)
		elif s.crew.has(q[3]) and s.crew[q[3]].out and s.crew[q[3]].p.distance_to(q[1]) < 3.2:
			s.hurt(q[3], 12.0)
			if q[4] == D.SPIT: s.crew[q[3]].psn = 6.0
			s.ev("bite", q[3])
	var x: Transform3D = s.xf()
	var inv := x.affine_inverse()
	var see: float = (115.0 if s.lights else (60.0 if s.turret_lit() else 36.0)) + absf(s.speed) * 2.0
	var ctr: Vector3 = s.pos + Vector3(0, 1.4, 0)
	var calm: bool = s.docked >= 0
	for id in s.mobs.keys():
		if not s.mobs.has(id): continue
		var m: Dictionary = s.mobs[id]
		m.cd -= dt
		m.c2 -= dt
		m.seen = maxf(0.0, m.seen - dt)
		var t: int = m.t
		var df: Dictionary = D.MOB[t]
		var dm: float = df.dmg * (1.5 if m.el else 1.0)
		var rd := rad(m)
		if m.dot > 0.0:
			m.dot -= dt
			s.damage(id, dt * 7.0, -1)
			if not s.mobs.has(id): continue
		m.slow = maxf(0.0, m.slow - dt)
		if m.stun > 0.0:
			m.stun -= dt
			m.v = Vector3.ZERO
			if m.st == 2 and t in D.LATCH: m.st = 0
			continue
		if m.st == 3:
			_inside(s, m, id, dt)
			continue
		# 最近的潜水员
		var bd := 1e9
		var nd := 1e9
		var tg := -1
		for k in s.crew:
			if s.crew[k].out and s.crew[k].dead <= 0.0:
				var q: float = m.p.distance_to(s.crew[k].p)
				nd = minf(nd, q)
				# 关掉手电，怪物要很近才发现你
				if q > (60.0 if s.crew[k].torch else 16.0) * (1.5 if s.crew[k].bleed > 0.0 else 1.0) and m.seen <= 0.0 and t not in D.BOSSES: continue
				if q < bd:
					bd = q
					tg = k
		var d: float = m.p.distance_to(ctr)
		if minf(d, nd) > ((210.0 if t not in D.BIG else 330.0) if m.qid == 0 else 260.0):
			s.mobs.erase(id)
			continue
		var aware: bool = (d < see or m.seen > 0.0) and not calm
		var goal := ctr
		var baited := false
		if t not in D.PASSIVE:
			for l in s.lures:
				if l[2] == "decoy" and m.p.distance_to(l[0]) < 110.0 and t not in D.BOSSES:
					goal = l[0]
					baited = true
				if l[2] == "flare" and m.p.distance_to(l[0]) < 32.0 and t not in D.BOSSES and m.st != 2:
					m.v += (m.p - l[0]).normalized() * dt * 26.0
		var want := Vector3.ZERO
		var sp := 5.0
		var lp: Vector3 = inv * m.p
		var touch: bool = hull_d(lp) < girth(rd) + 0.7 and not calm
		var ang: float = s.time * 0.3 + id
		var roam := Vector3(sin(ang), sin(ang * 0.7) * 0.15, cos(ang))
		if s.lights and not aware and not calm and d < 180.0 and t not in D.PASSIVE: roam += (ctr - m.p).normalized() * 0.7 # 灯光把远处的怪慢慢引过来
		if t in D.BIG and not aware and d > 95.0: roam += (ctr - m.p).normalized() * 0.8 # 巨兽在船附近的海域兜圈
		match t:
			D.RAM, D.RAY, D.TURT, D.SHADE, D.MAW, D.BURR, D.COLO, D.WHALE, D.GULP, D.BONE, D.SAW, D.NOX:
				var big := t in [D.RAY, D.COLO, D.WHALE, D.GULP, D.BONE]
				var pack := t == D.SHADE
				if t in D.PASSIVE and m.seen <= 0.0: aware = false
				if t == D.GULP: aware = (d < 26.0 + absf(s.speed) * 11.0 or m.seen > 0.0) and not calm # 只听动静
				if t == D.NOX:
					# 怕光：亮着灯就躲，灯一灭就扑
					var dark := -1
					var lit := Vector3.ZERO
					bd = 1e9
					for k in s.crew:
						var c: Dictionary = s.crew[k]
						if not c.out or c.dead > 0.0: continue
						var q: float = m.p.distance_to(c.p)
						if c.torch:
							if q < 30.0: lit = c.p
						elif q < 50.0 and q < bd: bd = q; dark = k
					if s.lights and s.ratio > 0.3 and d < 60.0: lit = ctr
					for l in s.lures: if l[2] == "flare" and m.p.distance_to(l[0]) < 45.0: lit = l[0]
					tg = dark
					aware = (not s.lights or s.ratio <= 0.3) and d < 95.0 and not calm
					if lit != Vector3.ZERO:
						aware = false
						baited = false
						m.st = 0
						want = m.p - lit
						sp = 12.0
					elif dark >= 0:
						goal = s.crew[dark].p
						aware = true
				if t == D.MAW and tg >= 0 and bd < 55.0 and not baited:
					goal = s.crew[tg].p
					aware = true
				if pack:
					aware = (d < 34.0 + absf(s.speed) * 9.0 or m.seen > 0.0) and not calm
					if tg >= 0 and bd < 45.0:
						goal = s.crew[tg].p
						aware = true
					if m.hp < 18.0 and not m.el:
						want = m.p - goal
						sp = 15.0
						if d > 90.0: s.mobs.erase(id); continue
						aware = false
				if m.st == 0:
					var o: Vector3 = m.p - goal
					var side: Vector3 = o.cross(Vector3.UP).normalized() * (1 if id % 2 else -1)
					var rr: float = 34.0 if big else (20.0 if pack else 26.0)
					if aware or baited:
						want = side + (-o.normalized() if o.length() > rr else o.normalized()) * 0.8
						want.y += clampf((goal.y + 6.0 - m.p.y) * 0.08, -0.6, 0.6)
						if t == D.BURR: want.y = clampf((goal.y - 15.0 - m.p.y) * 0.12, -0.9, 0.9)
						sp = (9.0 if t in D.BIG else 11.0) if big or pack else (7.0 if t == D.TURT else 9.0)
						if m.cd <= 0.0 and o.length() < rr + 14.0 and not baited:
							m.st = 1
							m.cd = 5.0
							m.off = Vector3(0, 1.4, s.rng.randf_range(-9, 8))
							s.ev("roar", m.p)
					elif want == Vector3.ZERO:
						want = roam
						sp = 4.5 if big else 3.0
				elif m.st == 1:
					var hunt: bool = (pack or t in [D.MAW, D.NOX]) and tg >= 0 and bd < 60.0
					want = (s.crew[tg].p if hunt else x * m.off) - m.p
					sp = (15.0 if t in D.BIG else 19.0) if big else (16.0 if pack else (13.0 if t == D.TURT else 21.0))
					if hunt: sp = 13.0
					if (hunt or m.c2 <= 0.0) and tg >= 0 and bd < rd * 0.85 + 2.0 and (t not in D.PASSIVE or m.seen > 0.0):
						_bite(s, m, tg, 15.0 if pack else dm)
						m.c2 = 2.5
						m.st = 2
						m.cd = 3.0
					elif touch:
						s.hit_room(s.room_of(lp.z), dm)
						if t == D.SAW: # 锯齿一次划开三道口子
							for i in 3:
								var li: int = s.room_of(lp.z) * 6 + s.rng.randi() % 6
								s.leaks[li] = minf(1.0, s.leaks[li] + 0.3)
						m.st = 2
						m.cd = 9.0 if t in D.BIG else 4.0
						m.v = (m.p - ctr).normalized() * 12.0 + Vector3(0, 5, 0)
					elif m.cd <= 0.0:
						m.st = 0
						m.cd = 4.0
				else:
					want = (m.p - ctr) + Vector3(0, 6 if t != D.BURR else -9, 0)
					if tg >= 0 and bd < 16.0: want = m.p - s.crew[tg].p
					sp = 9.0
					if m.cd <= 0.0:
						m.st = 0
						m.cd = s.rng.randf_range(4, 8) + (5.0 if t in D.BIG else 0.0)
			D.VEIL, D.EEL:
				if m.st == 2:
					if calm: m.st = 0
					m.p = x * m.off
					m.v = Vector3.ZERO
					m.yaw = s.yaw
					if m.cd <= 0.0:
						m.cd = 3.0
						var r: int = s.room_of(m.off.z)
						s.cond[r] = maxf(0.0, s.cond[r] - df.dmg)
						s.ev("drain")
				else:
					want = goal - m.p if aware or baited else roam
					if t == D.EEL and aware: want = x * Vector3(0, 1.5, 15) - m.p
					sp = (6.5 if t == D.VEIL else 11.0) if aware else 3.0
					if m.cd <= 0.0 and hull_d(lp) < (4.2 if t == D.VEIL else 5.0) and not calm and (t == D.VEIL or lp.z > 9.0):
						m.st = 2
						m.off = Vector3(signf(lp.x) * 1.6, 4.6, clampf(lp.z, 2.0, 9.0)) if t == D.VEIL else Vector3(0, 1.5, 14.6)
						s.ev("latch", t)
			D.NEEDLE:
				if tg >= 0 and bd < 60.0:
					want = s.crew[tg].p - m.p + Vector3(sin(s.time * 2 + id), cos(s.time * 1.7 + id), 0) * 2.0
					sp = 7.0
					if bd < rd * 0.85 + 1.4 and m.cd <= 0.0:
						m.cd = 1.6
						_bite(s, m, tg, dm)
				else:
					want = roam
					if m.cd < -60.0:
						s.mobs.erase(id)
						continue
			D.PUFF:
				want = (goal - m.p if (d < 70.0 and aware) or baited else roam)
				if tg >= 0 and bd < 25.0: want = s.crew[tg].p - m.p
				sp = 3.8
				if touch or bd < 3.2:
					s.mobs.erase(id)
					explode(s, m.p)
					continue
			D.SPIT, D.DART:
				var hunt := tg >= 0 and bd < 50.0
				var g: Vector3 = s.crew[tg].p if hunt else goal
				var gd: float = m.p.distance_to(g)
				if hunt or aware or baited:
					var o: Vector3 = (m.p - g).normalized()
					want = o.cross(Vector3.UP) * 0.7 + (o if gd < (18.0 if hunt else 28.0) else -o)
					sp = 7.0
					if m.cd <= 0.0 and gd < 48.0 and not baited:
						m.cd = 4.2 if t == D.SPIT else 2.4
						var fly: float = gd / (24.0 if t == D.SPIT else 44.0)
						var to: Vector3 = g if hunt else x * Vector3(0, 1.4, s.rng.randf_range(-9, 9))
						s.shots.append([m.p, to, fly, tg if hunt else -1, t])
						s.ev("spit", [m.p, to, fly, t])
				else: want = roam
			D.LURE:
				if m.st == 0:
					want = Vector3.ZERO
					m.v = Vector3.ZERO
					if bd < 16.0 or (d < 15.0 and not calm) or m.seen > 0.0:
						m.st = 1
						m.cd = 6.0
						s.ev("roar", m.p)
				elif m.st == 1:
					var hunt := tg >= 0 and bd < 45.0
					want = (s.crew[tg].p if hunt else ctr) - m.p
					sp = 15.0
					if hunt and bd < rd * 0.85 + 1.5:
						_bite(s, m, tg, dm)
						m.st = 2
						m.cd = 4.0
					elif touch:
						s.hit_room(s.room_of(lp.z), 12.0)
						m.st = 2
						m.cd = 4.0
					elif m.cd <= 0.0: m.st = 2; m.cd = 5.0
				else:
					want = m.home - m.p
					sp = 8.0
					if want.length() < 2.0: m.st = 0; m.seen = 0.0
					elif m.cd <= 0.0 and bd < 25.0: m.st = 1; m.cd = 5.0
			D.CRAWL:
				if m.st == 2:
					if calm: m.st = 0
					m.p = x * m.off
					m.v = Vector3.ZERO
					if m.cd <= 0.0:
						var r: int = s.room_of(m.off.z)
						s.hit_room(r, 9.0)
						m.st = 3
						m.cd = 2.0
						m.p = Vector3(signf(m.off.x) * 1.9, 0.35, clampf(m.off.z, -10.0, 9.0))
						s.ev("board", [r, t])
				else:
					want = goal - m.p if aware or baited else roam
					sp = 8.0 if aware else 3.0
					if touch and m.cd <= 0.0:
						m.st = 2
						m.cd = 6.0
						m.off = cling(lp, 0.35)
						s.ev("latch", t)
			D.GUARD:
				var far: float = m.p.distance_to(m.home)
				if tg >= 0 and bd < 30.0 and far < 48.0:
					want = s.crew[tg].p - m.p
					sp = 6.2
					if bd < rd * 0.85 + 2.0 and m.cd <= 0.0:
						m.cd = 1.8
						_bite(s, m, tg, dm)
				elif far > 6.0: want = m.home - m.p
				want.y = 0
			D.ZAP:
				var hunt := tg >= 0 and bd < 45.0
				var g: Vector3 = s.crew[tg].p if hunt else goal
				var gd: float = m.p.distance_to(g)
				if hunt or aware or baited:
					var o: Vector3 = (m.p - g).normalized()
					want = o.cross(Vector3.UP) * 0.9 + (o if gd < (7.0 if hunt else 12.0) else -o)
					sp = 9.0
					if m.cd <= 0.0 and gd < (10.0 if hunt else 18.0) and not baited:
						m.cd = 6.5
						s.ev("zap", m.p)
						if d < 21.0 and not calm:
							s.emp = maxf(s.emp, 1.8)
							s.hit_room(s.rng.randi() % 4, dm * 0.6)
						for k in s.crew:
							if s.crew[k].out and s.crew[k].p.distance_to(m.p) < 10.5: s.hurt(k, dm)
				else: want = roam
			D.INK:
				if m.hp < df.hp * (3.5 if m.el else 1.0) * 0.6 and m.c2 <= 0.0:
					m.c2 = 14.0
					m.st = 2
					m.cd = 3.5
					s.ev("ink", m.p)
				if m.st == 2:
					want = m.p - (s.crew[tg].p if tg >= 0 else ctr)
					sp = 11.0
					if m.cd <= 0.0: m.st = 0
				elif tg >= 0 and bd < 45.0:
					want = s.crew[tg].p - m.p
					sp = 7.5
					if bd < rd * 0.85 + 1.8 and m.cd <= 0.0:
						m.cd = 2.6
						_bite(s, m, tg, dm)
						s.ev("grab", tg)
				elif aware or baited:
					want = goal - m.p if d > 12.0 else roam
					sp = 7.0
					if d < 18.0 and m.cd <= 0.0 and not calm:
						m.cd = 11.0
						s.ev("ink", ctr + (m.p - ctr).normalized() * 5.0)
						s.cond[0] = maxf(0.0, s.cond[0] - 5.0)
				else: want = roam
			D.TICK:
				if m.st == 2:
					if calm: m.st = 0
					m.p = x * m.off
					m.v = Vector3.ZERO
					if m.cd <= 0.0:
						m.cd = 5.0
						var i: int = s.room_of(m.off.z) * 6 + s.rng.randi() % 6
						s.leaks[i] = minf(1.0, s.leaks[i] + 0.16)
						s.hull = maxf(0.0, s.hull - 0.8)
						s.ev("drain")
				else:
					want = goal - m.p if aware or baited else roam
					sp = 9.0 if aware else 3.0
					if tg >= 0 and bd < 14.0:
						want = s.crew[tg].p - m.p
						if bd < 2.2 and m.cd <= 0.0:
							m.cd = 1.8
							_bite(s, m, tg, dm)
					elif touch and m.cd <= 0.0:
						m.st = 2
						m.cd = 4.0
						m.off = cling(lp, 0.3)
						s.ev("latch", t)
			D.LEECH:
				var rm: int = s.room_of(clampf(lp.z, -10.0, 9.0))
				if m.st == 2:
					if calm: m.st = 0
					m.p = x * m.off
					m.v = Vector3.ZERO
					rm = s.room_of(m.off.z)
					var hole := false
					for i in 6: if s.leaks[rm * 6 + i] > 0.05: hole = true
					if m.cd <= 0.0 and not hole: # 没有现成的口子，就慢慢钻一个
						s.leaks[rm * 6 + s.rng.randi() % 6] = 0.3
						hole = true
						m.cd = 1.5
					elif m.cd <= 0.0 or (hole and m.cd < 7.0):
						m.st = 3
						m.cd = 1.5
						m.p = Vector3(signf(m.off.x) * 1.9, 0.35, clampf(m.off.z, -10.0, 9.0))
						s.ev("board", [rm, t])
				else:
					want = goal - m.p if aware or baited else roam
					sp = 8.0 if aware else 3.0
					if tg >= 0 and bd < 18.0:
						want = s.crew[tg].p - m.p
						if bd < 2.2 and m.cd <= 0.0:
							m.cd = 1.8
							_bite(s, m, tg, dm)
					elif touch and m.cd <= 0.0:
						m.st = 2
						m.cd = 11.0
						m.off = cling(lp, 0.25)
						s.ev("latch", t)
			D.SQUID:
				if m.st == 2:
					if calm: m.st = 0
					m.p = x * m.off
					m.v = Vector3.ZERO
					m.yaw = s.yaw
					if m.c2 <= 0.0:
						m.c2 = 4.0
						s.hit_room(s.rng.randi() % 4, dm)
						s.ev("drain")
					if m.cd <= 0.0 or m.hp < m.grip: # 疼了或累了就松手
						m.st = 1
						m.cd = 14.0
						m.v = x.basis * Vector3(0, 10, 6)
						m.rec = 1.2
						s.ev("loose")
				elif m.st == 1: # 松手后退开一阵
					want = m.p - ctr
					sp = 8.0 if d < 90.0 else 2.0
					if m.cd <= 0.0: m.st = 0
				else:
					want = goal - m.p if aware or baited else roam
					sp = 10.0 if aware else 4.0
					if tg >= 0 and bd < 14.0 and m.c2 <= 0.0:
						want = s.crew[tg].p - m.p
						if bd < gap(rd) + 1.5:
							m.c2 = 4.0
							_bite(s, m, tg, 14.0)
					elif touch and m.cd <= 0.0:
						m.st = 2
						m.cd = 24.0
						m.c2 = 3.0
						m.grip = m.hp - 110.0
						m.off = Vector3(0, 7.4, 8.0)
						s.ev("latch", t)
			D.ECHO:
				want = roam
				if d < 26.0: want = m.p - ctr
				elif d < 110.0: want += (ctr - m.p).normalized() * 0.5
				sp = 3.5
			D.NEST:
				m.v = Vector3.ZERO
				if m.cd <= 0.0 and minf(d, nd) < 75.0:
					m.cd = 12.0
					if s.mobs.size() < 24:
						for i in 2:
							var nid := spawn(s, D.NEEDLE if nd < 60.0 else D.TICK, m.p + Vector3(i * 2 - 1, 5, 0))
							if nid >= 0: s.mobs[nid].seen = 20.0
			D.SHOAL:
				want = roam
				if bd < 14.0 or d < 24.0:
					want = m.p - (s.crew[tg].p if tg >= 0 and bd < 14.0 else ctr)
					sp = 9.0
			D.BELL:
				var g := ctr + Vector3(0, 14, 0)
				if tg >= 0 and bd < 40.0: g = s.crew[tg].p + Vector3(0, 10, 0)
				want = g - m.p if m.p.distance_to(g) > 22.0 else roam
				sp = 5.0
				if m.cd <= 0.0 and minf(d, bd) < 60.0 and not calm:
					m.cd = 11.0
					s.ev("pulse", m.p)
					if d < 60.0:
						s.emp = 4.0
						s.hit_room(s.rng.randi() % 4, df.dmg)
					for k in s.crew:
						if s.crew[k].out and s.crew[k].p.distance_to(m.p) < 30.0: s.hurt(k, 18.0)
				if m.c2 <= 0.0:
					m.c2 = 14.0
					if s.mobs.size() < 20: group(s, D.NEEDLE if tg >= 0 else D.PUFF, m.p + Vector3(6, -4, 0))
			D.WYRM:
				var g: float = s.w.h(m.p.x, m.p.z)
				if m.st == 0: # 在岩层里潜行
					var gp := goal
					if tg >= 0 and bd < 60.0: gp = s.crew[tg].p
					want = gp - m.p
					want.y = 0
					sp = 13.0
					m.p.y = g - 7.0
					if want.length() < 10.0 and m.cd <= 0.0 and not calm:
						m.st = 1
						m.cd = 2.6
						m.v = Vector3(0, clampf(goal.y - g + 12.0, 16.0, 46.0), 0)
						s.ev("roar", m.p)
				elif m.st == 1:
					m.v.y -= 16.0 * dt
					m.p += m.v * dt
					if touch and m.c2 <= 0.0:
						m.c2 = 2.5
						s.hit_room(s.room_of(lp.z), dm)
					if bd < 6.0 and m.c2 <= 0.0:
						m.c2 = 2.5
						s.hurt(tg, 30.0)
						s.ev("bite", tg)
					if m.p.y < g + 1.0 and m.v.y < 0.0:
						m.st = 2
						m.cd = 5.0
				else: # 搁在地面喘息，是输出窗口
					m.v = Vector3.ZERO
					m.p.y = g + 2.5
					if m.cd <= 0.0:
						m.st = 0
						m.cd = s.rng.randf_range(3, 6)
		if (t == D.WYRM and m.st != 0) or (m.st == 2 and t in D.LATCH) or m.st == 3 or t == D.NEST: continue
		if m.rec > 0.0: m.rec -= dt # 咬完被弹开，露出空档
		else: m.v = m.v.lerp(want.normalized() * sp if want != Vector3.ZERO else Vector3.ZERO, minf(1.0, dt * (2.4 if m.st == 1 else 1.4)))
		m.p += m.v * dt * (0.4 if m.slow > 0.0 else 1.0)
		if t != D.WYRM: _solid(s, m, id, rd)
		if t == D.WYRM: m.p.y = s.w.h(m.p.x, m.p.z) - 7.0
		elif t == D.GUARD: m.p.y = s.w.h(m.p.x, m.p.z) + df.r
		else:
			var g: float = s.w.h(m.p.x, m.p.z) + df.r
			if m.p.y < g: m.p.y = lerpf(m.p.y, g, minf(1.0, dt * 8.0))
			var l: Vector2 = s.w.lid(m.p.x, m.p.z)
			if l.x < 1e5 and m.p.y > l.x - df.r and m.p.y < l.y + df.r: m.p.y += (-1.0 if m.p.y < (l.x + l.y) * 0.5 else 1.0) * dt * 14.0
			m.p.y = minf(m.p.y, 24.0)
			if t != D.LURE or m.st != 0:
				if df.r < 3.0: m.p = s.w.push(m.p, df.r * 0.7)
		if t != D.WYRM: _off_hull(s, m, x, inv, rd)
		if m.v.length() > 0.5: m.yaw = lerp_angle(m.yaw, atan2(-m.v.x, -m.v.z), minf(1.0, dt * 5.0))

# 咬一口后弹开，不会贴在人身上
static func _bite(s, m: Dictionary, k: int, d: float) -> void:
	var o: Vector3 = m.p - s.crew[k].p
	s.hurt(k, d)
	s.ev("bite", k)
	m.v = (o.normalized() if o.length() > 0.05 else Vector3.BACK) * 9.0 + Vector3(0, 1.0, 0)
	m.rec = 0.6
	if m.t not in [D.VEIL, D.INK, D.SQUID]: s.bleed(k, 6.0 + d * 0.7)
# 谁都不能钻进船壳：以前大怪的身子会插进船舱，舱里看出去就是一块块黑影
static func _off_hull(s, m: Dictionary, x: Transform3D, inv: Transform3D, rd: float) -> void:
	var l: Vector3 = inv * m.p
	var mn := girth(rd)
	if hull_d(l) >= mn: return
	var c := axis(l)
	var o := l - c
	o = o.normalized() if o.length() > 0.05 else Vector3.UP
	m.p = x * (c + o * (HULL_R + mn))
# 怪物是实体：不能穿过潜水员，也不会互相叠在一起
static func gap(r: float) -> float: return minf(r, 5.0) * 0.85 + 0.8
static func _solid(s, m: Dictionary, id: int, rd: float) -> void:
	for k in s.crew:
		var c: Dictionary = s.crew[k]
		if not c.out or c.dead > 0.0: continue
		var o: Vector3 = m.p - c.p
		var mn := gap(rd)
		if o.length() < mn: m.p = c.p + (o.normalized() if o.length() > 0.05 else Vector3.BACK) * mn
	for j in s.mobs:
		if j <= id or s.mobs[j].st in [2, 3]: continue
		var o: Vector3 = m.p - s.mobs[j].p
		var mn := (rd + rad(s.mobs[j])) * 0.6
		if o.length_squared() < mn * mn and o.length() > 0.01: m.p += o.normalized() * (mn - o.length()) * 0.3

# 撬壳蟹、钻舱蛭在舱里：追最近的船员，关着的舱门挡得住它
static func _inside(s, m: Dictionary, _id: int, dt: float) -> void:
	var room: int = s.room_of(m.p.z)
	var lo := room
	var hi := room
	while lo > 0 and s.doors[lo - 1]: lo -= 1
	while hi < 3 and s.doors[hi]: hi += 1
	var bd := 1e9
	var tg := -1
	for k in s.crew:
		var c: Dictionary = s.crew[k]
		if c.out or c.dead > 0.0 or s.in_hall(c.p): continue
		var r: int = s.room_of(c.p.z)
		if r < lo or r > hi: continue
		var q: float = m.p.distance_to(c.p)
		if q < bd:
			bd = q
			tg = k
	var want := Vector3.ZERO
	if tg >= 0:
		var c: Dictionary = s.crew[tg]
		want = c.p - m.p
		if s.room_of(c.p.z) != room and absf(m.p.x) > 0.5: want = Vector3(-m.p.x * 3.0, 0, signf(want.z) * 0.6)
		if bd < 1.5:
			want = Vector3.ZERO
			if m.cd <= 0.0:
				m.cd = 1.3
				s.hurt(tg, D.MOB[m.t].dmg)
				s.ev("bite", tg)
	elif m.cd <= 0.0:
		m.cd = 2.0
		s.cond[room] = maxf(0.0, s.cond[room] - 4.0)
		s.ev("drain")
	want.y = 0
	m.v = want.normalized() * 2.1 if want != Vector3.ZERO else Vector3.ZERO
	m.p += m.v * dt
	m.p.x = clampf(m.p.x, -2.0, 2.0)
	m.p.z = clampf(m.p.z, s.ROOM_Z[lo] + 0.5, s.ROOM_Z[hi + 1] - 0.5)
	m.p.y = 0.35
	if m.v.length() > 0.1: m.yaw = atan2(-m.v.x, -m.v.z)
