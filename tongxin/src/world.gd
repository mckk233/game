extends Node
# 一局游戏的世界：房主跑规则并广播，其他手机播放
const C := preload("res://src/c.gd")
const Ents := preload("res://src/ents.gd")
const Foe := preload("res://src/foe.gd")
const Hero := preload("res://src/hero.gd")
const View := preload("res://src/view.gd")
const Levels := preload("res://src/levels.gd")
signal over
var m                    # 主程序（发消息、音效、界面）
var host := true
var lite := false        # 测试时不建画面
var idx := 0
var sd := 0
var L                    # 关卡数据
var root2d := Node2D.new()
var root3d: Node3D
var view
var ents := {}
var heroes := {}
var ch := {}
var hazards := []
var pools := []
var winds := []
var drums := []
var hooks := []
var strik := []
var emits := []
var mirrors := []
var recvs := []
var pj := {}             # 飞行物
var pjn := 0
var nid := 5000
var me = null
var time := 0.0
var tick_n := 0
var cp := Vector2.ZERO
var xp := 0
var got := {}            # 残页
var kills := 0
var falls := 0
var out := []
var laters := []
var respawn := {}
var allt := 0.0
var mode := 0            # 0 自由 1 经典
var diff := 1            # 0 轻松 1 普通 2 困难
var done := false
var off := 0.0           # 客户端：房主时钟差
var got_off := false
var iv := {}             # 房主：玩家无敌时间
var beams := []
var god := false
var rr := 0
var bossid := -1
var np := 1              # 开局人数，决定影子血量
const STRIK := ["lever", "bell", "brazier", "vine", "crack", "turret", "hang", "keg", "box", "crate"]

func setup(main, i: int, seed_: int, h: bool, opt := {}) -> void:
	m = main
	idx = i
	sd = seed_
	host = h
	mode = opt.get("mode", 0)
	diff = opt.get("diff", 1)
	lite = opt.get("lite", false)
	_make(Levels.build(i, seed_))
func setup_custom(l, lt := false) -> void: # 测试单个房间
	host = true
	lite = lt
	_make(l)
func _make(l) -> void:
	L = l
	cp = L.spawn
	root2d.process_mode = Node.PROCESS_MODE_ALWAYS # 暂停时刚体留在原地（否则引擎会拆掉再装，绳子和跷跷板会出问题）
	add_child(root2d)
	view = View.new()
	view.w = self
	view.lite = lite
	root3d = view
	add_child(view)
	view.start(L)
	_terrain()
	for k in L.ents.size(): _add(k, L.ents[k])
func _terrain() -> void:
	var done_ := {}
	var bs := {}
	var ks: Array = L.cells.keys()
	ks.sort()
	for c in ks:
		if done_.has(c): continue
		var mt := 4 if L.cells[c] == 4 else 1
		var wd := 1
		while L.cells.has(c + Vector2i(wd, 0)) and not done_.has(c + Vector2i(wd, 0)) and (4 if L.cells[c + Vector2i(wd, 0)] == 4 else 1) == mt: wd += 1
		var hh := 1
		var ok := true
		while ok:
			for q in wd:
				var cc: Vector2i = c + Vector2i(q, hh)
				if not L.cells.has(cc) or done_.has(cc) or (4 if L.cells[cc] == 4 else 1) != mt: ok = false; break
			if ok: hh += 1
		for q in wd: for r in hh: done_[c + Vector2i(q, r)] = 1
		if not bs.has(mt):
			var b := StaticBody2D.new()
			b.collision_layer = C.L_SOLID
			b.collision_mask = 0
			if mt == 4:
				b.set_meta("ice", 1)
				b.physics_material_override = PhysicsMaterial.new()
				b.physics_material_override.friction = 0.08
			root2d.add_child(b)
			bs[mt] = b
		var s := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(wd, hh) * C.S
		s.shape = rs
		s.position = C.px(Vector2(c.x + wd / 2.0, c.y + hh / 2.0))
		bs[mt].add_child(s)
	for sl in L.slopes:
		var cs := CollisionPolygon2D.new()
		var lo: float = minf(sl[1], sl[3])
		cs.polygon = PackedVector2Array([C.px(Vector2(sl[0], sl[1])), C.px(Vector2(sl[2], sl[3])), C.px(Vector2(sl[2], lo - 1)), C.px(Vector2(sl[0], lo - 1))])
		bs[1].add_child(cs)
func _add(id: int, d: Dictionary):
	var e = Foe.new() if d.t == "foe" else Ents.make(d.t)
	e.id = id
	e.t = d.t
	e.d = d.duplicate()
	e.w = self
	e.pos = Vector2(d.x, d.y)
	ents[id] = e
	e.setup()
	if d.t in STRIK: strik.append(e)
	match d.t:
		"emit": emits.append(e)
		"mirror": mirrors.append(e)
		"recv": recvs.append(e)
	if d.get("boss", false) and d.t == "foe": bossid = id
	return e
func _del(id: int) -> void:
	var e = ents.get(id)
	if e == null: return
	ents.erase(id)
	strik.erase(e)
	hazards.erase(e)
	e.free_()
func add_hero(slot: int, nick: String, local: bool, skills: Dictionary, h: int, p = null):
	var o := Hero.new()
	o.nick = nick
	o.local = local
	o.skills = skills
	o.hero = h
	root2d.add_child(o)
	o.setup(self, slot, (cp + Vector2(0.9 * slot - 0.9, 0.05)) if p == null else p)
	for i in 3: o.hps[i] = o.mhp()
	heroes[slot] = o
	if local: me = o
	return o
func del_hero(slot: int) -> void:
	if heroes.has(slot):
		heroes[slot].free_()
		heroes.erase(slot)

# ---------- 每帧 ----------
static func now() -> float: return Time.get_ticks_msec() / 1000.0 * Engine.time_scale # 测试会加速
func _physics_process(dt: float) -> void:
	if L == null: return
	tick_n += 1
	if host: time += dt
	else:
		var tt := now() + off - 0.11
		if got_off: time = maxf(time, tt) if tt > time - 0.5 else tt
		else: time += dt
		_interp()
	for e in ents.values():
		if absf(e.pos.x - (me.pos().x if me else 0.0)) < 40 or host or e.t in ["chase", "arena"]: e.frame(dt)
	if host:
		for e in ents.values():
			if ents.has(e.id): e.tick(dt)
		_life(dt)
	for h in heroes.values():
		if h.local: h.tick(dt)
		else: h.remote(dt)
	if host:
		_forces()
		for i in range(laters.size() - 1, -1, -1):
			laters[i][0] -= dt
			if laters[i][0] <= 0:
				var f: Callable = laters[i][1]
				laters.remove_at(i)
				f.call()
	_shots(dt)
	if tick_n % 2 == 0 and not emits.is_empty(): _beams()
	for h in heroes.values(): h.frame(dt)
	if host and not out.is_empty():
		if m: m.send_ev(out)
		out = []
func _forces() -> void: # 人的重量、推力、搬运
	for e in ents.values():
		if "lev" in e: e.lev = -1
	for h in heroes.values():
		if h.dead or h.off: continue
		if h.floor_id >= 0:
			var e = ents.get(h.floor_id)
			if e and "mass" in e and e.lev < 0: e.body.apply_force(Vector2(0, C.PMASS * C.GRAV * C.S), h.position - e.body.position)
		if h.push_id >= 0:
			var e = ents.get(h.push_id)
			if e and "mass" in e and e.lev < 0 and e.mass < 30:
				var k := 1.0 if e.mass < 9 else (0.6 if h.hero == 2 else 0.25)
				if C.mt(e.body.linear_velocity).x * h.push_dir < 3.4 * k:
					e.body.apply_central_force(Vector2(h.push_dir * e.mass * (C.GRAV * 0.75 + 34.0 * k) * C.S, 0))
		if h.lev >= 0:
			var e = ents.get(h.lev)
			if e and "lev" in e and e.lev < 0 and e.movable() and h.floor_id != e.id:
				e.lev = h.slot
				e.lev_to = h.lev_to
func _life(dt: float) -> void:
	var n := 0
	var al := 0
	for h in heroes.values():
		if h.off: continue
		n += 1
		if not h.dead: al += 1
	if n > 0 and al == 0:
		allt += dt
		if allt > 1.8:
			allt = 0
			for h in heroes.values(): _revive(h, true)
			ev(["msg", "灯又亮了，从灯台再来一次"])
		return
	allt = 0
	for h in heroes.values():
		if h.dead and not h.off:
			respawn[h.slot] = respawn.get(h.slot, 0.0) + dt * (2.0 if h.sk("soul") else 1.0)
			if respawn[h.slot] > 9.0: _revive(h, false)
func _revive(h, all: bool) -> void:
	respawn[h.slot] = 0.0
	for i in 3: if h.hps[i] <= 0 or all: h.hps[i] = maxf(h.hps[i], h.mhp() * (0.6 if not all else 1.0))
	ev(["rev", h.slot, cp.x + 0.7 * h.slot - 0.7, cp.y + 0.1, h.hps.duplicate()])
	iv[h.slot] = time + 2.0

# ---------- 事件：房主广播，所有手机执行 ----------
func ev(a: Array) -> void:
	if not host: return
	out.append(a)
	run_ev(a)
func run_ev(a: Array) -> void:
	match a[0]:
		"st":
			var e = ents.get(a[1])
			if e:
				var o: int = e.st
				e.st = a[2]
				e.on_st(o)
		"sp": _add(a[1], a[2])
		"rm":
			var e = ents.get(a[1])
			if e:
				match a[2]:
					"die":
						view.burst(e.pos + Vector2(0, 0.7), Color("8060d0"), 40 if e.boss else 18)
						sfx("die", e.pos)
						if e.boss: view.shake(0.8); sfx("bossdie", e.pos)
					"pop", "x", "old": view.burst(e.pos, C.HCOL[0], 12); sfx("poof", e.pos)
					"burn": view.burst(e.pos, Color("ff9040"), 14)
			_del(a[1])
		"pj": pj[a[1]] = {"k": a[2], "p": Vector2(a[3], a[4]), "v": Vector2(a[5], a[6]), "o": a[7], "d": a[8], "age": 0.0, "fire": a[8].get("fire", false), "vis": view.shot(a[2], a[8].get("fire", false), a[7])}
		"pr":
			var q = pj.get(a[1])
			if q:
				q.p = Vector2(a[2], a[3])
				q.v = Vector2(a[4], a[5])
				q.o = a[6]
				q.d = a[7]
				q.age = 0.0
				view.ringfx(q.p, C.HCOL[2])
				sfx("clang", q.p)
		"px": _end_shot(a[1], Vector2(a[2], a[3]))
		"hp":
			var h = heroes.get(a[1])
			if h:
				var lost: float = h.hps[a[2]] - a[3]
				h.hps[a[2]] = a[3]
				if lost > 0:
					h.hurt_t = maxf(h.hurt_t, 0.2)
					view.burst(h.mid(), Color("ff5a4a"), 8)
					sfx("hurt", h.pos())
					if h.local: view.shake(0.25); if m: m.hurt_flash()
				elif lost < 0 and h.local: sfx("heal", h.pos())
		"kb":
			var h = heroes.get(a[1])
			if h and h.local:
				h.knock(Vector2(a[2], a[3]))
				h.inv = 0.7
		"dead":
			var h = heroes.get(a[1])
			if h:
				h.drop_all()
				h.dead = true
				view.burst(h.mid(), C.HCOL[h.hero], 30)
				sfx("down", h.pos())
		"rev":
			var h = heroes.get(a[1])
			if h:
				h.hps = a[4].duplicate()
				h.dead = false
				h.inv = 2.0
				h.warp(Vector2(a[2], a[3]))
				view.burst(h.mid(), C.HCOL[h.hero], 30)
				sfx("revive", h.pos())
		"sw":
			var h = heroes.get(a[1])
			if h:
				h.drop_all()
				h.look_as(a[2])
				view.burst(h.mid(), C.HCOL[a[2]], 16)
				sfx("switch", h.pos())
		"tp":
			var h = heroes.get(a[1])
			if h: h.warp(Vector2(a[2], a[3])); view.burst(h.mid(), C.HCOL[h.hero], 20)
		"fhp":
			var e = ents.get(a[1])
			if e:
				e.hp = a[2]
				e.flash = 1.0
				view.burst(Vector2(a[4], a[5]), Color("fff0c0"), 5)
				view.num(Vector2(a[4], a[5]), int(a[3]))
				sfx("hit", e.pos)
		"fx": _fx(a[1], Vector2(a[2], a[3]), a[4])
		"xp":
			xp = a[1]
		"mel":
			var h = heroes.get(a[1])
			if h and not h.local:
				h.combo = a[2]
				h.atk = 1.0
				sfx("swing", h.pos())
		"drum":
			var e = ents.get(a[1])
			if e and not a[2] == (me.slot if me else -1): e.hit()
		"msg": if m: m.toast(a[1])
		"scr":
			got[a[1]] = 1
			if m: m.toast("找到画卷残页！")
		"cp": cp = Vector2(a[1], a[2])
		"done":
			done = true
			if m: m.level_done(a[1])
func _fx(k: String, p: Vector2, arg) -> void:
	match k:
		"slam": view.shake(0.45); view.dust(p, 14); view.ringfx(p, Color("ffd0a0")); sfx("slam", p)
		"clang", "block": view.burst(p, Color("ffe0a0"), 8); sfx("clang", p)
		"dust": view.debris(p, Color("a08a70"), 4); sfx("chip", p)
		"leaf": view.debris(p, Color("5d9a48"), 5); sfx("chip", p)
		"door": sfx("door", p)
		"snap": sfx("snap", p)
		"bad": sfx("no", p)
		"boom": view.boom(p, arg if arg else 2.5); view.shake(0.5); sfx("boom", p)
		"warn": view.warn(p, arg)
		"pillar": view.pillar(p); sfx("jet", p)
		"splash": view.splash(p); sfx("splash", p)
		"bubble": view.burst(p + Vector2(0, 0.4), Color("a0c0ff"), 3)
		"poof": view.burst(p, Color("7a5ac0"), 24); sfx("poof", p)
		"quake": view.ringfx(p, C.HCOL[2]); view.shake(0.4); view.dust(p, 16); sfx("slam", p)
		"no": sfx("no", p); view.burst(p, Color("808090"), 6)
func fx(k: String, p: Vector2, arg = null, net := false) -> void:
	if net: ev(["fx", k, p.x, p.y, arg])
	else: _fx(k, p, arg)
func sfx(n: String, p: Vector2, pitch := 1.0) -> void:
	if m and not lite: m.sound(n, p, pitch)
func later(t: float, f: Callable) -> void: laters.append([t, f])
func spawn(d: Dictionary) -> int:
	nid += 1
	if d.t == "foe": d["np"] = np
	ev(["sp", nid, d])
	return nid
func talk(e) -> void: if m: m.talk(e.t, e.d)
func arena_state(e) -> void:
	if m: m.arena(e.st, e.d.get("boss", ""))

# ---------- 玩家动作：其他手机发来，房主裁定 ----------
func act(a: Array) -> void:
	if host: do_act(me.slot, a)
	else: m.send_act(a)
func do_act(slot: int, a: Array) -> void:
	var h = heroes.get(slot)
	if h == null or done: return
	if h.dead and a[0] != "regroup": return
	match a[0]:
		"sw":
			var to: int = a[1]
			if to < 0 or to > 2 or to == h.hero or h.hps[to] <= 0: return
			if mode == 1:
				for o in heroes.values():
					if o != h and o.hero == to and not o.off:
						if slot == me.slot and m: m.toast("%s正在用%s" % [o.nick, C.HERO[to]])
						return
			ev(["sw", slot, to])
		"box": conjure(h, "box", Vector2(a[1], a[2]), clampf(a[3], 0.8, 2.0), 0.0)
		"plank":
			var p := Vector2(a[1], a[2])
			var q := Vector2(a[3], a[4])
			var ml := 9.0 if h.sk("long") else 7.0
			var d := (q - p)
			var ln := clampf(d.length(), 1.6, ml)
			if d.length() < 0.1: return
			q = p + d.normalized() * ln
			var an := d.angle()
			if absf(an) > PI / 2: an = wrapf(an + PI, -PI, PI)
			conjure(h, "plank", (p + q) / 2, ln, an)
		"lamp": if h.sk("lamp"): conjure(h, "lamp", Vector2(a[1], a[2]), 1.7, 0.0)
		"shot":
			var v := Vector2(a[3], a[4]).limit_length(29)
			var d := {"dmg": 9.0 + v.length() * 0.55, "g": 12.0, "fire": h.sk("fire"), "ice": h.sk("ice")}
			shoot("arrow", Vector2(a[1], a[2]), v, slot, d)
			if h.sk("twin") and a[5] == 1: shoot("arrow", Vector2(a[1], a[2] + 0.12), v.rotated(0.07), slot, d)
		"melee": melee(h, a[1], a[2])
		"use":
			var e = ents.get(a[1])
			if e and e.usable() and e.pos.distance_to(h.mid()) < 3.2: e.use(slot)
		"hz":
			if iv.get(slot, 0.0) > time: return
			if a[2] == "fall" or a[2] == "pool": falls += 1
			harm(h, float(a[1]))
		"drum": ev(["drum", a[1], slot])
		"rushhit":
			var e = ents.get(a[1])
			if e == null: return
			if e.t == "foe": damage_foe(e, 22.0 * (1.5 if h.sk("blade") else 1.0), Vector2(h.face * 9, 5), slot, "rush")
			elif e.has_method("strike"):
				e.strike("ram", Vector2(a[2], a[3]), slot)
				if "mass" in e: kick(e.id, Vector2(h.face * (9.0 if e.mass < 10 else 5.0), 2))
		"quake":
			ev(["fx", "quake", h.pos().x, h.pos().y, null])
			for f in foes(): if f.pos.distance_to(h.pos()) < 3.2: damage_foe(f, 20, Vector2(signf(f.pos.x - h.pos().x) * 5, 7), slot, "quake")
		"regroup":
			if h.dead: return
			ev(["tp", slot, cp.x, cp.y + 0.1])
func act_rush(h) -> void: # 冲撞途中撞到什么（本机判断，报给房主）
	var r := Rect2(h.pos().x + (0.0 if h.face > 0 else -1.1), h.pos().y, 1.1, 1.5)
	for e in ents.values():
		if h.rush_hit.has(e.id): continue
		var hitp: Vector2 = h.mid() + Vector2(h.face * 0.8, 0)
		var ok := false
		if e.t == "foe": ok = r.intersects(e.rect())
		elif "mass" in e: ok = r.intersects(e.rect()) and e.t in ["crate", "keg", "box", "ball", "hang"]
		elif e.t in ["crack", "vine", "turret", "bell", "lever"]: ok = absf(e.pos.x - hitp.x) < float(e.d.get("w", 0.8)) / 2.0 + 0.3 and e.st == 0 and h.pos().y > e.pos.y - 2.2 and h.pos().y < e.pos.y + 3.0
		if ok:
			h.rush_hit[e.id] = 1
			act(["rushhit", e.id, hitp.x, hitp.y])
func conjure(h, k: String, p: Vector2, s: float, an: float) -> void:
	if p.distance_to(h.mid()) > 13: return
	var sz := Vector2(s, s)
	if k == "plank": sz = Vector2(s, 0.3)
	elif k == "lamp": sz = Vector2(1.7, 1.0)
	var spc := root2d.get_world_2d().direct_space_state
	var ok := false
	for i in 7:
		var q := PhysicsShapeQueryParameters2D.new()
		var rs := RectangleShape2D.new()
		rs.size = sz * C.S * 0.94
		q.shape = rs
		q.transform = Transform2D(-an, C.px(p))
		q.collision_mask = C.L_SOLID | C.L_RIGID | C.L_HAT
		if spc.intersect_shape(q, 1).is_empty(): ok = true; break
		p.y += 0.35
	if not ok:
		ev(["fx", "no", p.x, p.y, null])
		return
	var mine := []
	for e in ents.values():
		if "owner_" in e and e.owner_ == h.slot: mine.append(e.id)
	mine.sort()
	var mx := 3 + (1 if h.sk("ink1") else 0) + (2 if h.sk("ink2") else 0)
	while mine.size() >= mx:
		var old = ents[mine.pop_front()]
		if h.sk("boom"): boom(old.pos, 2.4, 24, h.slot, false)
		ev(["rm", old.id, "old"])
	var d := {"t": k, "x": p.x, "y": p.y, "s": s, "own": h.slot, "r": an}
	if k == "plank": d.merge({"w": s, "sw": s, "sh": 0.3})
	if k == "box": d["m"] = s * s / 1.96 * (1.6 if h.sk("heavy") else 1.0)
	spawn(d)
	ev(["fx", "conj", p.x, p.y, null])
	view.burst(p, C.HCOL[0], 14)
	sfx("conj", p)
func melee(h, combo: int, face: int) -> void:
	ev(["mel", h.slot, combo])
	var r := Rect2(h.pos().x + (-0.2 if face > 0 else -1.9), h.pos().y - 0.2, 2.1, 2.2)
	var dm: float = [15.0, 15.0, 26.0][combo] * (1.5 if h.sk("blade") else 1.0)
	for f in foes():
		if r.intersects(f.rect()): damage_foe(f, dm, Vector2(face * (3.0 if combo < 2 else 7.0), 2.0 if combo < 2 else 5.0), h.slot, "sword")
	for e in strik.duplicate():
		if absf(e.pos.x - h.pos().x) > 5: continue
		for px in [0.6, 1.2, 1.7]:
			if e.strike("sword", Vector2(h.pos().x + face * px, h.pos().y + 0.8), h.slot): break
	for q in pj.keys():
		if pj[q].o < 0 and r.has_point(pj[q].p): ev(["px", q, pj[q].p.x, pj[q].p.y])
func kick(id: int, v: Vector2) -> void:
	var e = ents.get(id)
	if e and "mass" in e and e.body and not e.body.freeze: e.body.linear_velocity += C.px(v)

# ---------- 伤害 ----------
func foe_scale() -> float: return [0.75, 1.0, 1.35][diff]
func harm(h, dmg: float) -> void:
	if god or h.dead: return
	dmg *= [0.6, 1.0, 1.4][diff]
	iv[h.slot] = time + 0.8
	var hp: float = maxf(0.0, h.hps[h.hero] - dmg)
	ev(["hp", h.slot, h.hero, hp])
	if hp <= 0:
		for i in 3:
			if h.hps[i] > 0:
				var taken := false
				if mode == 1:
					for o in heroes.values(): if o != h and o.hero == i and not o.off: taken = true
				if not taken:
					ev(["sw", h.slot, i])
					ev(["msg", "%s倒下了，%s顶上" % [C.HERO[h.hero] if false else h.nick, C.HERO[i]]])
					return
		respawn[h.slot] = 0.0
		ev(["dead", h.slot])
func hurt(slot: int, dmg: float, from: Vector2, kind: String) -> void:
	var h = heroes.get(slot)
	if h == null or h.dead or h.off or iv.get(slot, 0.0) > time or done: return
	var d: Vector2 = (from - h.pos())
	if h.shield and kind != "fire" and kind != "crush":
		var dir := Vector2(signf(d.x), clampf(d.y * 0.3, -0.5, 1.0)).normalized()
		if h.aim.dot(dir) > 0.1:
			ev(["fx", "block", h.mid().x + h.face * 0.5, h.mid().y, null])
			if kind != "heavy": return
			dmg *= 0.25
	ev(["kb", slot, (-signf(d.x) if d.x != 0 else 1.0) * (6.0 if kind != "heavy" else 9.0), 6.5])
	harm(h, dmg)
func damage_foe(f, dmg: float, kb: Vector2, by: int, kind: String) -> void:
	if f.st == 7 or not ents.has(f.id): return
	var p: Vector2 = f.mid()
	var h = heroes.get(by)
	var from: float = h.pos().x if h else f.pos.x - kb.x
	var front: bool = signf(from - f.pos.x) == f.face
	if kind in ["sword", "arrow"] and front and f.st != 5:
		if f.k == "shield" and f.st != 3:
			ev(["fx", "clang", p.x + f.face * 0.5, p.y, null])
			return
		if f.k == "general": dmg *= 0.25
	if f.boss and f.st == 5: dmg *= 1.8
	if f.boss and kind == "box": dmg = minf(dmg, 45)
	var hp: float = f.hp - dmg
	if kind == "ice" or (h and h.sk("ice") and kind == "arrow"): f.slow = 2.5
	ev(["fhp", f.id, hp, dmg, p.x + randf_range(-0.2, 0.2), p.y + 0.3])
	if hp <= 0:
		kill_foe(f, by)
		return
	if not f.boss:
		if f.k != "brute" or kind in ["rush", "boom", "box"]:
			f.vel = kb
			f.body.velocity = C.px(kb)
			f.tm = 0.32 if kind != "rush" else 0.9
			f.put_st(4 if kind != "rush" else 5)
			f.cd = maxf(f.cd, 0.4)
func kill_foe(f, by: int) -> void:
	if not ents.has(f.id): return
	kills += 1
	if not f.d.get("min", false): add_xp(Foe.K[f.k][7])
	var h = heroes.get(by)
	if h and h.sk("vamp") and h.hp() > 0: ev(["hp", by, h.hero, minf(h.mhp(), h.hp() + 8)])
	ev(["rm", f.id, "die"])
	if f.boss:
		for o in foes(): ev(["rm", o.id, "die"])
	elif randf() < 0.18: spawn({"t": "heart", "x": f.pos.x, "y": f.pos.y + 0.6})
func boom(p: Vector2, r: float, dmg: float, by: int, hurts: bool) -> void:
	ev(["fx", "boom", p.x, p.y, r])
	for f in foes():
		if f.mid().distance_to(p) < r + f.sz.x / 2: damage_foe(f, dmg, (f.mid() - p).normalized() * 8 + Vector2(0, 3), by, "boom")
	if hurts:
		for h in heroes.values(): if h.mid().distance_to(p) < r: hurt(h.slot, 24, p, "heavy")
	for e in strik.duplicate():
		var q: Vector2 = e.pos + Vector2(0, float(e.d.get("h", 0)) / 2.0)
		if q.distance_to(p) < r + 1.4: e.strike("boom", e.pos + Vector2(0, minf(1.0, float(e.d.get("h", 0)) / 2.0)), by)
	for e in rigids(): if e.pos.distance_to(p) < r + 0.5: kick(e.id, (e.pos - p).normalized() * 60.0 / e.mass * 0.6)

# ---------- 飞行物 ----------
func shoot(k: String, p: Vector2, v: Vector2, by: int, d: Dictionary) -> void:
	pjn += 1
	ev(["pj", pjn, k, p.x, p.y, v.x, v.y, by, d])
func _end_shot(id: int, p: Vector2) -> void:
	var q = pj.get(id)
	if q == null: return
	pj.erase(id)
	view.end_shot(q, p)
func _shots(dt: float) -> void:
	var spc := root2d.get_world_2d().direct_space_state
	for id in pj.keys():
		var q = pj.get(id)
		if q == null: continue
		q.age += dt
		q.v.y -= float(q.d.get("g", 0.0)) * dt
		var a: Vector2 = q.p
		var b: Vector2 = a + q.v * dt
		if q.k == "wave":
			if not ground_near(b + Vector2(0, 0.3), 0.8): b.y -= 6 * dt
		var life: float = q.d.get("life", 7.0)
		var hitp = null
		if q.k != "wave":
			var rq := PhysicsRayQueryParameters2D.create(C.px(a), C.px(b), C.L_SOLID | (C.L_RIGID if q.k != "orb" and not (q.o >= 0 and q.age < 0.07) else 0))
			rq.hit_from_inside = true
			var r := spc.intersect_ray(rq)
			if not r.is_empty(): hitp = C.mt(r.position)
		elif solid_at(b + Vector2(signf(q.v.x) * 0.3, 0.5)): hitp = b
		if q.k in ["arrow"] and not q.fire:
			for e in near_static(b, 1.5):
				if (e.t == "torch" or e.t == "brazier") and e.burning() and Vector2(e.pos.x, e.fy()).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(e.pos.x, e.fy()), a, b)) < 0.7:
					q.fire = true
					view.ignite(q)
		var e2: Vector2 = hitp if hitp != null else b
		q.p = e2
		view.move_shot(q)
		if host:
			if _hit_test(id, q, a, e2): continue
		if hitp != null or q.age > life or q.p.y < prof_at(q.p.x) - 12:
			if host:
				if q.k in ["rock", "fire", "icicle"] and hitp != null:
					for h in heroes.values(): if h.mid().distance_to(e2) < 1.1: hurt(h.slot, q.d.dmg, e2, "proj")
				ev(["px", id, e2.x, e2.y])
			elif q.age > life + 1: _end_shot(id, e2)
func _hit_test(id: int, q: Dictionary, a: Vector2, b: Vector2) -> bool:
	if q.o >= 0:
		for f in foes():
			if f.st == 7: continue
			var r: Rect2 = f.rect().grow(0.18)
			if r.has_point(b) or r.has_point((a + b) / 2) or r.has_point(a):
				damage_foe(f, float(q.d.dmg) * (1.35 if q.fire else 1.0), Vector2(signf(q.v.x) * 3, 2), q.o, "arrow")
				ev(["px", id, b.x, b.y])
				return true
		for e in strik:
			if absf(e.pos.x - b.x) > 4.5: continue
			for k in 4:
				var p := a.lerp(b, k / 3.0)
				if e.t in ["box", "crate"]: continue
				if e.strike("fire" if q.fire else ("back" if q.d.get("ref", false) else "arrow"), p, q.o):
					ev(["px", id, p.x, p.y])
					return true
	else:
		for h in heroes.values():
			if h.dead or h.off: continue
			var c: Vector2 = h.mid()
			if q.k != "wave" and h.shield and C.seg_dist(c, a, b) < 0.95 and h.aim.dot(-q.v.normalized()) > 0.2:
				if q.k == "rock" or q.k == "icicle":
					ev(["fx", "block", b.x, b.y, null])
					ev(["px", id, b.x, b.y])
					return true
				var nv: Vector2 = h.aim * minf(q.v.length() * 1.5, 22.0)
				var dd: Dictionary = q.d.duplicate()
				dd["dmg"] = float(dd.dmg) * (3.0 if h.sk("back") else 1.4)
				dd["ref"] = true
				dd["g"] = 4.0 if dd.has("g") else 0.0
				ev(["pr", id, b.x, b.y, nv.x, nv.y, h.slot, dd])
				return true
			var r: Rect2 = h.rect().grow(0.1 if q.k != "rock" else 0.3)
			if q.k == "wave": r = Rect2(h.pos().x - 0.3, h.pos().y, 0.6, 1.0)
			if r.has_point(b) or r.has_point((a + b) / 2) or (q.k == "wave" and absf(h.pos().x - b.x) < 0.55 and h.pos().y - b.y < 0.75 and h.pos().y - b.y > -1):
				if iv.get(h.slot, 0.0) > time: continue
				hurt(h.slot, q.d.dmg, a - q.v.normalized(), "proj" if q.k != "wave" else "heavy")
				if q.k != "wave":
					ev(["px", id, b.x, b.y])
					return true
	return false
# 抛物线出手速度：从 a 打到 b，速率 sp，重力 g
func lob(a: Vector2, b: Vector2, sp: float, g: float) -> Vector2:
	var d := b - a
	var x := absf(d.x)
	if x < 0.3: return d.normalized() * sp
	var s2 := sp * sp
	var k := s2 * s2 - g * (g * x * x + 2 * d.y * s2)
	if k < 0: return Vector2(signf(d.x), 1).normalized() * sp
	var an := atan((s2 - sqrt(k)) / (g * x))
	return Vector2(signf(d.x) * cos(an), sin(an)) * sp

# ---------- 光 ----------
func _beams() -> void:
	beams.clear()
	for r in recvs: r.hot = false
	for m_ in mirrors:
		if m_.d.has("hit"): m_.hot = false
	var spc := root2d.get_world_2d().direct_space_state
	for e in emits:
		var p: Vector2 = e.pos
		var d := Vector2(e.d.d[0], e.d.d[1])
		var pts := [p]
		var last = null
		for i in 8:
			var far := p + d * 40.0
			var r := spc.intersect_ray(PhysicsRayQueryParameters2D.create(C.px(p + d * 0.05), C.px(far), C.L_SOLID))
			var best := 40.0 if r.is_empty() else p.distance_to(C.mt(r.position))
			var nd = null
			var what = null
			for mi in mirrors:
				if mi == last: continue
				var n: Vector2 = mi.normal()
				var h = _seg_hit(p, d, mi.pos, n, 0.8)
				if h != null and h < best:
					best = h
					nd = d - 2 * d.dot(n) * n
					what = mi
			for h in heroes.values():
				if not h.shield or h.dead or h == last: continue
				var c: Vector2 = h.mid() + h.aim * 0.5
				var k = _seg_hit(p, d, c, h.aim, 0.75)
				if k != null and k < best and d.dot(h.aim) < 0:
					best = k
					nd = d - 2 * d.dot(h.aim) * h.aim
					for rc in recvs: # 稍微帮忙对准
						var to: Vector2 = (rc.pos - (p + d * k)).normalized()
						if to.dot(nd) > 0.978: nd = to
					what = h
			for rc in recvs:
				var c2 := C.seg_dist(rc.pos, p, p + d * best)
				if c2 < 0.55 and (rc.pos - p).dot(d) > 0:
					best = minf(best, (rc.pos - p).dot(d))
					rc.hot = true
					nd = null
			p += d * best
			pts.append(p)
			if nd == null: break
			d = (nd as Vector2).normalized()
			if what in mirrors and what.d.has("hit") and d.dot(Vector2(what.d.hitd[0], what.d.hitd[1])) > 0.9: ch[what.d.hit] = true
			last = what
		beams.append(pts)
func _seg_hit(p: Vector2, d: Vector2, c: Vector2, n: Vector2, half: float):
	var dn := d.dot(n)
	if absf(dn) < 0.08: return null
	var t := (c - p).dot(n) / dn
	if t < 0.05: return null
	return t if (p + d * t).distance_to(c) < half else null

# ---------- 查询 ----------
func on_expr(c: String) -> bool: return not ch.get(c.substr(1), false) if c.begins_with("!") else ch.get(c, false)
func on(l) -> bool:
	for c in l: if not on_expr(c): return false
	return true
func prof_at(x: float) -> float:
	var i := clampi(int(floor(x)), 0, L.prof.size() - 1)
	return L.prof[i]
func ray(a: Vector2, b: Vector2, mask: int) -> Dictionary: return root2d.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(C.px(a), C.px(b), mask))
func los(a: Vector2, b: Vector2, slack := 0.3) -> bool:
	var r := ray(a, b, C.L_SOLID)
	return r.is_empty() or C.mt(r.position).distance_to(b) < slack
func ground_near(p: Vector2, depth: float) -> bool: return not ray(p + Vector2(0, 0.2), p - Vector2(0, depth), C.L_SOLID | C.L_THIN).is_empty()
func solid_at(p: Vector2) -> bool: return L.cells.has(Vector2i(floori(p.x), floori(p.y)))
func ground_ahead(x: float) -> Vector2:
	for i in 12:
		var g := prof_at(x + i)
		if ground_near(Vector2(x + i, g), 0.5) and ground_near(Vector2(x + i + 0.8, g), 0.5): return Vector2(x + i + 0.4, g)
	return Vector2(x, prof_at(x))
func water_top(p: Vector2) -> float:
	for q in pools:
		if q.d.k == "water" and absf(p.x - q.pos.x) < q.d.w / 2.0 and p.y > q.pos.y - 1 and p.y < q.pos.y + q.d.h: return q.pos.y + q.d.h
	return -INF
func wind_at(p: Vector2) -> Vector2:
	var o := Vector2.ZERO
	for q in winds: o += q.push(p)
	return o
func foes() -> Array: return ents.values().filter(func(e): return e.t == "foe")
func rigids() -> Array: return ents.values().filter(func(e): return "mass" in e and not e.t in ["seesaw", "swing", "log"] and not (e.t in ["hang", "ball"] and e.st == 0))
func is_rigid(id: int) -> bool:
	var e = ents.get(id)
	return e != null and "mass" in e
func near_static(p: Vector2, r: float) -> Array: return ents.values().filter(func(e): return absf(e.pos.x - p.x) < r + 1.2 and e.t in ["bell", "crack", "torch", "brazier", "lever", "vine"])
func has_skill(slot: int, id: String) -> bool: return heroes.has(slot) and heroes[slot].sk(id)
func any_dead() -> bool: return heroes.values().any(func(h): return (h.dead or h.hps.any(func(x): return x <= 0)) and not h.off)
func all_dead() -> bool: return not heroes.is_empty() and heroes.values().all(func(h): return h.dead or h.off)
func lead_pos() -> Vector2:
	for h in heroes.values(): if not h.dead and not h.off: return h.pos()
	return cp
func pick(p: Vector2, h):
	var best = null
	var bd := 0.35
	for e in ents.values():
		if not "mass" in e or not e.movable() or e.id == h.floor_id: continue
		var r: Rect2 = Rect2(-e.sz / 2, e.sz)
		var q: Vector2 = (p - e.pos).rotated(-e.rot)
		var d := q.distance_to(q.clamp(r.position, r.end))
		if d < bd:
			bd = d
			best = e
	return best
func near_use(h):
	var best = null
	var bd := 1.7
	for e in strik + mirrors:
		if not e.usable(): continue
		var d: float = (e.pos + Vector2(0, 0.6 if e.t == "lever" else 0.0)).distance_to(h.mid())
		if d < bd:
			bd = d
			best = e
	return best
func hook_target(h) -> Dictionary:
	var c: Vector2 = h.mid()
	var rg := 13.0 if h.sk("rope") else 10.0
	var st := Vector2(h.pad.mx, h.pad.my)
	var want := (st if st.length() > 0.45 else Vector2(h.face * 0.75, 0.8)).normalized()
	if st.length() > 0.45 and st.y < 0.3: want = Vector2(signf(st.x) * 0.75, 0.7).normalized()
	var o := {}
	var bs := INF
	var cand := []
	for r in hooks: cand.append([r, Vector2(0, -0.3), 3.0])
	for e in ents.values():
		if e.t == "plat" and not e.d.get("solid", false):
			var px := clampf(c.x + want.x * 3.0, e.pos.x - e.d.w / 2.0 + 0.2, e.pos.x + e.d.w / 2.0 - 0.2)
			cand.append([e, Vector2(px - e.pos.x, -0.3), 0.0])
		elif e.t in ["plank", "lamp", "swing"] and e.id != h.floor_id: cand.append([e, Vector2(0, -0.2 if e.t != "lamp" else -0.5), 1.0])
	for q in cand:
		var e = q[0]
		if h.hook and h.hook_e == e: continue
		var p: Vector2 = e.pos + q[1]
		var d := p - c
		var ln := d.length()
		if ln > rg or ln < 1.2 or d.y < 0.7: continue
		var sc: float = (1.0 - want.dot(d / ln)) * 9.0 + ln * 0.22 - q[2]
		if want.dot(d / ln) < 0.1 and st.length() > 0.45: continue
		if sc < bs and los(c, p, 0.5):
			bs = sc
			o = {"e": e, "l": q[1], "p": p}
	return o
func auto_target(h):
	var best = null
	var bs := 15.0
	for f in foes():
		if f.st == 7: continue
		var d: Vector2 = f.mid() - h.mid()
		var sc := d.length() + (4.0 if signf(d.x) != h.face else 0.0)
		if sc < bs and los(h.mid(), f.mid()):
			bs = sc
			best = f.mid()
	return best
func picked(e, h) -> void:
	match e.t:
		"coin": add_xp(1)
		"heart": ev(["hp", h.slot, h.hero, minf(h.mhp(), h.hp() + 35)])
		"scroll": ev(["scr", e.id])
		"key":
			ch[e.d.c] = true
			ev(["msg", "拿到铜钥，门开了"])
func add_xp(n: int) -> void:
	xp += n
	ev(["xp", xp])
func checkpoint(e, first: bool) -> void:
	if first and e.pos.x >= cp.x - 0.1: ev(["cp", e.pos.x, e.pos.y])
	for h in heroes.values():
		if h.off: continue
		var was: bool = h.dead
		for i in 3:
			if h.hps[i] <= 0: h.hps[i] = h.mhp() * 0.6
			elif first: h.hps[i] = minf(h.mhp(), h.hps[i] + h.mhp() * 0.4)
		if was:
			respawn[h.slot] = 0.0
			ev(["rev", h.slot, e.pos.x + 0.3, e.pos.y + 0.1, h.hps.duplicate()])
		else: for i in 3: ev(["hp", h.slot, i, h.hps[i]])
func finish() -> void:
	var tot := 0
	for e in L.ents: if e.t == "coin": tot += 1
	var cn := 0
	for e in ents.values(): if e.t == "coin" and e.st == 1: cn += 1
	ev(["done", {"idx": idx, "time": time, "coin": cn, "coins": tot, "scroll": got.size(), "scrolls": L.secrets, "kills": kills, "falls": falls, "xp": xp + 25 + mini(idx, 40)}])

# ---------- 快照 ----------
func pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_double(time)
	b.put_u8(heroes.size())
	for h in heroes.values(): h.pack(b)
	var l := []
	rr = (rr + 1) % 30
	for e in ents.values():
		if not e.dyn: continue
		var s := Vector3(e.pos.x, e.pos.y, e.rot)
		if s.distance_squared_to(e.sent) > 0.00001: e.idle = 0
		else: e.idle += 1
		if e.idle < 8 or e.id % 30 == rr:
			l.append(e)
			e.sent = s
		if l.size() >= 88: break
	b.put_u16(l.size())
	for e in l:
		b.put_u16(e.id)
		b.put_float(e.pos.x)
		b.put_float(e.pos.y)
		b.put_16(int(wrapf(e.rot, -PI, PI) * 10000))
	return b.data_array
func unpack(a: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = a
	var ht := b.get_double()
	var o := ht - now()
	if not got_off or absf(o - off) > 0.4: off = o
	else: off = lerpf(off, o, 0.05)
	got_off = true
	for i in b.get_u8():
		var d := Hero.read(b)
		var h = heroes.get(d.slot)
		if h and not h.local: h.net_in(d)
	for i in b.get_u16():
		var id := b.get_u16()
		var p := Vector2(b.get_float(), b.get_float())
		var r := b.get_16() / 10000.0
		var e = ents.get(id)
		if e == null: continue
		if e.buf.size() > 0:
			var la: Array = e.buf[-1]
			if ht <= la[0]: continue
			if ht - la[0] > 0.2: e.buf.append([ht - 0.05, la[1], la[2]])
		e.buf.append([ht, p, r])
		if e.buf.size() > 12: e.buf.pop_front()
func _interp() -> void:
	for e in ents.values():
		if not e.dyn or e.buf.is_empty(): continue
		var b: Array = e.buf
		while b.size() > 2 and b[1][0] <= time: b.pop_front()
		var p: Vector2 = b[0][1]
		var r: float = b[0][2]
		if b.size() > 1:
			var k := clampf((time - b[0][0]) / maxf(0.001, b[1][0] - b[0][0]), 0, 1)
			if p.distance_to(b[1][1]) > 4: k = 1.0
			p = p.lerp(b[1][1], k)
			r = lerp_angle(r, b[1][2], k)
		if p != e.pos or r != e.rot: e.sync_in(p, r)
# 中途加入：整局状态
func full() -> Dictionary:
	var s := {"st": {}, "sp": [], "rm": [], "pos": [], "time": time, "xp": xp, "cp": [cp.x, cp.y], "got": got, "hps": {}, "dead": [], "np": np, "fh": {}, "hero": {}}
	for i in L.ents.size(): if not ents.has(i): s.rm.append(i)
	for e in ents.values():
		if e.st != int(e.d.get("rot", 0)) if e.t == "mirror" else e.st != 0: s.st[e.id] = e.st
		if e.id >= 5000:
			var d: Dictionary = e.d.duplicate()
			d["x"] = e.pos.x
			d["y"] = e.pos.y
			d["quiet"] = true
			if e.t == "foe": d["hp"] = e.hp
			s.sp.append([e.id, d])
		elif e.t == "foe": s.fh[e.id] = e.hp
		if e.dyn: s.pos.append([e.id, e.pos.x, e.pos.y, e.rot])
	for h in heroes.values():
		s.hps[h.slot] = h.hps
		s.hero[h.slot] = h.hero
		if h.dead: s.dead.append(h.slot)
	return s
func apply_full(s: Dictionary) -> void:
	time = s.time
	np = s.np
	xp = s.xp
	cp = Vector2(s.cp[0], s.cp[1])
	got = s.got
	for i in s.rm: _del(i)
	for a in s.sp: _add(a[0], a[1])
	for a in s.pos:
		var e = ents.get(a[0])
		if e:
			e.sync_in(Vector2(a[1], a[2]), a[3])
			e.buf = [[time, e.pos, e.rot]]
	for i in s.st: run_ev(["st", i, s.st[i]])
	for i in s.fh: if ents.has(i): ents[i].hp = s.fh[i]
	for k in s.hps: if heroes.has(k): heroes[k].hps = s.hps[k].duplicate()
	for k in s.hero: if heroes.has(k) and heroes[k].hero != s.hero[k]: heroes[k].look_as(s.hero[k])
	for k in s.dead: if heroes.has(k): heroes[k].dead = true
