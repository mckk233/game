extends RefCounted
# 房主端模拟。快照（每秒 20 次）放会动的东西；P 是持久状态，改了才可靠发送，也是存档内容
const World := preload("res://src/world.gd")
const D := preload("res://src/data.gd")
const Eco := preload("res://src/eco.gd")
const Q := preload("res://src/quest.gd")
const ROOM_Z := [-11.0, -6.0, -1.0, 4.0, 10.0]
const ROOM_NAME := ["驾驶舱", "灯炮舱", "工坊", "机舱"]
const MACH_NAME := ["舵机", "灯炮", "水泵", "反应炉"]
const HATCH := Vector3(4.6, 1.2, 1.5)
const HALL := Vector3(0, 500, 0)
const LEAKS := 24
enum { HELM, TURRET, BELLY, NONE = 9 }
static var ids: Array = D.IT.keys()

var w: World
var rng := RandomNumberGenerator.new()
var P := {}
var dirty := {}
var ver := 0
var quick := false
var pos := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var vy := 0.0
var turn := 0.0
var hull := 100.0
var output := 0.6
var temp := 40.0
var fuel := 100.0
var ratio := 1.0
var ammo := 1000.0
var lights := true
var tlit := [true, true] # 上、下炮台自己的灯
var pump := true
var docked := -1
var doors := [true, true, true]
var water := [0.0, 0.0, 0.0, 0.0]
var cond := [100.0, 100.0, 100.0, 100.0]
var leaks: Array[float] = []
var lit := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var phase := 0
var time := 0.0
var emp := 0.0
var burn := [0.0, 0.0, 0.0, 0.0] # 各舱火势 0..1
var oxy := [100.0, 100.0, 100.0, 100.0] # 各舱空气含氧
var batt := 100.0 # 备用电池：多余的电充进去，缺电时顶上
var coil := 0.0 # 放电线圈冷却
var fire_say := 0.0
var big_t := 40.0
var mid_t := 15.0
var storm := 0.0
var trader := Vector3.ZERO
var cruise := false # 巡航：没人掌舵也朝船头前进
var sonar := 0 # 0 被动 1 主动
var ping_t := 0.0
var flood := [0, 0, 0, 0]
var qchk := 0.0
var trader_t := 0.0
var mobs := {}
var crew := {}
var ctrl := Vector3.ZERO
var next_id := 1
var spawn_t := 6.0
var ev_t := 150.0
var bump_cd := 0.0
var deep_cd := 0.0
var slow_t := 0.0
var nprog := {}
var guard_t := {}
var lures: Array = [] # [位置, 剩余, 类型] 照明弹和诱饵
var shots: Array = []
var events: Array = []
var want_save := false

func setup(sd: int, save := {}, q := false) -> void:
	quick = q
	leaks.resize(LEAKS)
	leaks.fill(0.0)
	P = {"v": 2, "seed": sd, "coins": 120, "xp": 0.0, "hold": {"scrap": 10, "ammo": 6, "fuel": 1, "plate": 1, "medkit": 2, "flare": 3, "welder": 1}, "up": {}, "lit": [0, 0, 0, 0, 0, 0, 0], "fac": {}, "nodes": {}, "poi": {},
		"quests": [], "qid": 1, "board": {}, "bt": {}, "main": 0, "have": 0, "stat": {}, "mile": {}, "boss": {}, "prof": {}, "last": 0, "way": null, "time": 0.0, "slots": {}, "ship": {}}
	for k in D.UP: P.up[k] = 0
	for m in D.MILE:
		P.stat[m[0]] = 0
		P.mile[m[0]] = 0
	for k in save: P[k] = save[k]
	if not save.is_empty() and not save.has("w21"): P.hold["welder"] = P.hold.get("welder", 0) + 1 # 旧存档补一把焊枪
	if not save.has("w22"): P.hold["ext"] = P.hold.get("ext", 0) + 1 # 2.2 起有火灾，旧存档补一只灭火器
	if not save.is_empty() and not save.has("w23"): # 2.3 起弹仓从几十发改成上千发，旧存档装满并补足备弹
		P.hold["ammo"] = maxi(P.hold.get("ammo", 0), 6)
		if P.ship.has("ammo"): P.ship["ammo"] = mag()
	P.w21 = true
	P.w23 = true
	P.w22 = true
	seed_world(P.seed)
	rng.randomize()
	time = P.time
	for i in 7: lit[i] = float(P.lit[i])
	if P.ship.has("hull"):
		hull = P.ship.hull
		fuel = P.ship.fuel
		ammo = P.ship.ammo
		batt = P.ship.get("batt", 100.0)
	else: hull = max_hull()
	docked = P.last
	var d := dock_xf(docked)
	pos = d.origin
	yaw = d.basis.get_euler().y
	_reveal(true)
	Q.board(self, docked) # 开局就停在站点，委托板要先有内容
func seed_world(sd: int) -> void: w = World.new(sd)
func save_data() -> Dictionary:
	P.time = time
	P.ship = {"hull": maxf(hull, 25.0), "fuel": fuel, "ammo": ammo, "batt": batt}
	for i in 7: P.lit[i] = 1 if lit[i] >= 1.0 else 0
	return P

# ---------- 派生数值 ----------
func up(k: String) -> int: return P.up.get(k, 0)
func max_hull() -> float: return 100.0 + 30.0 * up("hull")
func crush() -> float: return 315.0 + 40.0 * up("hull")
func mag() -> float: return 1000.0 + 250.0 * up("gun")
func turret_lit() -> bool: # 有人的炮台亮着灯
	for c in crew.values(): if c.st in [TURRET, BELLY] and tlit[c.st - 1]: return true
	return false
func sonar_r() -> float: return 110.0 + 25.0 * up("sonar")
func cap() -> int: return 80 + 40 * up("arm")
func top_speed() -> float: return 7.0 * (1.0 + 0.15 * up("engine"))
func level() -> int: return D.level(P.xp)
func depth(y: float) -> float: return 200.0 - y
func load_n() -> int:
	var n := 0
	for k in P.hold:
		if D.IT[k].c in ["mat", "good"]: n += P.hold[k]
	return n
func mark(k: String) -> void: dirty[k] = true
static func in_hall(p: Vector3) -> bool: return p.y > 400.0
func dock_xf(i: int) -> Transform3D:
	if i == D.TRADER: return Transform3D(Basis(Vector3.UP, PI), trader + Vector3(9.5, 0, 0))
	var q: Dictionary = w.poi[w.kinds.st[i]]
	return Transform3D(Basis(Vector3.UP, q.dyaw), q.dock)
func near_dock() -> int:
	for i in D.ST.size():
		if pos.distance_to(dock_xf(i).origin) < 45.0: return i
	if trader_t > 0.0 and pos.distance_to(trader) < 45.0: return D.TRADER
	return -1

static func leak_pos(i: int) -> Vector3:
	var room := i / 6
	var k := i % 6
	var a: float = ROOM_Z[room]
	var b: float = ROOM_Z[room + 1]
	return Vector3(-2.42 if k % 2 == 0 else 2.42, [0.6, 1.5, 1.8, 0.7, 1.1, 2.0][k], lerpf(a + 0.7, b - 0.7, (k + 0.5) / 6.0))
static func fire_pos(r: int) -> Vector3: return Vector3(-0.9 if r % 2 else 0.9, 0.25, (ROOM_Z[r] + ROOM_Z[r + 1]) * 0.5)
static func room_of(z: float) -> int:
	for i in 3:
		if z < ROOM_Z[i + 1]: return i
	return 3
func xf() -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), pos)
func ev(n: String, a = null) -> void: events.append([n, a])

# ---------- 船员 ----------
func new_prof(nm: String) -> Dictionary:
	return {"name": nm, "bag": [["harpoon", 1], ["cutter", 1], ["medkit", 1], ["o2", 1], ["flare", 2]], "hot": ["harpoon", "medkit", "o2", "flare", ""], "eq": {"helm": "", "suit": "", "tank": "", "fins": ""}, "sk": [0.0, 0.0, 0.0, 0.0]}
func add_crew(s: int, uid := "", nm := "船员") -> void:
	if uid == "": uid = "s%d" % s
	if not P.prof.has(uid): P.prof[uid] = new_prof(nm)
	P.prof[uid].name = nm
	P.slots[s] = uid
	mark("prof")
	mark("slots")
	crew[s] = {"p": Vector3(-0.8 + s * 0.8, 0.05, 0.5), "yaw": 0.0, "pitch": 0.0, "out": false, "st": NONE, "hp": 100.0, "air": 100.0, "sel": 0, "dead": 0.0, "act": 0.0, "prog": 0.0, "psn": 0.0, "stim": 0.0, "torch": true, "bleed": 0.0}
func drop_crew(s: int) -> void:
	crew.erase(s)
	P.slots.erase(s)
	mark("slots")
	_free_helm()
func prof(s: int) -> Dictionary: return P.prof.get(P.slots.get(s, ""), {})
func eq(s: int, slot: String, key: String, def: float) -> float:
	var f := prof(s)
	if f.is_empty() or f.eq[slot] == "": return def
	return D.IT[f.eq[slot]].get(key, def)
func sk(s: int, i: int) -> int:
	var f := prof(s)
	return 0 if f.is_empty() else D.sk_lv(f.sk[i])
func train(s: int, i: int, x: float) -> void:
	var f := prof(s)
	if f.is_empty(): return
	var a := D.sk_lv(f.sk[i])
	f.sk[i] += x
	if D.sk_lv(f.sk[i]) > a:
		ev("say", [s, "%s 升到 %d 级" % [D.SK[i], a + 1]])
		mark("prof")
func has(s: int, id: String) -> int:
	var n := 0
	var f := prof(s)
	if f.is_empty(): return 0
	for b in f.bag:
		if b[0] == id: n += b[1]
	return n
func give(s: int, id: String, n: int) -> int: # 返回放不下的数量
	var f := prof(s)
	if f.is_empty(): return n
	mark("prof")
	var mx: int = D.IT[id].s
	for b in f.bag:
		if b[0] == id and b[1] < mx:
			var k := mini(n, mx - b[1])
			b[1] += k
			n -= k
	while n > 0 and f.bag.size() < D.BAG:
		var k := mini(n, mx)
		f.bag.append([id, k])
		n -= k
	return n
func take(s: int, id: String, n: int) -> bool:
	if has(s, id) < n: return false
	var f := prof(s)
	for i in range(f.bag.size() - 1, -1, -1):
		if n <= 0: break
		if f.bag[i][0] == id:
			var k := mini(n, f.bag[i][1])
			f.bag[i][1] -= k
			n -= k
			if f.bag[i][1] <= 0: f.bag.remove_at(i)
	mark("prof")
	return true
func stow(id: String, n: int) -> int: # 放进货舱，返回放不下的
	var lim: bool = D.IT[id].c in ["mat", "good"]
	var k := mini(n, maxi(0, cap() - load_n())) if lim else n
	if k > 0:
		P.hold[id] = P.hold.get(id, 0) + k
		mark("hold")
	return n - k
func unstow(id: String, n: int) -> bool:
	if P.hold.get(id, 0) < n: return false
	P.hold[id] -= n
	if P.hold[id] <= 0: P.hold.erase(id)
	mark("hold")
	return true
func total(s: int, id: String) -> int: return P.hold.get(id, 0) + has(s, id)
func spend(s: int, m: Dictionary) -> bool:
	for k in m:
		if total(s, k) < m[k]: return false
	for k in m:
		var a := mini(P.hold.get(k, 0), m[k])
		if a > 0: unstow(k, a)
		if m[k] > a: take(s, k, m[k] - a)
	return true
func deposit(s: int) -> void: # 回船自动把材料放进货舱
	var f := prof(s)
	var n := 0
	for i in range(f.bag.size() - 1, -1, -1):
		if D.IT[f.bag[i][0]].c in ["mat", "good"]:
			var left := stow(f.bag[i][0], f.bag[i][1])
			n += f.bag[i][1] - left
			if left <= 0: f.bag.remove_at(i)
			else: f.bag[i][1] = left
	if n > 0:
		mark("prof")
		ev("say", [s, "%d 份材料已放进货舱（%d/%d）" % [n, load_n(), cap()]])
	elif load_n() >= cap(): ev("say", [s, "货舱满了"])
func pay(c: int) -> void:
	P.coins += c
	if c > 0: stat("earn", c)
	mark("coins")
func gain(x: float) -> void:
	var a := level()
	P.xp += x
	mark("xp")
	if level() > a: ev("msg", "船队升到 %d 级！商店和配方有新货" % level())
func stat(k: String, n := 1.0) -> void:
	P.stat[k] = P.stat.get(k, 0) + n
	mark("stat")
	for m in D.MILE:
		if m[0] != k: continue
		var t: int = P.mile[k]
		if t < 3 and P.stat[k] >= m[3][t]:
			P.mile[k] = t + 1
			mark("mile")
			P.coins += m[4] * (t + 1)
			mark("coins")
			gain(40.0 * (t + 1))
			ev("mile", [m[1], t + 1, m[4] * (t + 1)])

func hit_room(room: int, amt: float) -> void:
	amt *= 1.0 - 0.1 * up("plating")
	hull = maxf(0.0, hull - amt * 0.22)
	# 撞得越狠，同时裂开的口子越多
	for k in 1 + int(amt > 7.0) + int(amt > 12.0) + int(amt > 20.0):
		var i := room * 6 + rng.randi() % 6
		leaks[i] = minf(1.0, leaks[i] + amt / (18.0 + 9.0 * k))
	cond[room] = maxf(0.0, cond[room] - amt * 1.1)
	ev("hit", [room, amt])
	if amt > 8.0 and rng.randf() < (0.07 if cond[room] > 40.0 else 0.18): ignite(room)
func ignite(r: int, f := 0.25) -> void:
	if burn[r] > 0.0 or water[r] > 0.3 or oxy[r] < 20.0: return
	burn[r] = f
	ev("fire", r)
func bleed(s: int, sec: float) -> void:
	if not crew.has(s) or crew[s].dead > 0.0: return
	if crew[s].bleed <= 0.0: ev("say", [s, "你在流血，用绷带止血。血味会引来怪物"])
	crew[s].bleed = clampf(maxf(crew[s].bleed, sec) + 1.0, 0.0, 30.0)
# 放电线圈：电死、电晕贴在船壳上的东西。外面的潜水员也会被电到
const COIL_E := 35.0
func discharge(s: int) -> void:
	if docked >= 0 or coil > 0.0: return
	if batt < COIL_E:
		ev("say", [s, "电池不够，放电要 %d%%" % int(COIL_E)])
		return
	batt -= COIL_E
	coil = 12.0
	ev("coil", pos)
	var inv := xf().affine_inverse()
	for id in mobs.keys():
		if not mobs.has(id): continue
		var m: Dictionary = mobs[id]
		if m.st == 3 or Eco.hull_d(inv * m.p) > 8.0 + Eco.rad(m): continue
		if m.st == 2 and m.t in D.LATCH:
			m.st = 1 if m.t == D.SQUID else 0
			m.v = (m.p - pos).normalized() * 14.0
			m.rec = 1.0
		m.stun = maxf(m.stun, 0.6 if m.t in D.BOSSES or m.t in D.BIG else 2.5)
		m.cd = maxf(m.cd, 7.0)
		damage(id, 30.0, s)
	for k in crew:
		if crew[k].out and Eco.hull_d(inv * crew[k].p) < 8.0: hurt(k, 25.0)
func hurt(s: int, d: float, armor := true) -> void:
	if not crew.has(s): return
	var c: Dictionary = crew[s]
	if c.dead > 0.0: return
	if armor: d *= 1.0 - eq(s, "suit", "arm", 0.0) - eq(s, "helm", "arm", 0.0)
	c.hp -= d
	if c.hp <= 0.0:
		c.hp = 0.0
		c.dead = 10.0
		c.st = NONE
		_free_helm()
		if c.out: # 在外面倒下会丢掉没带回来的材料
			var f := prof(s)
			f.bag = f.bag.filter(func(b): return D.IT[b[0]].c != "mat")
			mark("prof")
		ev("down", s)

# ---------- 船员操作 ----------
func act(s: int, k: String, a) -> void:
	if not crew.has(s): return
	if k == "cont" and phase == 1:
		phase = 0
		ev("cont")
		return
	if phase != 0: return
	var c: Dictionary = crew[s]
	if c.dead > 0.0: return
	var hall := in_hall(c.p)
	match k:
		"seat":
			if int(a) not in [HELM, TURRET, BELLY]: return
			for o in crew:
				if o != s and crew[o].st == int(a):
					ev("say", [s, "这个岗位有人了"])
					return
			c.st = int(a)
			if c.st != HELM: _free_helm()
		"leave":
			c.st = NONE
			_free_helm()
		"door": doors[clampi(int(a), 0, 2)] = not doors[clampi(int(a), 0, 2)]; ev("door", a)
		"cruise":
			if c.st == HELM and docked < 0:
				cruise = not cruise
				ev("click")
				ev("msg", "巡航开启：离开驾驶位也会朝船头前进" if cruise else "巡航关闭")
		"coil":
			if c.st in [HELM, TURRET, BELLY]: discharge(s)
		"douse":
			var r := clampi(int(a), 0, 3)
			if burn[r] <= 0.0 or c.out: return
			burn[r] = maxf(0.0, burn[r] - 0.02 * (2.5 if has(s, "ext") > 0 else 1.0))
			c.act = 0.3
			c.prog = 1.0 - burn[r]
			train(s, 0, 0.2)
			if burn[r] <= 0.0: ev("msg", ROOM_NAME[r] + "的火扑灭了")
		"torch":
			c.torch = not c.torch
			ev("click")
		"sonar":
			sonar = clampi(int(a), 0, 1)
			ping_t = 0.0
			ev("click")
		"lights": lights = not lights; ev("click")
		"tlight":
			if c.st in [TURRET, BELLY]:
				tlit[c.st - 1] = not tlit[c.st - 1]
				ev("click")
		"pump": pump = not pump; ev("click")
		"out": output = clampf(output + float(a), 0.0, 1.0); ev("click")
		"hatch": _hatch(s, c)
		"exit":
			if hall:
				c.p = Vector3(1.4, 0.1, 1.5)
				ev("hatch", [s, false, c.p])
		"sel": c.sel = clampi(int(a), 0, 4)
		"hot":
			var f := prof(s)
			var i := clampi(int(a[0]), 0, 4)
			for j in 5:
				if f.hot[j] == str(a[1]): f.hot[j] = ""
			f.hot[i] = str(a[1])
			mark("prof")
		"use": _use(s, c, str(a))
		"equip":
			var id := str(a)
			if not D.IT.has(id) or D.IT[id].c not in D.EQ or not take(s, id, 1): return
			var f := prof(s)
			var old: String = f.eq[D.IT[id].c]
			f.eq[D.IT[id].c] = id
			if old != "" and give(s, old, 1) > 0: stow(old, 1)
			ev("craft")
		"unequip":
			var f := prof(s)
			var sl := str(a)
			if not f.eq.has(sl) or f.eq[sl] == "": return
			if give(s, f.eq[sl], 1) > 0: stow(f.eq[sl], 1)
			f.eq[sl] = ""
			mark("prof")
		"store":
			var id := str(a[0])
			var n := clampi(int(a[1]), 1, 99)
			n = mini(n, has(s, id))
			if c.out or n <= 0: return
			var left := stow(id, n)
			take(s, id, n - left)
			if left > 0: ev("say", [s, "货舱满了"])
		"fetch":
			var id := str(a[0])
			var n := mini(clampi(int(a[1]), 1, 99), P.hold.get(id, 0))
			if c.out or n <= 0: return
			var left := give(s, id, n)
			if n > left: unstow(id, n - left)
			if left > 0: ev("say", [s, "背包满了"])
		"trash":
			var id := str(a)
			take(s, id, has(s, id))
		"craft":
			var r: Array = D.RC[clampi(int(a), 0, D.RC.size() - 1)]
			if c.out: return
			if level() < r[3]: ev("say", [s, "需要船队 %d 级" % r[3]])
			elif not spend(s, r[2]): ev("say", [s, "材料不够"])
			else:
				var left := give(s, r[0], r[1])
				if left > 0: stow(r[0], left)
				ev("craft")
				ev("say", [s, "做好了：%s ×%d" % [D.IT[r[0]].n, r[1]]])
				gain(2.0)
		"load":
			if ammo >= mag(): ev("say", [s, "弹仓已满"])
			elif spend(s, {"ammo": 1}):
				ammo = minf(mag(), ammo + D.CRATE)
				ev("craft")
			else: ev("say", [s, "没有弹药箱：去工作台制作或到站点买"])
		"feed":
			if fuel > 96.0: ev("say", [s, "燃料是满的"])
			elif spend(s, {"fuel": 1}):
				fuel = minf(100.0, fuel + 50)
				ev("craft")
			else: ev("say", [s, "没有燃料棒：去工作台制作或到站点买"])
		"heal":
			if c.hp >= 100.0 and c.psn <= 0.0: ev("say", [s, "你很健康"])
			elif spend(s, {"gel": 1}):
				c.hp = minf(100.0, c.hp + 50.0)
				c.psn = 0.0
				c.bleed = 0.0
				ev("craft")
			else: ev("say", [s, "医疗柜需要 1 份生物胶"])
		"leak":
			var i := clampi(int(a), 0, LEAKS - 1)
			if leaks[i] <= 0.0: return
			leaks[i] = maxf(0.0, leaks[i] - 0.03 * (2.0 if has(s, "welder") else 1.0) * (1.0 + 0.06 * sk(s, 0)))
			c.act = 0.3
			c.prog = 1.0 - leaks[i]
			train(s, 0, 0.2)
		"fix":
			var i := clampi(int(a), 0, 3)
			cond[i] = minf(100.0, cond[i] + 2.2 * (2.0 if has(s, "wrench") else 1.0) * (1.0 + 0.06 * sk(s, 0)))
			c.act = 0.3
			c.prog = cond[i] / 100.0
			train(s, 0, 0.2)
		"node": _node(s, c, int(a))
		"qnode": Q.work(self, s, int(a))
		"light":
			var b := clampi(int(a), 0, 6)
			if lit[b] < 1.0 and c.out and c.p.distance_to(beacon(b) + Vector3(0, 4, 0)) < 9.5:
				lit[b] = minf(1.0, lit[b] + 0.018)
				c.act = 0.3
				c.prog = lit[b]
				if lit[b] >= 1.0:
					P.lit[b] = 1
					mark("lit")
					stow("scrap", 8)
					fuel = minf(100.0, fuel + 25)
					pay(60 + 30 * w.poi[w.kinds.beacon[b]].d)
					gain(40)
					stat("lit")
					ev("lit", b)
					Q.main_event(self, "lit", b, 1)
					want_save = true
		"dock":
			if c.st != HELM or docked >= 0: return
			var i := near_dock()
			if i < 0: ev("say", [s, "附近没有能停靠的站点"])
			elif absf(speed) > 4.0: ev("say", [s, "速度太快，先减速"])
			else: dock(i)
		"undock":
			if docked >= 0: undock()
		"buy":
			if not hall or docked < 0: return
			var id := str(a[0])
			var n := clampi(int(a[1]), 1, 20)
			if id not in D.stock(docked): return
			var cost := D.buy_price(docked, id) * n
			if P.coins < cost: ev("say", [s, "灯币不够"]); return
			if D.IT[id].c == "good" and load_n() + n > cap(): ev("say", [s, "货舱放不下"]); return
			P.coins -= cost
			mark("coins")
			var left := n if D.IT[id].c in ["good", "ship"] else give(s, id, n)
			if left > 0: stow(id, left)
			ev("coin")
		"sell":
			if not hall or docked < 0: return
			var id := str(a[0])
			if not D.IT.has(id): return
			var n := mini(clampi(int(a[1]), 1, 99), total(s, id))
			if n <= 0 or not spend(s, {id: n}): return
			pay(D.sell_price(docked, id) * n)
			ev("coin")
		"up":
			var id := str(a)
			if not hall or not D.UP.has(id) or up(id) >= 4: return
			var u := D.up_cost(id, up(id))
			if P.coins < u[0]: ev("say", [s, "灯币不够"])
			elif not spend(s, u[1]): ev("say", [s, "材料不够"])
			else:
				P.coins -= u[0]
				P.up[id] = up(id) + 1
				mark("up")
				mark("coins")
				if id == "hull": hull = minf(max_hull(), hull + 30)
				ev("upg", [id, up(id)])
				gain(25)
				Q.main_event(self, "up", id, up(id))
				want_save = true
		"repair":
			if not hall: return
			var n := ceili(max_hull() - hull)
			var cost := n * 2 + int((400.0 - cond[0] - cond[1] - cond[2] - cond[3]) * 0.15)
			if P.coins < cost: ev("say", [s, "灯币不够"])
			elif cost > 0:
				P.coins -= cost
				mark("coins")
				hull = max_hull()
				cond = [100.0, 100.0, 100.0, 100.0]
				ev("craft")
		"refuel":
			if not hall: return
			var cost := ceili((100.0 - fuel) * 0.5 + (mag() - ammo) * D.REARM)
			if P.coins < cost: ev("say", [s, "灯币不够"])
			elif cost > 0:
				P.coins -= cost
				mark("coins")
				fuel = 100.0
				ammo = mag()
				ev("craft")
		"clinic":
			if not hall: return
			if P.coins < 10: ev("say", [s, "灯币不够"]); return
			P.coins -= 10
			mark("coins")
			c.hp = 100.0
			c.psn = 0.0
			c.bleed = 0.0
			ev("craft")
		"tow":
			var i := clampi(int(a), 0, 5)
			if not hall or docked < 0 or i == docked or not P.poi.has(w.kinds.st[i]): return
			var cost := tow_cost(i)
			if P.coins < cost: ev("say", [s, "灯币不够"]); return
			P.coins -= cost
			mark("coins")
			undock(false)
			mobs.clear()
			dock(i)
			var t := dock_xf(i)
			pos = t.origin
			yaw = t.basis.get_euler().y
			ev("tow", i)
		"qtake":
			if hall: Q.take(self, s, int(a))
		"qdrop": Q.drop(self, int(a))
		"way":
			P.way = null if a == null else Vector3(clampf(a.x, -1400, 1400), 0, clampf(a.z, -1400, 1400))
			mark("way")

func tow_cost(i: int) -> int: return 20 + int(pos.distance_to(dock_xf(i).origin) * 0.05)
func beacon(b: int) -> Vector3: return w.poi[w.kinds.beacon[b]].p
func _free_helm() -> void:
	for o in crew:
		if crew[o].st == HELM: return
	ctrl = Vector3(0, 1.0 if cruise else 0.0, 0)
func _hatch(s: int, c: Dictionary) -> void:
	c.st = NONE
	_free_helm()
	if docked >= 0 and not c.out:
		c.p = HALL + Vector3(-1.0 + s, 0.1, 4.2)
		ev("hatch", [s, false, c.p])
		return
	if c.out and c.p.distance_to(xf() * HATCH) > 9.0: return
	c.out = not c.out
	c.p = xf() * HATCH if c.out else Vector3(1.4, 0.1, 1.5)
	if not c.out: deposit(s)
	ev("hatch", [s, c.out, c.p])
func dock(i: int) -> void:
	docked = i
	cruise = false
	ctrl = Vector3.ZERO
	speed = 0.0
	for c in crew.values():
		if c.st == HELM: c.st = NONE
	for id in mobs.keys():
		if mobs[id].t not in D.BOSSES: mobs.erase(id)
	if i != D.TRADER:
		P.last = i
		mark("last")
	ev("dock", i)
	Q.on_dock(self, i)
	want_save = true
func undock(msg := true) -> void:
	for s in crew:
		if in_hall(crew[s].p):
			crew[s].p = Vector3(1.4, 0.1, 1.5)
			ev("hatch", [s, false, crew[s].p])
	docked = -1
	vy = 1.5
	if msg: ev("undock")

func _use(s: int, c: Dictionary, id: String) -> void:
	if not D.IT.has(id): return
	if id == "scanner":
		if has(s, id) > 0: ev("scan", s)
		return
	if D.IT[id].c not in ["use", "ship"] or has(s, id) < 1: return
	match id:
		"medkit":
			if c.hp >= 100.0 and c.bleed <= 0.0: ev("say", [s, "生命是满的"]); return
			c.hp = minf(100.0, c.hp + 60.0)
			c.bleed = 0.0
		"bandage":
			if c.hp >= 100.0 and c.bleed <= 0.0: ev("say", [s, "没有伤口"]); return
			c.hp = minf(100.0, c.hp + 10.0)
			c.bleed = 0.0
		"o2":
			if c.air >= 95.0: ev("say", [s, "氧气是满的"]); return
			c.air = 100.0
		"antidote":
			c.psn = 0.0
			c.hp = minf(100.0, c.hp + 15.0)
		"stim": c.stim = 30.0
		"flare", "decoy":
			var p: Vector3 = c.p if c.out else xf() * Vector3(0, 7, -2)
			if in_hall(c.p): return
			lures.append([p, 40.0 if id == "flare" else 25.0, id])
			ev("lure", [p, id])
		"plate":
			if hull >= max_hull(): ev("say", [s, "船体完好"]); return
			hull = minf(max_hull(), hull + 25.0)
		"ammo": act(s, "load", 0); return
		"fuel": act(s, "feed", 0); return
	take(s, id, 1)
	ev("craft")

# ---------- 世界资源 ----------
func gone(i: int) -> bool: return P.nodes.get(i, -1.0) > time
func _set_node(i: int, cd: float) -> void:
	P.nodes[i] = time + cd if cd > 0.0 else 1e12
	nprog.erase(i)
	ev("node", [i, P.nodes[i]])
func _node(s: int, c: Dictionary, i: int) -> void:
	if i < 0 or i >= w.nodes.size() or not c.out or gone(i): return
	var n: Dictionary = w.nodes[i]
	if c.p.distance_to(w.np(i)) > 6.0: return
	var rate := 0.045 * (1.0 + 0.07 * sk(s, 3))
	match n.k:
		"ore":
			if n.it == "obsid" and has(s, "cutter2") < 1:
				ev("say", [s, "黑曜石太硬，需要等离子钻"])
				return
			if has(s, "cutter2") > 0: rate *= 2.0
			elif has(s, "cutter") < 1: rate *= 0.4
		"crate", "relic": rate = 0.06
		"plant": rate = 0.09
		"gen": rate = 0.02 * (2.0 if has(s, "wrench") else 1.0) * (1.0 + 0.06 * sk(s, 0))
		_: return
	var pr: float = nprog.get(i, 0.0)
	if n.k == "gen" and pr == 0.0:
		ev("msg", "发电机的响声引来了怪物，掩护维修的人")
		Eco.wave(self, w.np(i), 3 + crew.size())
	pr += rate
	nprog[i] = pr
	c.act = 0.3
	c.prog = pr
	if pr < 1.0: return
	c.prog = 0.0
	match n.k:
		"ore", "plant", "relic":
			_loot(s, n.it, n.n)
			train(s, 3, 4.0)
			gain(3)
			if n.k == "ore": stat("mine", n.n)
			Q.main_event(self, "mine", n.it, n.n)
			Q.gather(self)
			_set_node(i, n.cd)
		"crate":
			var dg: int = w.poi[n.poi].d if n.poi >= 0 else 2
			pay(rng.randi_range(8, 20) * dg)
			_loot(s, "scrap", rng.randi_range(2, 4))
			var tb := [["medkit", 1], ["bandage", 3], ["o2", 2], ["flare", 2], ["nail", 25], ["cell", 30], ["copper", 4]]
			if dg >= 2: tb.append_array([["titan", 3], ["lumen", 2], ["stim", 1], ["tea", 3], ["ammo", 1]])
			if dg >= 3: tb.append_array([["titan", 5], ["charge", 3], ["parts", 3], ["fuel", 1], ["suit1", 1], ["tank1", 1], ["fins1", 1]])
			if dg >= 4: tb.append_array([["obsid", 3], ["relic", 1], ["glass", 3], ["cutter2", 1], ["suit2", 1]])
			var g: Array = tb[rng.randi() % tb.size()]
			_loot(s, g[0], g[1])
			gain(5 + 3 * dg)
			stat("crate")
			if n.poi >= 0 and w.poi[n.poi].k == "wreck": Q.main_event(self, "crate", 0, 1)
			_set_node(i, n.cd)
		"gen":
			P.fac[n.poi] = 1
			mark("fac")
			_set_node(i, 0.0)
			pay(150)
			gain(60)
			stat("fac")
			for k in w.poi.size():
				if w.poi[k].p.distance_to(w.poi[n.poi].p) < 620.0: discover(k, false)
			ev("fac", n.poi)
			Q.main_event(self, "fac", 0, 1)
			want_save = true
func _loot(s: int, id: String, n: int) -> void:
	var left := give(s, id, n)
	ev("loot", [s, id, n - left])
	if left > 0: ev("say", [s, "背包满了，先回船卸货"])
func discover(i: int, msg := true) -> void:
	if P.poi.has(i): return
	P.poi[i] = 1
	mark("poi")
	stat("poi")
	gain(8)
	if msg: ev("found", i)
func _reveal(silent := false) -> void:
	for i in w.poi.size():
		if P.poi.has(i): continue
		var r: float = 185.0 + 18.0 * up("sonar")
		var d := Vector2(pos.x - w.poi[i].p.x, pos.z - w.poi[i].p.z).length()
		var ok := d < r
		for c in crew.values():
			if c.out and c.p.distance_to(w.poi[i].p) < 70.0: ok = true
		if ok:
			if silent: P.poi[i] = 1
			else: discover(i)

# ---------- 开火 ----------
func fire(s: int, from: Vector3, to: Vector3, hits: Array) -> void:
	if not crew.has(s) or phase != 0: return
	var c: Dictionary = crew[s]
	if c.dead > 0.0: return
	var mul := (1.0 + 0.04 * sk(s, 1)) * (1.3 if c.stim > 0.0 else 1.0)
	if c.st in [TURRET, BELLY]:
		if ammo < 1.0 or docked >= 0: return
		ammo -= 1.0
		ev("shot", [s, from, to, 1])
		if hits.size() > 0: damage(int(hits[0]), 22.0 * (1.0 + 0.25 * up("gun")) * mul, s)
		return
	var f := prof(s)
	var id: String = f.hot[c.sel]
	if id == "" or D.IT[id].c != "gun" or has(s, id) < 1: return
	var g: Dictionary = D.IT[id]
	if g.has("am") and not take(s, g.am, 1): return
	ev("shot", [s, from, to, 0 if c.out else 2])
	if g.has("spl") and c.out:
		ev("boom", to)
		for m in mobs.keys():
			if mobs.has(m) and mobs[m].st != 3 and mobs[m].p.distance_to(to) < g.spl + D.MOB[mobs[m].t].r: damage(m, g.dmg * mul, s)
	else:
		for i in mini(hits.size(), g.get("pel", g.get("prc", 1))):
			damage(int(hits[i]), g.dmg * mul, s)
			_effect(int(hits[i]), g, (to - from).normalized())
func _effect(id: int, g: Dictionary, dir: Vector3) -> void:
	if not mobs.has(id): return
	var m: Dictionary = mobs[id]
	var k := 0.3 if m.t in D.BOSSES or m.el else 1.0
	m.stun = maxf(m.stun, g.get("stun", 0.0) * k)
	m.slow = maxf(m.slow, g.get("slow", 0.0) * k)
	m.dot = maxf(m.dot, g.get("dot", 0.0))
	if g.has("knock") and m.t not in D.GROUND and m.st != 3:
		m.v = dir * g.knock * k
		m.rec = 0.6
		if m.st == 2 and m.t in D.LATCH: m.st = 0
func damage(id: int, d: float, s: int) -> void:
	if not mobs.has(id): return
	var m: Dictionary = mobs[id]
	if m.t == D.BONE and m.st != 2: d *= 0.35 # 骨甲
	m.hp -= d
	m.seen = 25.0
	train(s, 1, 0.5)
	if m.hp > 0.0: return
	var t: int = m.t
	ev("kill", [t, m.p, m.st == 3])
	mobs.erase(id)
	gain(D.MOB[t].xp * (4 if m.el else 1))
	if t not in D.PASSIVE: stat("kill")
	if D.MOB[t].gel > 0: stow("gel", D.MOB[t].gel)
	if t == PUFF_T: Eco.explode(self, m.p)
	if t in D.BOSSES:
		stat("boss")
		stow("relic", 2)
		pay(250)
		P.boss[t] = time + 1200.0
		mark("boss")
		ev("msg", "击败首领：%s！灯币 +250，古灯残件 +2" % D.MOB[t].n)
		Q.main_event(self, "boss", t, 1)
		want_save = true
	if t in D.BIG and t not in D.PASSIVE:
		pay(80)
		ev("msg", "击退巨型怪物：%s，灯币 +80" % D.MOB[t].n)
	Q.killed(self, m)
const PUFF_T := 4

# ---------- 每帧 ----------
func step(dt: float) -> void:
	if phase != 0: return
	time += dt
	_free_helm()
	_ship(dt)
	_air(dt)
	_crew(dt)
	Eco.step(self, dt)
	Q.step(self, dt)
	if int(time * 2.0) != int((time - dt) * 2.0): _reveal()
	if hull <= 0.0 or water[0] + water[1] + water[2] + water[3] > 10.2:
		if quick:
			phase = 2
			ev("end", 2)
		else: rescue()
	elif quick and lit[0] >= 1.0 and lit[1] >= 1.0 and lit[2] >= 1.0 and docked == 0:
		phase = 1
		quick = false
		ev("end", 1)

# 自由航行里沉船不会结束：被拖回上一个站点，损失一部分家当
func rescue() -> void:
	var lose := mini(300, int(P.coins * 0.15))
	P.coins -= lose
	for k in P.hold.keys():
		if D.IT[k].c in ["mat", "good"]:
			P.hold[k] = int(P.hold[k] * 0.7)
			if P.hold[k] <= 0: P.hold.erase(k)
	for k in ["coins", "hold"]: mark(k)
	mobs.clear()
	shots.clear()
	leaks.fill(0.0)
	water = [0.0, 0.0, 0.0, 0.0]
	hull = max_hull() * 0.8
	fuel = maxf(fuel, 60.0)
	ammo = maxf(ammo, 500.0) # 保底能防身，避免越沉越穷
	output = 0.6
	doors = [true, true, true]
	pump = true
	temp = 40.0
	burn = [0.0, 0.0, 0.0, 0.0]
	oxy = [100.0, 100.0, 100.0, 100.0]
	batt = 100.0
	big_t = 40.0
	mid_t = 25.0
	for i in 4: cond[i] = maxf(cond[i], 80.0)
	for s in crew:
		var c: Dictionary = crew[s]
		c.out = false
		c.st = NONE
		c.dead = 0.0
		c.hp = 100.0
		c.air = 100.0
		c.psn = 0.0
		c.bleed = 0.0
		c.p = Vector3(-0.8 + s * 0.8, 0.1, 1.5)
		ev("respawn", [s, c.p])
	var t := dock_xf(P.last)
	pos = t.origin
	yaw = t.basis.get_euler().y
	dock(P.last)
	ev("rescue", lose)

func latched(t: int) -> int:
	var k := 0
	for m in mobs.values():
		if m.t == t and m.st == 2: k += 1
	return k

func _ship(dt: float) -> void:
	emp = maxf(0.0, emp - dt)
	storm = maxf(0.0, storm - dt)
	coil = maxf(0.0, coil - dt)
	bump_cd -= dt
	deep_cd -= dt
	if docked >= 0:
		var t := dock_xf(docked)
		var k := minf(1.0, dt * 1.6)
		pos = pos.lerp(t.origin, k)
		yaw = lerp_angle(yaw, t.basis.get_euler().y, k)
		speed = 0.0
		vy = 0.0
		turn = 0.0
		ratio = lerpf(ratio, 1.0, k)
		batt = minf(100.0, batt + dt * 8.0)
		temp = move_toward(temp, 40.0, dt * 4.0)
		for i in 4: water[i] = maxf(0.0, water[i] - dt * 0.15)
		for i in LEAKS: leaks[i] = maxf(0.0, leaks[i] - dt * 0.05)
		return
	# 电力
	var eff: float = (0.25 + 0.75 * cond[3] / 100.0) * clampf(1.4 - water[3] * 0.5, 0.2, 1.0)
	var pw := output * 130.0 * (1.0 + 0.18 * up("reactor")) * eff if fuel > 0.0 else 0.0
	pw -= latched(D.VEIL) * 22.0
	if emp > 0.0: pw *= 0.2
	if storm > 0.0: pw *= 0.7
	var need := 14.0 + absf(ctrl.y) * 45.0 + (20.0 if pump else 0.0) + (10.0 if lights else 0.0) + (14.0 if sonar == 1 else 0.0)
	# 备用电池：反应堆多发的电存起来，不够时补上；电磁干扰期间接不上
	if emp <= 0.0:
		if pw >= need: batt = minf(100.0, batt + minf((pw - need) * 0.04, 1.4) * dt)
		elif batt > 0.0:
			var add := minf(need - pw, 45.0)
			batt = maxf(0.0, batt - add * 0.03 * dt)
			pw += add
	ratio = lerpf(ratio, clampf(pw / need, 0.05, 1.0), minf(1.0, dt * 2.0))
	fuel = maxf(0.0, fuel - output * dt * 0.15 * (1.0 - 0.12 * up("reactor")))
	var tt: float = 22.0 + (output * 105.0 if fuel > 0.0 else 0.0) + (100.0 - cond[3]) * 0.12 - water[3] * 6.0 # 默认功率不会失控，进水还能降温
	temp = move_toward(temp, tt, dt * 3.0)
	if temp > 100.0:
		cond[3] = maxf(0.0, cond[3] - dt * 4.0)
		if rng.randf() < dt * 0.12: hit_room(3, 6.0)
		if rng.randf() < dt * 0.03: ignite(3)
	# 运动
	var hc: float = 0.4 + 0.6 * cond[0] / 100.0
	var ts := top_speed() * (0.4 if latched(D.EEL) > 0 else 1.0) * (0.45 if latched(D.SQUID) > 0 else 1.0)
	speed = move_toward(speed, ctrl.y * (ts if ctrl.y > 0 else 4.0) * ratio * hc, dt * 3.0)
	turn = move_toward(turn, -ctrl.x * 0.55 * hc * (0.4 + 0.6 * ratio), dt * 0.7)
	var fl: float = (water[0] + water[1] + water[2] + water[3]) / 4.0
	vy = move_toward(vy, ctrl.z * 5.0 * hc - fl * 1.3 - (3.4 if latched(D.SQUID) > 0 else 0.0), dt * 3.0) # 拽渊乌贼会把船往下拖
	yaw += turn * dt
	pos += -Basis(Vector3.UP, yaw).z * speed * dt + Vector3(0, vy * dt, 0)
	pos.x = clampf(pos.x, -1420.0, 1420.0)
	pos.z = clampf(pos.z, -1420.0, 1420.0)
	pos.y = minf(pos.y, World.TOP)
	P.stat.dist = P.stat.get("dist", 0.0) + absf(speed) * dt * 0.001
	if int(P.stat.dist) > int(P.stat.dist - absf(speed) * dt * 0.001): stat("dist", 0.0)
	var x := xf()
	for z in [-10.5, -5.0, 0.0, 5.0, 9.5]:
		var q: Vector3 = x * Vector3(0, 1.4, z)
		var mv := Vector3.ZERO
		var pen := w.h(q.x, q.z) + 3.3 - q.y
		if pen > 0.0:
			var nn := w.normal(q.x, q.z)
			mv = nn * minf(pen * nn.y + 0.02, 0.6)
			vy = maxf(vy, 0.0)
		var l := w.lid(q.x, q.z)
		if l.x < 1e5 and q.y > l.x - 3.3 and q.y < l.y + 3.0:
			if q.y < (l.x + l.y) * 0.5:
				mv.y -= minf(0.4, q.y - l.x + 3.3)
				vy = minf(vy, 0.0)
			else:
				mv.y += 0.4
				vy = maxf(vy, 0.0)
		var o := w.push(q, 3.0) - q
		if o.length() > 0.01: mv += o.limit_length(0.5)
		if mv != Vector3.ZERO:
			pos += mv
			var imp := absf(speed) + absf(vy) * 0.6
			if imp > 3.0 and bump_cd <= 0.0:
				bump_cd = 1.5
				hit_room(room_of(z), minf(imp, 9.0) * 1.3)
				if cruise:
					cruise = false
					ev("msg", "撞到障碍，巡航已中断")
			speed *= 0.9
	# 水压
	var over := depth(pos.y) - crush()
	if over > 0.0 and deep_cd <= 0.0:
		deep_cd = clampf(7.0 - over * 0.08, 2.0, 7.0)
		hit_room(rng.randi() % 4, 6.0 + over * 0.12)
		ev("deep")
	# 进水
	# 每个破口都单独进水，越深水压越大
	var press := clampf(0.8 + (depth(pos.y) - 200.0) / 350.0, 0.8, 1.4)
	for i in LEAKS:
		if leaks[i] > 0.0: water[i / 6] += leaks[i] * 0.05 * press * dt
	for i in 3:
		if doors[i]:
			var f: float = (water[i] - water[i + 1]) * minf(0.45, dt * 0.5)
			water[i] -= f
			water[i + 1] += f
	var wet := 0
	for q in water:
		if q > 0.0: wet += 1
	for i in 4:
		if pump and wet > 0: water[i] -= 0.055 * (1.0 + 0.35 * up("pump")) * ratio * cond[2] / 100.0 / wet * dt
		water[i] = clampf(water[i], 0.0, 2.8)
		var fk := int(water[i] > 0.5) + int(water[i] > 1.4) + int(water[i] > 2.3)
		if fk > flood[i]: ev("flood", [i, fk])
		flood[i] = fk
		if water[i] > 1.2: cond[i] = maxf(0.0, cond[i] - dt * 0.8)
	# 主动声呐：看得清，也会把怪物叫来
	ping_t -= dt
	if sonar == 1 and ping_t <= 0.0 and ratio > 0.3 and storm <= 0.0:
		ping_t = 4.5
		spawn_t -= 2.5
		for m in mobs.values():
			if m.t in D.PASSIVE or m.st == 3: continue
			if m.p.distance_to(pos) < (60.0 if m.t == D.LURE else 230.0): m.seen = maxf(m.seen, 14.0)
		ev("ping", pos)
	# 打捞
	var ar := 11.0 + 4.0 * up("arm")
	for i in w.nodes_near(pos, ar + 2.0):
		if w.nodes[i].k == "salv" and not gone(i) and (pos + Vector3(0, 1.4, 0)).distance_to(w.np(i)) < ar: _salvage(i)
	for c in crew.values():
		if c.out:
			for i in w.nodes_near(c.p, 3.5):
				if w.nodes[i].k == "salv" and not gone(i): _salvage(i)
func _salvage(i: int) -> void:
	var n := 4 + up("arm")
	var left := stow("scrap", n)
	pay(rng.randi_range(3, 8))
	_set_node(i, w.nodes[i].cd)
	ev("salvage", n - left)

func safe_air(p: Vector3) -> bool: # 点亮的信标、恢复的设施能补氧
	for i in w.near_poi(p.x, p.z):
		var q: Dictionary = w.poi[i]
		if q.k == "beacon" and lit[q.i] >= 1.0 and p.distance_to(q.p) < 22.0: return true
		if q.k == "fac" and P.fac.has(i) and p.distance_to(q.p) < 30.0: return true
		if q.k == "st" and p.distance_to(q.dock) < 25.0: return true
	return false

# 舱室空气和火灾
func _air(dt: float) -> void:
	fire_say -= dt
	for i in 4:
		if docked >= 0:
			burn[i] = maxf(0.0, burn[i] - dt * 0.2)
			oxy[i] = minf(100.0, oxy[i] + dt * 10.0)
			continue
		oxy[i] += (1.6 * ratio if ratio > 0.25 else 0.0) * dt - 0.15 * dt # 制氧机靠供电运转
		if burn[i] > 0.0:
			if water[i] > 0.3: burn[i] -= dt * 0.35 # 水能浇灭火
			elif oxy[i] < 12.0: burn[i] -= dt * 0.12 # 没氧气也烧不起来，关门能闷死它
			else: burn[i] += dt * 0.018
			burn[i] = clampf(burn[i], 0.0, 1.0)
			oxy[i] -= (1.0 + burn[i] * 4.0) * dt
			cond[i] = maxf(0.0, cond[i] - burn[i] * 1.8 * dt)
			hull = maxf(0.0, hull - burn[i] * 0.15 * dt)
			if burn[i] > 0.65:
				for j in [i - 1, i + 1]:
					if j >= 0 and j < 4 and doors[mini(i, j)] and rng.randf() < dt * 0.05: ignite(j, 0.2)
	for i in 3:
		if doors[i]:
			var f: float = (oxy[i] - oxy[i + 1]) * minf(0.45, dt * 0.35)
			oxy[i] -= f
			oxy[i + 1] += f
	for c in crew.values():
		if not c.out and c.dead <= 0.0 and not in_hall(c.p): oxy[room_of(c.p.z)] -= dt * 0.25
	for i in 4: oxy[i] = clampf(oxy[i], 0.0, 100.0)
	if fire_say <= 0.0 and oxy.min() < 30.0:
		fire_say = 20.0
		ev("oxy", oxy.find(oxy.min()))

func _crew(dt: float) -> void:
	for s in crew:
		var c: Dictionary = crew[s]
		c.act = maxf(0.0, c.act - dt)
		if c.act <= 0.0: c.prog = 0.0
		c.stim = maxf(0.0, c.stim - dt)
		if c.dead > 0.0:
			c.dead -= dt
			if c.dead <= 0.0:
				c.hp = 100.0
				c.air = 100.0
				c.dead = 0.0
				c.psn = 0.0
				c.bleed = 0.0
				c.out = false
				c.p = Vector3(0, 0.1, 1.5)
				ev("respawn", [s, c.p])
			continue
		if c.psn > 0.0:
			c.psn -= dt
			hurt(s, dt * 2.5, false)
			if c.dead > 0.0: continue
		if c.bleed > 0.0:
			c.bleed = maxf(0.0, c.bleed - dt)
			hurt(s, dt * 1.2, false)
			if c.dead > 0.0: continue
		if not c.out and not in_hall(c.p) and burn[room_of(c.p.z)] > 0.0:
			hurt(s, dt * (1.0 + 5.0 * burn[room_of(c.p.z)]))
			if c.dead > 0.0: continue
		if c.out:
			if safe_air(c.p): c.air = minf(100.0, c.air + dt * 12.0)
			else: c.air -= dt * 0.8 / eq(s, "tank", "air", 1.0) * (1.0 - 0.04 * sk(s, 2))
			if int(time) != int(time - dt): train(s, 2, 0.25)
			if depth(c.p.y) > eq(s, "suit", "dep", 320.0): hurt(s, dt * 3.5, false)
		elif in_hall(c.p):
			c.air = minf(100.0, c.air + dt * 35.0)
			c.hp = minf(100.0, c.hp + dt * 1.0)
		elif water[room_of(c.p.z)] > c.p.y + 1.6: c.air -= dt * 2.5
		elif oxy[room_of(c.p.z)] < 30.0: c.air -= dt * 4.0 # 舱里缺氧
		else: c.air = minf(100.0, c.air + dt * 35.0)
		if c.air <= 0.0:
			c.air = 0.0
			hurt(s, dt * 9.0, false)

# ---------- 打包 / 解包 ----------
func pack() -> PackedFloat32Array:
	var a := PackedFloat32Array([pos.x, pos.y, pos.z, yaw, speed, vy, turn, hull, output, temp, fuel, ratio, ammo, docked, 1.0 if lights else 0.0, 1.0 if pump else 0.0, storm, phase, time, trader.x, trader.y, trader.z, trader_t, 1.0 if cruise else 0.0, sonar, batt, coil, 1.0 if tlit[0] else 0.0, 1.0 if tlit[1] else 0.0])
	for d in doors: a.append(1.0 if d else 0.0)
	for v in water: a.append(v)
	for v in cond: a.append(v)
	for v in burn: a.append(v)
	for v in oxy: a.append(v)
	for v in leaks: a.append(v)
	for v in lit: a.append(v)
	a.append(crew.size())
	for s in crew:
		var c: Dictionary = crew[s]
		a.append_array([s, c.p.x, c.p.y, c.p.z, c.yaw, c.pitch, 1.0 if c.out else 0.0, c.st, c.hp, c.air, c.sel, c.dead, c.act, c.prog, c.psn, c.stim, 1.0 if c.torch else 0.0, c.bleed])
	return a
func pack_mobs() -> PackedFloat32Array:
	var a := PackedFloat32Array([mobs.size()])
	for id in mobs:
		var m: Dictionary = mobs[id]
		a.append_array([id, m.t, m.p.x, m.p.y, m.p.z, m.yaw, m.hp, m.st + (10.0 if m.el else 0.0) + (0.5 if m.mv else 0.0)])
	return a
func unpack(a: PackedFloat32Array) -> void:
	pos = Vector3(a[0], a[1], a[2]); yaw = a[3]; speed = a[4]; vy = a[5]; turn = a[6]
	hull = a[7]; output = a[8]; temp = a[9]; fuel = a[10]; ratio = a[11]; ammo = a[12]; docked = int(a[13])
	lights = a[14] > 0.5; pump = a[15] > 0.5; storm = a[16]; phase = int(a[17]); time = a[18]
	trader = Vector3(a[19], a[20], a[21]); trader_t = a[22]; cruise = a[23] > 0.5; sonar = int(a[24]); batt = a[25]; coil = a[26]
	tlit = [a[27] > 0.5, a[28] > 0.5]
	var i := 29
	for k in 3: doors[k] = a[i + k] > 0.5
	i += 3
	for k in 4: water[k] = a[i + k]
	i += 4
	for k in 4: cond[k] = a[i + k]
	i += 4
	for k in 4: burn[k] = a[i + k]
	i += 4
	for k in 4: oxy[k] = a[i + k]
	i += 4
	for k in LEAKS: leaks[k] = a[i + k]
	i += LEAKS
	for k in 7: lit[k] = a[i + k]
	i += 7
	var n := int(a[i]); i += 1
	var seen := {}
	for k in n:
		var s := int(a[i])
		seen[s] = true
		crew[s] = {"p": Vector3(a[i+1], a[i+2], a[i+3]), "yaw": a[i+4], "pitch": a[i+5], "out": a[i+6] > 0.5, "st": int(a[i+7]), "hp": a[i+8], "air": a[i+9], "sel": int(a[i+10]), "dead": a[i+11], "act": a[i+12], "prog": a[i+13], "psn": a[i+14], "stim": a[i+15], "torch": a[i+16] > 0.5, "bleed": a[i+17]}
		i += 18
	for s in crew.keys():
		if not seen.has(s): crew.erase(s)
func unpack_mobs(a: PackedFloat32Array) -> void:
	var nm := {}
	var i := 1
	for k in int(a[0]):
		nm[int(a[i])] = {"t": int(a[i+1]), "p": Vector3(a[i+2], a[i+3], a[i+4]), "yaw": a[i+5], "hp": a[i+6], "st": int(a[i+7]) % 10, "el": a[i+7] >= 10.0, "mv": fmod(a[i+7], 1.0) > 0.2}
		i += 8
	mobs = nm
