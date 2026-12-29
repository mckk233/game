extends SceneTree
var D = load("res://src/data.gd")
var S = load("res://src/sim.gd")
var Q = load("res://src/quest.gd")
var E = load("res://src/eco.gd")
var bad := 0
var n := 0
func ok(c: bool, t: String):
	n += 1
	if not c: bad += 1; print("FAIL ", t)
func fresh(q := false):
	var s = S.new(); s.setup(99, {}, q)
	for k in 3: s.add_crew(k, "u%d" % k, "c")
	s.spawn_t = 1e9; s.ev_t = 1e9; s.big_t = 1e9; s.mid_t = 1e9
	return s
func run(s, sec: float): for i in int(sec * 30): s.step(1.0 / 30)
func _init():
	var s = fresh()
	s.P.coins = 9999999; s.P.xp = 1e6; s.P.up.arm = 4
	for k in 3: s.crew[k].p = s.HALL
	# 每条配方
	for i in D.RC.size():
		var r = D.RC[i]; s.prof(0).bag = []
		for k in r[2]: s.P.hold[k] = r[2][k]
		var b4 = s.total(0, r[0]); s.act(0, "craft", i); ok(s.total(0, r[0]) == b4 + r[1], "配方 " + r[0])
	# 每站每件商品能买能卖
	for st in 7:
		s.trader_t = 999; s.trader = Vector3(300, -20, 900); s.docked = st
		for id in D.stock(st):
			s.prof(0).bag = []; s.P.hold = {}
			s.act(0, "buy", [id, 1]); ok(s.total(0, id) == 1, "购买 %d %s" % [st, id])
			var c = s.P.coins; s.act(0, "sell", [id, 1]); ok(s.total(0, id) == 0 and s.P.coins > c, "卖出 %d %s" % [st, id])
			ok(D.sell_price(st, id) <= D.buy_price(st, id), "同站倒卖套利 %d %s" % [st, id])
	# 装备
	for id in D.IT:
		if D.IT[id].c in D.EQ: s.prof(1).bag = [[id, 1]]; s.act(1, "equip", id); ok(s.prof(1).eq[D.IT[id].c] == id and s.has(1, id) == 0, "穿戴 " + id)
	ok(s.eq(1, "suit", "arm", 0.0) == 0.5 and s.eq(1, "tank", "air", 1.0) == 2.6, "装备属性生效"); s.act(1, "unequip", "suit"); ok(s.prof(1).eq.suit == "" and s.has(1, "suit3") == 1, "卸下")
	# 升级到顶
	s.docked = 0
	for u in D.UP:
		s.P.up[u] = 0
		for l in 4:
			for k in D.up_cost(u, l)[1]: s.P.hold[k] = 99
			s.act(0, "up", u); ok(s.up(u) == l + 1, "升级 %s %d" % [u, l + 1])
		s.act(0, "up", u); ok(s.up(u) == 4, "满级不再升 " + u)
	s.hull = 10; s.cond = [5.0, 5.0, 5.0, 5.0]; s.fuel = 5; s.ammo = 1; s.act(0, "repair"  , 0); s.act(0, "refuel", 0); ok(s.hull == s.max_hull() and s.fuel == 100 and s.ammo == s.mag() and s.cond[0] == 100, "维修补给")
	s.crew[0].hp = 10; s.act(0, "clinic", 0); ok(s.crew[0].hp == 100, "治疗点")
	# 存取
	s.P.hold = {"scrap": 10}; s.prof(0).bag = []; s.act(0, "fetch", ["scrap", 4]); s.act(0, "store", ["scrap", 1]); ok(s.has(0, "scrap") == 3 and s.P.hold.scrap == 7, "货舱存取")
	# 拖航
	s.P.poi[s.w.kinds.st[4]] = 1; s.act(0, "tow", 4); ok(s.docked == 4 and s.pos.distance_to(s.dock_xf(4).origin) < 1, "拖航")
	# 消耗品
	s = fresh(); s.act(0, "undock", 0); s.pos.y = 0
	for id in ["medkit", "o2", "antidote", "stim", "flare", "decoy", "bandage", "plate", "fuel", "ammo"]:
		s.prof(0).bag = [[id, 1]]; s.P.hold = {}; s.crew[0].hp = 20; s.crew[0].air = 20; s.hull = 40; s.fuel = 20; s.ammo = 2; s.act(0, "use", id); ok(s.has(0, id) == 0, "使用 " + id); if id == "fuel": ok(s.fuel == 70, "燃料棒 +50")
	ok(s.ammo == 502 and s.crew[0].stim > 0 and s.lures.size() == 2, "消耗品效果")
	# 每种委托：接 → 做 → 领赏
	for t in ["haul", "ore", "hunt", "boss", "box", "scan", "fix", "sos", "elite", "clear", "sweep"]:
		for rep in 6:
			s = fresh(); s.P.xp = 5000; s.crew[0].p = s.HALL
			var q = Q.make(s, 0, t); s.P.board[0] = [q]; s.act(0, "qtake", q.id); ok(s.P.quests.size() == 1, "接 " + t); q = s.P.quests[0]
			var c = s.P.coins
			match t:
				"haul": Q.on_dock(s, q.to)
				"ore": s.P.hold[q.it] = q.need; Q.on_dock(s, 2)
				"hunt", "boss":
					for i in q.need:
						var id = E.spawn(s, q.m, s.pos + Vector3(30, 10, 0)); s.damage(id, 99999, 1)
					ok(q.st == 1, "击杀计数"); Q.on_dock(s, 3)
				"elite", "clear":
					s.docked = -1; s.pos = q.p + Vector3(0, 30, 0); s.qchk = 0; s.step(0.03)
					var mine = s.mobs.keys().filter(func(k): return s.mobs[k].qid == q.id); ok(mine.size() == q.need, "%s 目标出现 %d/%d" % [t, mine.size(), q.need])
					if t == "elite" and mine.size() > 0: ok(s.mobs[mine[0]].hp > D.MOB[q.m].hp * 3, "精英更硬")
					for k in mine: s.damage(k, 1e6, 1)
					ok(q.st == 1, "完成 " + t); Q.on_dock(s, 1)
				"sweep":
					var bp = Vector3(D.BIO[q.b].c.x, -20, D.BIO[q.b].c.y)
					for i in 30: if s.w.biome(bp.x, bp.z) != q.b: bp += Vector3(37, 0, -23).rotated(Vector3.UP, i)
					for i in q.need: s.damage(E.spawn(s, 0, bp), 1e6, 1)
					ok(q.st == 1, "完成 sweep"); Q.on_dock(s, 1)
				_:
					s.docked = -1; s.crew[0].out = true; s.crew[0].p = s.w.solve(q.p, 0.9); ok(s.crew[0].p.distance_to(q.p) < 6.0, "%s 目标点可到达 %.1f" % [t, s.crew[0].p.distance_to(q.p)])
					ok(q.p.y > s.w.h(q.p.x, q.p.z) - 1.0, "%s 目标没埋进地里" % t)
					for i in 80: s.act(0, "qnode", q.id)
					ok(q.st == 1, "完成 " + t); Q.on_dock(s, 1)
			ok(s.P.quests.is_empty() and s.P.coins >= c + q.coin, "领赏 " + t)
	# 随机事件与漂流商船停靠
	for e in ["wave", "sos", "trader", "quake", "storm", "drift", "herd"]:
		s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-500, -10, 300); Q.event(s, e); ok(s.events.size() > 0, "事件 " + e); run(s, 3)
	s = fresh(); s.act(0, "undock", 0); var tr := false
	for i in 30:
		s.pos = Vector3(-300 + i * 9, -15, 700 - i * 20); Q.event(s, "trader")
		if s.trader_t > 0: tr = true; break
	ok(tr, "商船出现"); s.pos = s.trader + Vector3(20, 0, 0); s.speed = 0; s.act(0, "seat", 0); s.act(0, "dock", 0); ok(s.docked == 6, "停靠商船"); s.crew[1].p = s.HALL; s.P.coins = 9999; s.act(1, "buy", ["lance", 1]); ok(s.has(1, "lance") == 1, "商船买爆矛"); run(s, 5); s.act(0, "undock", 0); run(s, 400); ok(s.trader_t <= 0, "商船离开")
	# 每种怪物都能正常活动、造成影响、被打死
	for t in D.MOB.size():
		s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(300, 0, 150); s.pos.y = s.w.h(300, 150) + 22; s.crew[2].out = true; s.crew[2].p = s.pos + Vector3(9, -2, 0); s.speed = 0
		if t in [6, 11, 21]: s.crew[2].p.y = s.w.h(309, 150) + 2
		var off := Vector3(34, 6, 0) if t not in [6, 11] else Vector3(14, 0, 0)
		var id = E.spawn(s, t, s.pos + off); if t in [6, 11, 21]: s.mobs[id].p = Vector3(318, s.w.h(318, 150) + 1.7, 150); s.mobs[id].home = s.mobs[id].p
		if t in D.PASSIVE: s.mobs[id].seen = 60
		if t == D.NOX: s.lights = false; s.crew[2].torch = false
		if t == D.GULP: s.mobs[id].seen = 60
		var h0 = s.hull; var hurt := false
		for i in 30 * 45:
			s.crew[2].air = 100
			s.step(1.0 / 30)
			if s.crew[2].hp < 100 or s.crew[2].dead > 0 or s.hull < h0 or s.cond.min() < 100: hurt = true; break
		ok(hurt or t in D.HARMLESS, "怪物有威胁 " + D.MOB[t].n)
		for m in s.mobs.keys(): if s.mobs.has(m): s.damage(m, 1e6, 1)
		ok(s.mobs.is_empty(), "可击杀 " + D.MOB[t].n)
	# 撬壳蟹：撬壳 → 进舱 → 被关门挡住
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(300, 0, 150); s.pos.y = s.w.h(300, 150) + 25; for k in 3: s.crew[k].p = Vector3(0, 0, -8)
	var cid = E.spawn(s, 7, s.pos + Vector3(0, 6, 30)); s.mobs[cid].seen = 60; var inn := false
	for i in 30 * 60:
		s.step(1.0 / 30)
		if s.mobs.has(cid) and s.mobs[cid].st == 3: inn = true; break
	ok(inn, "撬壳蟹钻进船舱"); if inn: s.mobs[cid].p = Vector3(0, 0.35, 8); s.doors = [true, true, false]; run(s, 12); ok(s.mobs[cid].p.z > 4.0, "关门挡住蟹"); s.doors = [true, true, true]; run(s, 12); ok(s.mobs[cid].p.z < 4.0, "开门后蟹追出来")
	# 超深、补氧、快速行动
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(330, 0, -1050); s.pos.y = s.w.h(330, -1050) + 12; var h1 = s.hull; run(s, 20); ok(s.hull < h1, "超过耐压会受损")
	s = fresh(); s.act(0, "undock", 0); s.lit[0] = 1.0; s.crew[0].out = true; s.crew[0].p = s.beacon(0) + Vector3(0, 6, 6); s.crew[0].air = 30; run(s, 5); ok(s.crew[0].air > 60, "信标旁补氧")
	s = fresh(true); s.act(0, "undock", 0); s.lit = [1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0]; s.speed = 0; s.act(0, "seat", 0); s.act(0, "dock", 0); run(s, 1); ok(s.phase == 1, "快速行动通关"); s.act(1, "cont", 0); ok(s.phase == 0, "通关后继续航行"); run(s, 5); ok(s.phase == 0, "继续航行不会再次结算")
	# ===== 本次反馈 =====
	# 怪物不穿模：潜水员站着不动，怪物贴上来也保持身体间距，而且能打中人
	for t in [2, 6, 11, 14, 15, 17, 19]:
		s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(300, 0, 150); s.pos.y = s.w.h(300, 150) + 45; s.crew[2].out = true; var gy: float = s.w.h(340, 150); s.crew[2].p = Vector3(340, gy + 2.0, 150)
		var id = E.spawn(s, t, Vector3(351, gy + 2, 150)); s.mobs[id].home = s.mobs[id].p; s.mobs[id].seen = 60; var mind := 99.0; var bit := 0
		for i in 30 * 40:
			var h = s.crew[2].hp; s.crew[2].air = 100; s.step(1.0 / 30)
			if s.crew[2].hp < h - 1: bit += 1
			s.crew[2].hp = 100
			if s.mobs.has(id) and i > 60: mind = minf(mind, s.mobs[id].p.distance_to(s.crew[2].p) - E.gap(D.MOB[t].r))
		ok(mind > -0.35, "%s 不与人重叠 %.2f" % [D.MOB[t].n, mind]); ok(bit >= 2, "%s 能反复攻击 %d" % [D.MOB[t].n, bit])
	# 巡航：离座仍前进，朝船头，停靠和撞击后取消
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, -5, 700); s.yaw = 0.7; s.act(0, "seat", 0); s.act(0, "cruise", 0); s.act(0, "leave", 0); var p0 = s.pos; run(s, 12); var mv: Vector3 = s.pos - p0
	ok(mv.length() > 40 and mv.normalized().dot(-Basis(Vector3.UP, 0.7).z) > 0.98, "离座巡航 %.0f 米" % mv.length()); s.act(1, "seat", 0); s.act(1, "cruise", 0); s.act(1, "leave", 0); run(s, 8); ok(absf(s.speed) < 0.2, "关闭巡航后停住")
	s = fresh(); s.act(0, "undock", 0); s.act(0, "seat", 1); s.act(1, "seat", 2); s.act(2, "seat", 2); ok(s.crew[0].st == 1 and s.crew[1].st == 2 and s.crew[2].st == 9, "上下炮台各坐一人")
	var tid = E.spawn(s, 20, s.pos + Vector3(0, -20, 0)); s.fire(1, s.pos, s.mobs[tid].p, [tid]); ok(s.mobs[tid].hp < 130, "下炮台能打")
	# 进水：时间、关门隔离、水泵不敌严重破损
	var tm := func(n: int, doors: bool, pumpon: bool) -> Array:
		var z = fresh(); z.act(0, "undock", 0); z.pos = Vector3(-100, -5, 700); z.doors = [doors, doors, doors]; z.pump = pumpon
		for i in n: z.leaks[12 + i] = 1.0
		var tt := 0.0
		while z.water[2] < 1.4 and tt < 200 and z.phase == 0: z.step(1.0 / 30); tt += 1.0 / 30
		return [tt, z.water.duplicate()]
	var w1 = tm.call(1, false, false); var w3 = tm.call(3, false, false); var wp = tm.call(3, false, true); var wo = tm.call(3, true, true)
	print("淹到半人高：1 口 %.0f 秒，3 口 %.0f 秒，3 口开泵 %.0f 秒，3 口开泵不关门 %.0f 秒" % [w1[0], w3[0], wp[0], wo[0]])
	ok(w1[0] < 40 and w3[0] < 14 and w3[0] < w1[0] * 0.5, "多个破口进水叠加"); ok(wp[0] > w3[0] and wp[0] < 60, "水泵只能减缓"); ok(w3[1][1] < 0.01 and w3[1][3] < 0.01, "关门后邻舱不进水"); ok(wo[1][3] > 0.3, "开门会扩散")
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, -5, 700); s.water[2] = 1.0; run(s, 40); ok(s.water.max() < 0.1, "堵好后水泵能抽干")
	s.hit_room(1, 18.0); ok(s.leaks.filter(func(v): return v > 0).size() >= 2, "重击同时开多个口")
	# 灯光与手电
	var det := func(lt: bool, d: float) -> bool:
		var z = fresh(); z.act(0, "undock", 0); z.pos = Vector3(-100, -5, 600); z.lights = lt; var i = E.spawn(z, 0, z.pos + Vector3(d, 3, 0))
		for f in 30 * 12: z.step(1.0 / 30); if z.mobs.has(i) and z.mobs[i].st == 1: return true
		return false
	ok(det.call(true, 75.0) and not det.call(false, 75.0), "船灯引怪，关灯躲开")
	var det2 := func(on: bool) -> bool:
		var z = fresh(); z.act(0, "undock", 0); z.lights = false; z.pos = Vector3(-100, 0, 600); z.crew[1].out = true; z.crew[1].p = Vector3(100, z.w.h(100, 600) + 6, 600); if not on: z.act(1, "torch", 0)
		var i = E.spawn(z, 15, z.crew[1].p + Vector3(40, 0, 0))
		for f in 30 * 8: z.crew[1].air = 100; z.step(1.0 / 30); if z.crew[1].hp < 100: return true
		return false
	ok(det2.call(true) and not det2.call(false), "手电引怪，关掉能躲")
	# 声呐
	s = fresh(); s.act(0, "undock", 0); s.lights = false; s.pos = Vector3(-100, -5, 600); var sid = E.spawn(s, 0, s.pos + Vector3(150, 0, 0)); run(s, 2); ok(s.mobs[sid].seen <= 0, "被动声呐不惊动"); s.act(0, "sonar", 1); run(s, 1); ok(s.mobs[sid].seen > 0, "主动声呐引怪")
	var son = load("res://src/sonar.gd").new(); E.spawn(s, 0, s.pos + Vector3(60, 0, 0)); son.ping(s, 0.0); for i in 60: son.step()
	ok(son.seg.map(func(v): return v.size()).reduce(func(x, y): return x + y) > 60 and son.echo.size() >= 1, "主动声呐扫出轮廓 %d 段" % (son.seg.map(func(v): return v.size()).reduce(func(x, y): return x + y) / 2))
	s.pos = s.dock_xf(0).origin; son.ping(s, 0.0); for i in 60: son.step(); 
	ok(son.boxes.size() > 60, "站点建筑轮廓 %d 段" % (son.boxes.size() / 2))
	var c2 = S.new(); c2.setup(99); c2.unpack(s.pack()); c2.unpack_mobs(s.pack_mobs()); ok(c2.sonar == 1 and c2.crew[1].torch and c2.crew.size() == 3, "新状态打包一致")
	# ===== 2.2 =====
	# 主动声呐不分敌我：回波只有位置和大小；贴在船壳上的不单独显示
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, -5, 600); s.crew[1].out = true; s.crew[1].p = s.pos + Vector3(30, 0, 0)
	E.spawn(s, D.MAW, s.pos + Vector3(60, 0, 0)); E.spawn(s, D.SHOAL, s.pos + Vector3(-50, 0, 0)); var tk = E.spawn(s, D.TICK, s.pos + Vector3(4, 0, 0)); s.mobs[tk].st = 2; s.mobs[tk].p = s.xf() * E.cling(Vector3(3, 1, 0), 0.3)
	son = load("res://src/sonar.gd").new(); son.ping(s, 0.0); ok(son.echo.size() == 3 and son.echo.all(func(e): return e.size() == 2), "主动回波：敌、鱼、队友同一格式，附着的不显示 %d" % son.echo.size())
	E.spawn(s, D.ECHO, s.pos + Vector3(40, 0, 40)); son.ping(s, 0.0); ok(son.echo.size() > 6, "回声母造假回波 %d" % son.echo.size())
	# 被动声呐：房主端也能看到移动的，看不到静止的；巨型的圈外也听得到
	s = fresh(); s.act(0, "undock", 0); s.lights = false; s.pos = Vector3(-100, -5, 600); var mv1 = E.spawn(s, D.RAM, s.pos + Vector3(60, 0, 0)); var lu = E.spawn(s, D.LURE, s.pos + Vector3(-40, 0, 0)); var wh = E.spawn(s, D.WHALE, s.pos + Vector3(0, 5, 190)); run(s, 2)
	var hs: Array = son.heard(s, s.pos).map(func(h): return h[0]); ok(mv1 in hs and wh in hs and not lu in hs, "被动声呐：动的显示、静的不显示、远处巨兽可闻 %s" % [hs])
	c2 = S.new(); c2.setup(99); c2.unpack(s.pack()); c2.unpack_mobs(s.pack_mobs()); ok(son.heard(c2, s.pos).size() == hs.size(), "客户端被动声呐和房主一致")
	# 巨型怪物会在各片海域出现
	for b in 8:
		s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(D.BIO[b].c.x, -5, D.BIO[b].c.y) * Vector3(0.9, 1, 0.9); var big := 0
		for i in 20: s.big_t = 0.0; E.giants(s, 0.1); big += s.mobs.values().filter(func(m): return m.t in D.BIG).size(); s.mobs.clear()
		ok(big >= 15, "%s 有巨型怪物 %d/20" % [D.BIO[b].n, big])
	# 任何怪物都不会插进船壳
	for t in D.MOB.size():
		if t in D.GROUND or t in [D.WYRM, D.SHOAL]: continue
		s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, 0, 600); s.act(0, "seat", 0); s.ctrl = Vector3(0.4, 1, 0); if t == D.NOX: s.lights = false
		var id = E.spawn(s, t, s.pos + Vector3(20, 3, 10)); s.mobs[id].seen = 60; var worst := 99.0
		for i in 30 * 30:
			s.step(1.0 / 30); s.hull = 100; s.pos.y = 0; s.water = [0.0, 0.0, 0.0, 0.0]
			if s.mobs.has(id) and s.mobs[id].st != 3 and not (s.mobs[id].st == 2 and t in D.LATCH): worst = minf(worst, E.hull_d(s.xf().affine_inverse() * s.mobs[id].p) - D.MOB[t].r)
		ok(worst > -0.4, "%s 不插进船壳 %.2f" % [D.MOB[t].n, worst])
	# 附着点避开上下炮台镜头
	for i in 200:
		var cp: Vector3 = E.cling(Vector3(randf_range(-6, 6), randf_range(-6, 9), randf_range(-14, 14)), 0.3)
		if cp.distance_to(Vector3(0, 5.5, -3.5)) < 2.2 or cp.distance_to(Vector3(0, -2.1, -3.5)) < 2.2: ok(false, "附着点挡住炮台镜头 %s" % cp)
	# 放电线圈
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, -5, 600)
	for i in 4: var id = E.spawn(s, D.VEIL, s.pos); s.mobs[id].st = 2; s.mobs[id].off = Vector3(1.6, 4.6, 2 + i); s.mobs[id].p = s.xf() * s.mobs[id].off
	s.act(0, "coil", 0); ok(s.batt == 100.0, "没坐岗位不能放电"); s.act(0, "seat", 0); s.act(0, "coil", 0); ok(s.latched(D.VEIL) == 0 and s.batt < 70, "放电震落附着怪"); var b0: float = s.batt; s.act(0, "coil", 0); ok(s.batt == b0, "冷却中不能连放")
	# 乌贼拖船，放电松手
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, 0, 600); s.vy = 0; var sq = E.spawn(s, D.SQUID, s.pos + Vector3(20, 5, 5)); s.mobs[sq].seen = 60; for i in 30 * 30: s.step(1.0 / 30); if s.latched(D.SQUID): break
	ok(s.latched(D.SQUID) == 1, "乌贼抱船"); var y0: float = s.pos.y; run(s, 5); ok(s.pos.y < y0 - 6, "乌贼把船往下拖 %.0f 米" % (y0 - s.pos.y)); s.act(0, "seat", 0); s.act(0, "coil", 0); ok(s.latched(D.SQUID) == 0, "放电让乌贼松手")
	# 骨甲、畏光
	s = fresh(); s.act(0, "undock", 0); var bo = E.spawn(s, D.BONE, s.pos + Vector3(40, 20, 0)); s.damage(bo, 100, 0); var ar1: float = 420 - s.mobs[bo].hp; s.mobs[bo].st = 2; s.damage(bo, 100, 0); ok(ar1 < 40 and s.mobs[bo].hp < 300, "骸甲鲨撞完才露软肋")
	var nx := func(lt: bool) -> bool:
		var z = fresh(); z.act(0, "undock", 0); z.pos = Vector3(-100, -5, 600); z.lights = lt; E.spawn(z, D.NOX, z.pos + Vector3(45, 3, 0)); var hh = z.hull; run(z, 25); return z.hull < hh
	ok(nx.call(false) and not nx.call(true), "畏光魇只在关灯时攻击")
	# 火灾、舱内氧气、电池、流血
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, -5, 600); s.ignite(2); ok(s.burn[2] > 0, "起火"); run(s, 8); ok(s.crew[0].hp < 100 and s.burn[2] > 0.3, "火会蔓延并烧伤人"); s.crew[0].hp = 100
	var tb := 0; while s.burn[2] > 0 and tb < 100: s.act(0, "douse", 2); tb += 1
	ok(s.burn[2] <= 0 and tb < 40, "长按灭火 %d 次" % tb)
	s.doors = [false, false, false]; s.ignite(1); run(s, 90); ok(s.burn[1] <= 0.0, "关门闷死火"); s.doors = [true, true, true]; s.fuel = 0; s.batt = 0; s.oxy = [40.0, 40.0, 40.0, 40.0]; run(s, 60); ok(s.oxy[2] < 30 and s.crew[0].air < 100, "断电后舱内缺氧 %.0f" % s.oxy[2]); s.fuel = 100; run(s, 60); ok(s.oxy[2] > 50, "恢复供电后供氧")
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, -5, 600); s.output = 0.1; run(s, 10); ok(s.batt < 95 and s.ratio > 0.9, "电池补上缺电 %.0f%%" % s.batt); s.batt = 20; s.output = 0.8; run(s, 20); ok(s.batt > 25, "多余电力充电池")
	s.bleed(0, 10.0); s.crew[0].hp = 60; run(s, 3); ok(s.crew[0].hp < 58, "流血掉血"); s.prof(0).bag = [["bandage", 1]]; s.act(0, "use", "bandage"); ok(s.crew[0].bleed == 0, "绷带止血")
	c2 = S.new(); c2.setup(99); s.burn[1] = 0.5; s.bleed(1, 9.0); c2.unpack(s.pack()); ok(absf(c2.burn[1] - 0.5) < 0.01 and c2.crew[1].bleed > 9 and absf(c2.batt - s.batt) < 0.01 and c2.crew.size() == 3, "火、电池、流血打包一致")
	# 钻舱蛭：有破口就进来
	s = fresh(); s.act(0, "undock", 0); s.pos = Vector3(-100, 0, 600); s.leaks[13] = 0.8; s.leaks[7] = 0.8; s.leaks[19] = 0.8; var le = E.spawn(s, D.LEECH, s.pos + Vector3(20, 0, 2)); s.mobs[le].seen = 60; var li := false
	for i in 30 * 40:
		s.step(1.0 / 30); s.water = [0.0, 0.0, 0.0, 0.0]
		if s.mobs.has(le) and s.mobs[le].st == 3: li = true; break
	ok(li, "钻舱蛭进舱")
	# 武器效果
	s = fresh(); s.act(0, "undock", 0); s.crew[0].out = true
	for id in ["prod", "venom", "repeater", "burner", "cryo", "sonic", "rail", "harpoon", "knife", "shock", "nailer", "lance"]:
		var g = D.IT[id]; s.mobs.clear(); s.crew[0].p = s.pos + Vector3(60, 0, 0); var a1 = E.spawn(s, 0, s.crew[0].p + Vector3(6, 0, 0)); var a2 = E.spawn(s, 0, s.crew[0].p + Vector3(9, 0, 0)); s.mobs[a1].hp = 500.0; s.mobs[a2].hp = 500.0
		s.prof(0).bag = [[id, 1]] + ([[g.am, 5]] if g.has("am") else []); s.act(0, "hot", [0, id]); s.act(0, "sel", 0); s.fire(0, s.crew[0].p, s.mobs[a1].p, [a1, a2]); var q = s.mobs[a1]
		ok(q.hp < 500, "武器命中 " + id); if g.has("am"): ok(s.has(0, g.am) == 4, "耗弹 " + id)
		if g.has("stun"): ok(q.stun > 1, "定身"); 
		if g.has("slow"): ok(q.slow > 1, "减速")
		if g.has("knock"): ok(q.v.length() > 15 and s.mobs[a2].hp < 500, "击退多个")
		if id == "rail": ok(s.mobs[a2].hp < 500, "贯穿")
		if g.has("dot"): var hh = q.hp; run(s, 1); ok(s.mobs[a1].hp < hh - 4, "持续伤害 " + id)
	# 2.3：炮台灯、换炮台、弹药、中型怪物
	s = fresh(); ok(s.ammo == 1000 and s.mag() == 1000 and s.P.hold.ammo == 6, "开局 1000 发加 6 箱备弹")
	s.ammo = 100; s.act(0, "load", 0); ok(s.ammo == 600 and s.P.hold.ammo == 5, "一箱 500 发")
	s.act(0, "undock", 0); s.act(0, "tlight", 0); ok(s.tlit == [true, true], "不在炮台按不了炮台灯")
	s.lights = false; s.act(0, "seat", 1); ok(s.turret_lit(), "关船灯后炮台灯仍亮"); s.act(0, "tlight", 0); ok(s.tlit == [false, true] and not s.lights and not s.turret_lit(), "炮台灯单独开关")
	var c3 = S.new(); c3.setup(99); c3.unpack(s.pack()); ok(c3.tlit == [false, true] and c3.crew.size() == 3 and c3.ammo == 600, "炮台灯打包一致")
	s.act(0, "seat", 2); ok(s.crew[0].st == 2, "直接换到下炮台"); s.act(1, "seat", 1); s.act(0, "seat", 1); ok(s.crew[0].st == 2 and s.crew[1].st == 1, "有人时换不过去")
	for b in D.BIO.size():
		s = fresh(); s.act(0, "undock", 0); var got := 0; var cc: Vector2 = D.BIO[b].c + Vector2(0, -170 if b == 0 else 0); s.pos = Vector3(cc.x, s.w.h(cc.x, cc.y) + 25, cc.y)
		for i in 60: # 从中心往外找一处不在安全区、仍在本海域的位置
			if not E.safe(s, s.pos) and s.w.biome(s.pos.x, s.pos.z) == b: break
			var q := cc + Vector2.from_angle(i * 2.4) * (100.0 + i * 4.0); s.pos = Vector3(q.x, s.w.h(q.x, q.y) + 25, q.y)
		for i in 60: s.mid_t = 0.0; E.mids(s, 0.1); got = maxi(got, s.mobs.size())
		ok(D.BIO[b].mid.keys().all(func(k): return k in D.MID), "中型表 %d" % b); print("  中型 ", D.BIO[b].n, " ", got, " 安全区 ", E.safe(s, s.pos)); ok(got == 2 + ceili(D.BIO[b].d * 0.5) and not E.safe(s, s.pos), "中型怪物刷到上限 " + D.BIO[b].n)
	var o3d = fresh().save_data().duplicate(true); o3d.erase("w23"); o3d.ship.ammo = 12.0; o3d.hold = {}; var o3 = S.new(); o3.setup(0, o3d); ok(o3.ammo == 1000 and o3.P.hold.ammo == 6, "旧存档补满弹药")
	o3d = o3.save_data().duplicate(true); o3d.ship.ammo = 12.0; o3 = S.new(); o3.setup(0, o3d); ok(o3.ammo == 12, "新存档不会重复补弹")
	# 旧存档
	var old = fresh().save_data().duplicate(true); old.erase("w21"); old.hold = {"scrap": 3}; var o2 = S.new(); o2.setup(0, old); ok(o2.P.hold.get("welder", 0) == 1 and o2.P.hold.scrap == 3, "2.0 存档可读并补焊枪")
	print("功能检查 %d 项，失败 %d" % [n, bad])
	quit()
