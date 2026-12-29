extends SceneTree
# 自动船员：真实航行、真实按键动作，走完主线并接委托、升级、买装备
var D = load("res://src/data.gd")
var S = load("res://src/sim.gd")
var Q = load("res://src/quest.gd")
var s
var log_n := {}
const DT := 1.0 / 30
func pump_ev():
	for e in s.events:
		log_n[e[0]] = log_n.get(e[0], 0) + 1
		if e[0] in ["chapter", "rescue", "final"]: print("  [%5.1fmin] %s %s lv%d coin %d hull %d ammo %d 伤害来源 %s" % [s.time / 60, e[0], e[1], s.level(), s.P.coins, s.hull, s.ammo, src]); src = {}
	s.events.clear()
var src := {}
func tick():
	var h0 = s.hull
	var b0 = s.bump_cd
	s.step(DT)
	if s.hull < h0 - 0.05:
		var c := "撞击" if s.bump_cd > b0 else "其他"
		if c == "其他":
			var bd := 45.0
			for m in s.mobs.values():
				var d: float = m.p.distance_to(s.pos)
				if d < bd: bd = d; c = D.MOB[m.t].n
			if s.depth(s.pos.y) > s.crush(): c = "超深"
			if s.temp > 100: c = "过热"
		src[c] = snappedf(src.get(c, 0.0) + h0 - s.hull, 0.1)
	var f := int(s.time / DT)
	if f % 3 == 0: # 3 号船员堵漏、修理
		var c = s.crew[2]
		if not c.out and c.dead <= 0:
			var did := false
			for i in 24:
				if s.leaks[i] > 0: s.act(2, "leak", i); did = true; break
			for i in 4:
				if not did and s.burn[i] > 0: s.act(2, "douse", i); did = true
			if not did:
				for i in 4:
					if s.cond[i] < 80: s.act(2, "fix", i); break
	if f % 12 == 0 and s.docked < 0: # 2 号船员开炮，舱内有蟹就用鱼枪
		var best := 75.0; var id := -1
		for m in s.mobs:
			var q = s.mobs[m]
			if q.st == 3: s.crew[1].st = 9; s.fire(1, Vector3.ZERO, q.p, [m]); s.crew[1].st = 1; id = -1; break
			if q.t in D.PASSIVE or (q.t == D.WYRM and q.st == 0): continue
			var d: float = q.p.distance_to(s.pos)
			if d < best: best = d; id = m
		if id >= 0 and s.rng.randf() < 0.55:
			if s.ammo < 3: s.act(1, "load", 0)
			s.crew[1].st = 1; s.fire(1, s.pos, s.mobs[id].p, [id])
	if f % 30 == 0 and s.docked < 0 and s.mobs.values().any(func(q): return q.st == 2 and q.t in D.LATCH): s.act(1, "coil", 0) # 有东西贴船就放电
	if f % 90 == 0:
		if s.fuel < 45: s.act(2, "feed", 0)
		if s.hull < s.max_hull() * 0.55 and s.P.hold.get("plate", 0) > 0: s.act(2, "fetch", ["plate", 1]); s.act(2, "use", "plate")
		if s.ammo < 300: s.act(1, "load", 0)
	pump_ev()
func go(t: Vector3, near: float, tmax := 900.0) -> bool:
	if s.docked >= 0: s.act(0, "undock", 0)
	s.act(0, "seat", 0)
	var t0 = s.time
	while s.time - t0 < tmax:
		if s.docked >= 0: shop(); s.act(0, "undock", 0); s.act(0, "seat", 0) # 被救援拖回港，补给后重新出发
		if s.crew[0].st != 0 and s.crew[0].dead <= 0: s.act(0, "seat", 0)
		var d := Vector2(t.x - s.pos.x, t.z - s.pos.z)
		if d.length() < near and absf(t.y - s.pos.y) < 14: s.ctrl = Vector3.ZERO; for i in 60: tick()
		if d.length() < near and absf(t.y - s.pos.y) < 14: return true
		var want := atan2(-d.x, -d.y)
		var need := -999.0
		for q in [0, 12, 24, 40, 60, 80]:
			var p = s.pos - Basis(Vector3.UP, s.yaw).z * q
			need = maxf(need, s.w.h(p.x, p.z) + 14.0)
			var l = s.w.lid(p.x, p.z)
			if l.x < 1e5: need = maxf(need, l.y + 9.0)
			for i in s.w.near_poi(p.x, p.z):
				if s.w.poi[i].k in ["st", "beacon", "mine", "wreck", "fac"] and Vector2(p.x - s.w.poi[i].p.x, p.z - s.w.poi[i].p.z).length() < 30: need = maxf(need, s.w.poi[i].p.y + (58 if s.w.poi[i].k == "st" else 26))
		var ty: float = t.y if d.length() < near + 6 else maxf(need, t.y)
		var a := angle_difference(s.yaw, want)
		s.ctrl = Vector3(clampf(-a * 2, -1, 1), (1.0 if absf(a) < 0.6 else 0.15) if d.length() > near * 0.6 else 0.0, clampf((ty - s.pos.y) * 0.3, -1, 1))
		tick()
	return false
func dive(who: int, p: Vector3, k: String, a, sec: float, until: Callable) -> void:
	var c = s.crew[who]
	var t0 = s.time
	while s.time - t0 < sec and not until.call():
		if c.dead > 0 or s.docked >= 0: tick(); continue
		if not c.out: s.act(who, "hatch", 0)
		c.p = p
		if c.air < 25 and s.has(who, "o2"): s.act(who, "use", "o2")
		if c.air < 15 or c.hp < 35: s.act(who, "use", "medkit"); c.out = false; c.p = Vector3(1.4, 0.1, 1.5); s.deposit(who); for i in 90: tick()
		if int(s.time / DT) % 3 == 0: s.act(who, k, a)
		tick()
	if c.out: c.p = s.xf() * S.HATCH; s.act(who, "hatch", 0)
func dockat(i: int) -> bool:
	var x = s.dock_xf(i)
	for n in 6:
		if not go(x.origin, 32.0): return false
		s.act(0, "seat", 0); s.act(0, "dock", 0); pump_ev()
		if s.docked == i: return true
	return false
func shop():
	for k in 3: s.crew[k].p = s.HALL + Vector3(0, 0.1, 0)
	s.act(0, "repair", 0); s.act(0, "refuel", 0)
	for q in [["copper", 12], ["gel", 8], ["lumen", 12], ["scrap", 25], ["titan", 12], ["obsid", 8]]: # 卖掉多余材料，别占满货舱
		var ex: int = s.P.hold.get(q[0], 0) - q[1]
		if ex > 0: s.act(0, "sell", [q[0], ex])
	for q in (s.P.board.get(s.docked, [])).duplicate():
		if q.t in ["haul", "hunt", "ore"] and q.dg <= 1 + s.level() / 2: s.act(0, "qtake", q.id)
	for id in ["cutter2", "suit1", "tank1", "suit2", "suit3"]:
		for k in 3:
			if s.has(k, id) == 0 and D.stock(s.docked).has(id) and s.P.coins > D.buy_price(s.docked, id) + 350 and (id != "cutter2" or k == 2):
				if D.IT[id].c in D.EQ:
					var cur: String = s.prof(k).eq[D.IT[id].c]
					if cur != "" and D.IT[cur].p >= D.IT[id].p: continue
				s.act(k, "buy", [id, 1]); s.act(k, "equip", id)
	for u in ["hull", "gun", "engine", "reactor", "plating", "pump"]:
		if s.P.coins > D.up_cost(u, s.up(u))[0] + 150: s.act(0, "up", u)
	for q in [["ammo", 4], ["fuel", 2], ["plate", 2]]:
		var lack: int = q[1] - s.P.hold.get(q[0], 0)
		if lack > 0 and s.P.coins > 60 * lack: s.act(0, "buy", [q[0], lack])
	for k in 3:
		for q in [["o2", 2], ["medkit", 2]]:
			if s.has(k, q[0]) < q[1] and s.P.coins > 150: s.act(k, "buy", [q[0], 1])
	for k in 3: s.act(k, "exit", 0)
	pump_ev()
func gather(it: String, n: int):
	for t in 14:
		if s.P.hold.get(it, 0) >= n: return
		var bi := -1; var bd := 1e9
		for i in s.w.nodes.size():
			var q = s.w.nodes[i]
			if q.it != it or q.k not in ["ore", "plant"] or s.gone(i): continue
			var p = s.w.np(i)
			if s.w.lid(p.x, p.z).x < 1e5 or s.depth(p.y) > s.crush() - 15: continue
			var d: float = p.distance_to(s.pos)
			if d < bd: bd = d; bi = i
		if bi < 0: return
		var p = s.w.np(bi)
		if not go(p + Vector3(0, 14, 0), 16.0): return
		for i in s.w.nodes_near(p, 45.0):
			if s.w.nodes[i].it == it and s.w.nodes[i].k in ["ore", "plant"] and not s.gone(i): dive(2, s.w.np(i) + Vector3(0, 1.5, 0), "node", i, 60, func(): return s.gone(i))
func _init():
	var seeds := [11, 2024]
	for a in OS.get_cmdline_user_args(): # 可分开跑：-- --seed=11
		if a.begins_with("--seed="): seeds = [int(a.substr(7))]
	for sd in seeds:
		s = S.new(); s.setup(sd); for k in 3: s.add_crew(k, "u%d" % k, "船员%d" % k)
		s.crew[1].st = 1
		log_n = {}
		print("== seed ", sd)
		var t0 := Time.get_ticks_msec()
		shop()
		var guard := 0
		while s.P.main < D.MAIN.size() and guard < 90 and s.time < 3600 * 5:
			guard += 1
			var m = D.MAIN[s.P.main]
			if s.docked >= 0: shop()
			var ok := true
			match m.k:
				"mine": gather("copper", 8 + s.P.hold.get("copper", 0))
				"lit":
					var b = s.beacon(m.b)
					ok = go(b + Vector3(0, 20, 0), 20.0)
					if ok: dive(2, b + Vector3(0, 4, 5), "light", m.b, 90, func(): return s.lit[m.b] >= 1.0)
				"dock": ok = dockat(m.st)
				"fac":
					var q = s.w.poi[s.w.kinds.fac[0]]
					ok = go(q.p + Vector3(0, 32, 0), 18.0)
					if ok: dive(2, s.w.np(q.gen) + Vector3(0, 0.5, 1), "node", q.gen, 120, func(): return s.gone(q.gen))
				"crate":
					var q = s.w.poi[s.w.kinds.wreck[0]]
					ok = go(q.p + Vector3(0, 30, 0), 18.0)
					if ok:
						for i in s.w.nodes_near(q.p, 40):
							if s.w.nodes[i].k == "crate" and not s.gone(i): dive(2, s.w.np(i) + Vector3(0, 1, 0), "node", i, 60, func(): return s.gone(i))
				"up":
					gather("scrap", 14)
					if m.n > 1: gather("titan", 5)
					if s.P.coins < D.up_cost("hull", s.up("hull"))[0] + 40: gather("copper", 20)
					dockat(s.P.last); for k in 3: s.crew[k].p = s.HALL
					for it in ["copper", "gel", "lumen"]: if s.P.coins < 700: s.act(0, "sell", [it, 40])
					s.act(0, "up", "hull"); pump_ev()
				"boss":
					var a = D.BOSS_AT[m.m]
					ok = go(Vector3(a.x, s.w.h(a.x, a.y) + 26, a.y), 25.0)
					var t1 = s.time
					while s.P.main < D.MAIN.size() and D.MAIN[s.P.main] == m and s.time - t1 < 400 and s.docked < 0: tick()
			if not ok: print("   ! 没到达 ", m.de, " pos ", s.pos)
		print("  章节 %d/%d 用时 %.0f 分 等级 %d 灯币 %d 升级 %s 任务 %d 击杀 %d 地点 %d 公里 %.1f 实际耗时 %ds" % [s.P.main, D.MAIN.size(), s.time / 60, s.level(), s.P.coins, s.P.up, s.P.stat.quest, s.P.stat.kill, s.P.stat.poi, s.P.stat.dist, (Time.get_ticks_msec() - t0) / 1000])
		print("  事件 ", log_n)
		# 存档往返
		var f = FileAccess.open("user://t%d.sav" % sd, FileAccess.WRITE); f.store_var(s.save_data()); f.close()
		var g = FileAccess.open("user://t%d.sav" % sd, FileAccess.READ); var d = g.get_var(); print("  存档 ", g.get_length(), " 字节")
		var s2 = S.new(); s2.setup(0, d); s2.add_crew(1, "u2", "船员2")
		print("  读档一致 ", s2.P.coins == s.P.coins, s2.P.up == s.P.up, s2.prof(1) == s.prof(2), s2.lit == s.lit, " 同图 ", s2.w.poi[9].p == s.w.poi[9].p, " 快照 ", s.pack().size() * 4, "B")
	quit()
