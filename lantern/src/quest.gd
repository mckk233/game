extends RefCounted
# 主线、委托、随机事件。任务状态 st：0 进行中 1 已完成待领赏
const D := preload("res://src/data.gd")
const Eco := preload("res://src/eco.gd")
const CARGO := ["密封药箱", "信件袋", "备用灯芯", "种苗恒温箱", "钻头组件", "旧航海图"]

static func poi_idx(s, k: String, maxd: int, from: Vector3) -> int:
	var a := []
	for i in s.w.kinds[k]:
		if s.w.poi[i].d <= maxd: a.append(i)
	if a.is_empty(): a = s.w.kinds[k].duplicate()
	a.sort_custom(func(x, y): return s.w.poi[x].p.distance_to(from) < s.w.poi[y].p.distance_to(from))
	return a[s.rng.randi() % mini(a.size(), 4)]
static func reward(s, q: Dictionary, base: float, from: Vector3) -> void:
	var d: float = q.p.distance_to(from) if q.has("p") else 200.0
	q.coin = int((base + d * 0.12) * (1.0 + 0.3 * (q.dg - 1)))
	q.xp = 25 + q.dg * 15

static func make(s, st: int, force := "") -> Dictionary:
	var here: Vector3 = s.dock_xf(st).origin
	var lv: int = s.level()
	var maxd := clampi(1 + lv / 2 + (1 if st in [2, 3] else 0) + (2 if st in [4, 5] else 0), 1, 5)
	var types := ["haul", "ore", "hunt", "box", "scan", "fix", "sos", "elite", "clear", "sweep"]
	if lv >= 4: types.append("boss")
	var t: String = force if force != "" else types[s.rng.randi() % types.size()]
	var q := {"id": s.P.qid, "t": t, "from": st, "need": 1, "have": 0, "st": 0, "dg": 1, "tl": 0.0}
	s.P.qid += 1
	match t:
		"haul":
			var to: int = s.rng.randi() % 6
			while to == st: to = s.rng.randi() % 6
			q.to = to
			q.p = s.dock_xf(to).origin
			q.dg = clampi(s.w.poi[s.w.kinds.st[to]].d, 1, 4)
			q.ti = "运送：" + CARGO[s.rng.randi() % CARGO.size()]
			q.de = "送到%s，停靠后自动交付" % D.ST[to].n
			reward(s, q, 70, here)
		"ore":
			var ms := ["copper", "gel", "scrap", "titan", "lumen"] if maxd >= 3 else ["copper", "gel", "scrap"]
			q.it = ms[s.rng.randi() % ms.size()]
			q.need = s.rng.randi_range(8, 14) if D.IT[q.it].p < 20 else s.rng.randi_range(5, 9)
			q.dg = 1 if D.IT[q.it].p < 20 else 3
			q.ti = "收购：%s ×%d" % [D.IT[q.it].n, q.need]
			q.de = "货舱里备齐后停靠任意站点，自动交付"
			q.coin = int(D.IT[q.it].p * q.need * 1.9 + 40)
			q.xp = 30 + q.dg * 10
		"hunt":
			var b: int = s.w.biome(here.x, here.z)
			if s.rng.randf() < 0.5:
				for i in 12:
					var c: int = s.rng.randi() % 8
					if D.BIO[c].d <= maxd: b = c; break
			q.m = Eco.pick(s, b, true)
			if q.m == D.NEST: q.m = D.RAM
			q.need = s.rng.randi_range(3, 6)
			q.dg = D.BIO[b].d
			var c2: Vector2 = D.BIO[b].c
			q.p = Vector3(c2.x, D.BIO[b].y, c2.y)
			q.ti = "清剿：%s ×%d" % [D.MOB[q.m].n, q.need]
			q.de = "常出没于%s。%s" % [D.BIO[b].n, D.MOB[q.m].tip]
			q.coin = int((60 + 26 * q.need) * (1.0 + 0.3 * (q.dg - 1)))
			q.xp = 30 + q.dg * 18
		"boss":
			q.m = D.BOSSES[s.rng.randi() % D.BOSSES.size()]
			var c2: Vector2 = D.BOSS_AT[q.m]
			q.p = Vector3(c2.x, s.w.h(c2.x, c2.y) + 15.0, c2.y)
			q.dg = 5
			q.ti = "悬赏首领：" + D.MOB[q.m].n
			q.de = D.MOB[q.m].tip
			q.coin = 900
			q.xp = 180
		"elite": # 猎杀：有名字的强化个体，守在固定地点
			var i := poi_idx(s, ["wreck", "mine", "fall"][s.rng.randi() % 3], maxd, here)
			var o: Dictionary = s.w.poi[i]
			var opt := []
			for k in D.BIO[o.bio].mob:
				if k in D.ELITE: opt.append(k)
			q.m = opt[s.rng.randi() % opt.size()] if opt.size() > 0 else D.RAM
			q.p = o.p + Vector3(0, 24, 0)
			q.dg = o.d
			q.ti = "猎杀：%s%s" % [["独眼", "老疤", "碎灯", "沉默", "饥饿", "断鳍"][s.rng.randi() % 6], D.MOB[q.m].n]
			q.de = "%s附近的强化个体，体型更大、血量 3.5 倍。%s" % [o.n, D.MOB[q.m].tip]
			reward(s, q, 260, here)
			q.xp += 40
		"clear": # 清除：打掉所有孵巢
			var i := poi_idx(s, ["wreck", "mine", "fall"][s.rng.randi() % 3], maxd, here)
			var o: Dictionary = s.w.poi[i]
			q.m = D.NEST
			q.need = 2 + int(o.d > 2)
			q.p = o.p + Vector3(0, 4, 0)
			q.dg = o.d
			q.ti = "清除：%s的孵巢" % o.n
			q.de = "打掉 %d 个孵巢。它们会不断孵出小怪，下灯炮和出舱都能打" % q.need
			reward(s, q, 220, here)
			q.xp += 30
		"sweep": # 肃清：某片海域里打什么都算
			var b := 0
			for i in 20:
				b = s.rng.randi() % 8
				if D.BIO[b].d <= maxd: break
			if D.BIO[b].d > maxd: b = 0
			q.b = b
			q.need = 6 + s.rng.randi() % 5
			q.dg = D.BIO[b].d
			q.p = Vector3(D.BIO[b].c.x, D.BIO[b].y + 20.0, D.BIO[b].c.y)
			q.ti = "肃清：" + D.BIO[b].n
			q.de = "在这片海域击杀 %d 只敌对怪物，种类不限。开主动声呐能把它们引来" % q.need
			reward(s, q, 150 + q.need * 12, here)
		"box", "scan", "fix", "sos":
			var k: String = {"box": "wreck", "scan": "cave", "fix": "mine", "sos": "wreck"}[t]
			if t == "scan" and s.rng.randf() < 0.4: k = "fall"
			if t == "sos" and s.rng.randf() < 0.5: k = "cave"
			var i := poi_idx(s, k, maxd, here)
			var o: Dictionary = s.w.poi[i]
			q.poi = i
			q.p = o.spot
			q.dg = o.d
			q.node = 1
			match t:
				"box": q.ti = "打捞航行记录仪"; q.lab = "取下记录仪"; q.ic = "crate"
				"scan": q.ti = "布设探测仪"; q.lab = "布设探测仪"; q.ic = "sonar"
				"fix": q.ti = "抢修矿区水泵"; q.lab = "抢修水泵"; q.ic = "wrench"; q.need = 2; q.de = ""
				"sos":
					q.ti = "救援被困船员"
					q.lab = "破拆救生舱"
					q.ic = "med"
					q.tl = s.time + 900.0
			q.de = "%s（%s）。出舱靠近，长按完成，再停靠任意站点领赏" % [o.n, D.BIO[o.bio].n]
			q.need = 1
			reward(s, q, 130 if t != "sos" else 190, here)
	return q

static func board(s, st: int) -> void:
	if st == D.TRADER: return
	if s.P.bt.get(st, -1e9) + 420.0 > s.time and s.P.board.get(st, []).size() > 0: return
	var a := []
	var used := {}
	var fight := ["hunt", "elite", "clear", "sweep"]
	while a.size() < 7:
		var q := make(s, st, fight[a.size()] if a.size() < 4 else "") # 每次至少 4 个战斗委托
		if used.get(q.t, 0) >= 2: continue
		used[q.t] = used.get(q.t, 0) + 1
		if q.t == "sos": q.tl = 900.0 # 接下时才开始计时
		a.append(q)
	s.P.board[st] = a
	s.P.bt[st] = s.time
	s.mark("board")
static func take(s, who: int, id: int) -> void:
	var b: Array = s.P.board.get(s.docked, [])
	if s.P.quests.size() >= 5: s.ev("say", [who, "最多同时接 5 个委托"]); return
	for q in b:
		if q.id == id:
			b.erase(q)
			if q.tl > 0.0: q.tl = s.time + 900.0
			s.P.quests.append(q)
			s.mark("quests")
			s.mark("board")
			s.ev("msg", "接下委托：" + q.ti)
			return
static func drop(s, id: int) -> void:
	for q in s.P.quests:
		if q.id == id:
			s.P.quests.erase(q)
			s.mark("quests")
			s.ev("msg", "已放弃：" + q.ti)
			return
static func work(s, who: int, id: int) -> void:
	var c: Dictionary = s.crew[who]
	if not c.out: return
	for q in s.P.quests:
		if q.id != id or q.st != 0 or not q.has("node") or c.p.distance_to(q.p) > 7.0: continue
		var key := "q%d" % id
		var pr: float = s.nprog.get(key, 0.0)
		if pr == 0.0 and q.t in ["fix", "box"]:
			s.ev("msg", "动静惊动了附近的怪物")
			Eco.wave(s, q.p, 1 + q.dg + s.crew.size() / 2)
		pr += 0.02 * (2.0 if s.has(who, "wrench") else 1.0) * (1.0 + 0.06 * s.sk(who, 0))
		s.nprog[key] = pr
		c.act = 0.3
		c.prog = pr
		if pr >= 1.0:
			s.nprog.erase(key)
			q.have = 1
			q.st = 1
			q.tl = 0.0
			s.mark("quests")
			s.train(who, 0, 5.0)
			s.ev("qdone", q.ti)
			if q.get("free", false): _reward(s, q)
		return
static func killed(s, m: Dictionary) -> void:
	for q in s.P.quests:
		if q.st != 0: continue
		if (q.t in ["hunt", "boss"] and q.m == m.t) or (q.t in ["elite", "clear"] and m.qid == q.id) or (q.t == "sweep" and m.t not in D.PASSIVE and s.w.biome(m.p.x, m.p.z) == q.b):
			q.have += 1
			if q.have >= q.need:
				q.st = 1
				s.ev("qdone", q.ti)
			s.mark("quests")
static func gather(_s) -> void: pass
static func _reward(s, q: Dictionary) -> void:
	s.P.quests.erase(q)
	s.mark("quests")
	s.pay(q.coin)
	s.gain(q.xp)
	s.stat("quest")
	s.ev("qpaid", [q.ti, q.coin, q.xp])
static func on_dock(s, i: int) -> void:
	for q in s.P.quests.duplicate():
		if q.t == "haul":
			if q.to == i: _reward(s, q)
		elif q.t == "ore":
			if s.unstow(q.it, q.need): _reward(s, q)
		elif q.st == 1: _reward(s, q)
	board(s, i)
	main_event(s, "dock", i, 1)

# ---------- 主线 ----------
static func main_def(s) -> Dictionary:
	return D.MAIN[s.P.main] if s.P.main < D.MAIN.size() else {}
static func main_event(s, k: String, a, n: int) -> void:
	var m := main_def(s)
	if m.is_empty() or m.k != k: return
	match k:
		"mine":
			if a != m.it: return
			s.P.have += n
		"lit":
			if a != m.b: return
			s.P.have = 1
		"dock":
			if a != m.st: return
			s.P.have = 1
		"up":
			if a != m.up: return
			s.P.have = n
		"boss":
			if a != m.m: return
			s.P.have += 1
		_: s.P.have += n
	s.mark("have")
	if s.P.have >= m.get("n", 1): _next(s, m)
static func _next(s, m: Dictionary) -> void:
	s.pay(m.c)
	s.gain(m.x)
	s.ev("chapter", [m.ti, m.c, m.x])
	s.P.main += 1
	s.P.have = 0
	s.mark("main")
	s.mark("have")
	s.want_save = true
	# 已经提前做完的章节直接结算
	var n := main_def(s)
	if n.is_empty(): s.ev("final"); return
	match n.k:
		"lit": if s.lit[n.b] >= 1.0: main_event(s, "lit", n.b, 1)
		"up": if s.up(n.up) >= n.n: main_event(s, "up", n.up, s.up(n.up))
		"fac": if s.P.fac.size() >= n.n: main_event(s, "fac", 0, s.P.fac.size())
		"dock": if s.docked == n.st: main_event(s, "dock", n.st, 1)
static func main_target(s): # 当前主线要去的地方
	var m := main_def(s)
	if m.is_empty(): return null
	match m.k:
		"lit": return s.beacon(m.b) + Vector3(0, 4, 0)
		"dock": return s.dock_xf(m.st).origin
		"up": return s.dock_xf(s.P.last).origin
		"boss":
			var c: Vector2 = D.BOSS_AT[m.m]
			return Vector3(c.x, s.w.h(c.x, c.y) + 15.0, c.y)
	for q in s.w.poi:
		if q.n == m.get("poi", ""): return q.p + Vector3(0, 4, 0)
	return null

# ---------- 随机事件 ----------
static func step(s, dt: float) -> void:
	for q in s.P.quests.duplicate():
		if q.tl > 0.0 and q.tl < s.time:
			s.P.quests.erase(q)
			s.mark("quests")
			s.ev("msg", "委托超时：" + q.ti)
	if s.trader_t > 0.0 and s.docked != D.TRADER:
		s.trader_t -= dt
		if s.trader_t <= 0.0: s.ev("msg", "漂流商船开走了")
	if s.docked >= 0: return
	# 猎杀和清除的目标：靠近才出现，走远消失后再来还会在
	s.qchk -= dt
	if s.qchk <= 0.0:
		s.qchk = 1.0
		for q in s.P.quests:
			if q.t not in ["elite", "clear"] or q.st != 0: continue
			var near: bool = s.pos.distance_to(q.p) < 135.0
			for c in s.crew.values():
				if c.out and c.p.distance_to(q.p) < 90.0: near = true
			if not near: continue
			var on := false
			for m in s.mobs.values():
				if m.qid == q.id: on = true
			if on: continue
			for i in q.need - q.have:
				var a: float = i * 2.1 + q.id
				Eco.spawn(s, q.m, q.p + (Vector3(cos(a), 0, sin(a)) * 23.0 if q.t == "clear" else Vector3.ZERO), q.t == "elite", q.id)
			s.ev("rand", [q.ti, "目标就在附近"])
	s.ev_t -= dt
	if s.ev_t > 0.0: return
	s.ev_t = s.rng.randf_range(150, 260)
	event(s, ["wave", "sos", "trader", "quake", "storm", "drift", "herd"][s.rng.randi() % 7])
static func event(s, k: String) -> void:
	var a: float = s.rng.randf() * TAU
	var b: int = s.w.biome(s.pos.x, s.pos.z)
	match k:
		"wave":
			if Eco.safe(s, s.pos): return
			Eco.wave(s, s.pos, 2 + D.BIO[b].d + s.crew.size() / 2)
			s.ev("rand", ["怪潮逼近", "一群怪物正朝你们游来，炮手就位"])
		"sos":
			if s.P.quests.size() >= 6: return
			var i := poi_idx(s, "wreck" if s.rng.randf() < 0.5 else "cave", mini(5, D.BIO[b].d + 1), s.pos)
			var o: Dictionary = s.w.poi[i]
			var q := {"id": s.P.qid, "t": "sos", "from": -1, "need": 1, "have": 0, "st": 0, "dg": o.d, "tl": s.time + 600.0, "node": 1, "free": true, "poi": i, "p": o.spot, "ti": "求救信号", "lab": "破拆救生舱", "ic": "med", "de": "%s传来求救，10 分钟内赶到，救出立即领赏" % o.n, "coin": 150 + 70 * o.d, "xp": 60}
			s.P.qid += 1
			s.P.quests.append(q)
			s.mark("quests")
			s.ev("rand", ["收到求救信号", "%s有人被困，10 分钟内赶到" % o.n])
		"trader":
			var p: Vector3 = s.pos + Vector3(cos(a), 0, sin(a)) * 130.0
			p.x = clampf(p.x, -1250, 1250)
			p.z = clampf(p.z, -1250, 1250)
			p.y = s.w.h(p.x, p.z) + 26.0
			for i in s.w.near_poi(p.x, p.z):
				if Vector2(p.x - s.w.poi[i].p.x, p.z - s.w.poi[i].p.z).length() < s.w.poi[i].r + 25.0: return
			for q in 8: p.y = maxf(p.y, s.w.h(p.x + cos(q * PI / 4) * 14, p.z + sin(q * PI / 4) * 14) + 12.0)
			p.y = minf(p.y, 4.0)
			s.trader = p
			s.trader_t = 360.0
			s.ev("rand", ["漂流商船路过", "6 分钟内开过去停靠，能买到顶级装备"])
		"quake":
			s.ev("quake")
			s.ev("rand", ["海底地震", "矿层翻新了，附近的矿物重新露出来"])
			if s.pos.y - s.w.h(s.pos.x, s.pos.z) < 16.0: s.hit_room(s.rng.randi() % 4, 9.0)
			for i in s.w.nodes_near(s.pos, 400.0):
				if s.w.nodes[i].k == "ore" and s.gone(i): s._set_node(i, 0.01)
		"storm":
			s.storm = 45.0
			s.ev("rand", ["磁暴", "45 秒内声呐失灵，供电下降三成"])
		"drift":
			for i in s.w.nodes_near(s.pos, 420.0):
				if s.w.nodes[i].k == "salv" and s.gone(i): s._set_node(i, 0.01)
			s.pay(40)
			s.ev("rand", ["漂流物资带", "附近的漂浮物资重新出现，先捞到 40 灯币"])
		"herd":
			for i in 2: Eco.group(s, D.SHOAL, s.pos + Vector3(cos(a + i) * 50, 6, sin(a + i) * 50))
			Eco.spawn(s, D.TURT, s.pos + Vector3(cos(a) * 60, 10, sin(a) * 60))
			s.ev("rand", ["鱼群迁徙", "巨龟和鱼群经过，是补充生物胶的机会"])
