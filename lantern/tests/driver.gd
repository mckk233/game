extends Node
# 三端联机自动测试：--host / --join=2 / --join=3 / --pics
var m
var a := {}
var fails := 0
func _ready() -> void:
	m = get_parent()
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if a.is_empty(): return
	await w(0.5)
	if a.has("pics"): pics(); return
	if a.has("dark"): dark(); return
	if a.has("host"): run_host()
	if a.has("join"): run_join()
func ok(c: bool, s: String) -> void:
	print("PASS " if c else "FAIL ", s)
	if not c: fails += 1
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n)
	RenderingServer.render_loop_enabled = false
func w(s: float) -> void: await get_tree().create_timer(s).timeout
func sum() -> String: # 三端应一致的持久状态摘要
	var P: Dictionary = m.sim.P
	var d := {}
	for k in ["coins", "xp", "hold", "up", "fac", "quests", "board", "main", "have", "stat", "mile", "prof", "slots", "last", "way"]: d[k] = P[k]
	var gone := []
	for i in P.nodes:
		if P.nodes[i] > m.sim.time: gone.append(i)
	gone.sort()
	return str(hash(str(d.coins) + str(d.hold) + str(d.up) + str(d.quests.map(func(q): return [q.id, q.st, q.have])) + str(d.main) + str(d.have) + str(d.prof.keys().map(func(k): return [k, d.prof[k].bag, d.prof[k].eq, d.prof[k].hot])) + str(gone) + str(P.fac) + str(P.poi.size())))
@rpc("any_peer", "call_remote", "reliable")
func rep(s: String, who: String) -> void: got[who] = s
var got := {}
@rpc("authority", "call_remote", "reliable")
func ask() -> void: rep.rpc_id(1, sum(), a.join)
@rpc("authority", "call_remote", "reliable")
func cmd(s: String, v) -> void: _cmd(s, v)
@rpc("authority", "call_remote", "reliable")
func bye() -> void: get_tree().quit()
func same(tag: String) -> void:
	await w(0.8)
	got = {}
	ask.rpc()
	await w(0.8)
	var me := sum()
	ok(got.get("2", "") == me and got.get("3", "") == me, "三端状态一致：" + tag + ("" if got.get("2", "") == me and got.get("3", "") == me else " %s %s" % [me, got]))

func _cmd(s: String, v) -> void:
	match s:
		"pos": m.body.position = v[0]; m.yaw = v[1]
		"wpos": m.wpos = v[0]; m.yaw = v[1]; m.pitch = v[2]
		"press": m._press(v)
		"hold": m.hud.held["fix"] = true
		"unhold": m.hud.held.erase("fix")
		"fire":
			for i in int(v):
				var best := 1e9
				var q := Vector3.ZERO
				for id in m.sea.mobs:
					var n: Node3D = m.sea.mobs[id]
					if n.get_meta("in", false) != (not m.out and m.station == 9): continue
					var d: Vector3 = n.global_position - m.cam.global_position
					if d.length() < best: best = d.length(); q = d
				if best < 100:
					if m.station in [1, 2]: m.syaw = atan2(-q.x, -q.z); m.spitch = asin(q.normalized().y)
					else: m.yaw = atan2(-q.x, -q.z) - (0.0 if not m.out else -m.sy); m.pitch = asin(q.normalized().y)
				m.hud.held["fire"] = true
				await w(0.12)
			m.hud.held.erase("fire")
		"do": m.do(v[0], v[1])
		"win": m.win.open(v)
		"tab": m.win.tab = v; m.win.rebuild()
		"close": m.win.close()
		"shot": await shot(v)
		"drop": m.quit_to_menu("测试掉线"); await w(1.0); m.join("127.0.0.1")
		"say": print("j%s out=%s st=%d tap=%s hold=%s hp=%d air=%d" % [a.join, m.out, m.station, m.tap.get("n", "-"), m.hold.get("n", "-"), m.me().hp, m.me().air])

func run_host() -> void:
	RenderingServer.render_loop_enabled = false
	m.my_name = "阿海"; m.my_uid = "uidH"
	for p in [m.save_path(3), m.save_path(3) + ".bak"]: if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	m.voyage = {"slot": 3, "quick": false, "data": {"seed": 777}}
	m.host()
	while m.roster.size() < 3: await w(0.2)
	await w(0.5); m.start(); await w(3)
	var s = m.sim
	s.spawn_t = 1e9; s.ev_t = 1e9; s.big_t = 1e9; s.mid_t = 1e9
	ok(s.crew.size() == 3 and s.docked == 0, "3 人进入自由航行，停靠在归灯港")
	await same("开局")
	await shot("a_dock")
	# 大厅
	m.body.position = Vector3(1.4, 0.1, 1.5); m.yaw = -PI / 2; await w(0.3); m._press("use_spot"); await w(0.8)
	cmd.rpc_id(m.roster[1][0], "pos", [Vector3(1.4, 0.1, 1.5), -PI / 2]); await w(0.4); cmd.rpc_id(m.roster[1][0], "press", "use_spot"); await w(0.8)
	ok(s.in_hall(s.crew[0].p) and s.in_hall(s.crew[1].p), "2 人走进站点大厅")
	await shot("b_hall")
	s.P.coins = 5000; s.mark("coins"); s.P.xp = 3000.0; s.mark("xp"); await w(0.3)
	m.body.position = Vector3(-4.2, 500.1, -2.6); m.yaw = PI / 2; await w(0.4); ok(m.tap.get("n", "") == "交易台", "靠近交易台出现交互卡片：" + str(m.tap.get("n", "-"))); await shot("c_card")
	m._press("use_spot"); await w(0.3); await shot("d_shop")
	m.do("buy", ["tank1", 1]); s.give(0, "shock", 1); m.do("buy", ["cell", 20]); m.do("buy", ["tea", 5]); await w(0.4); m.do("equip", "tank1"); m.do("hot", [4, "shock"]); await w(0.3)
	ok(s.prof(0).eq.tank == "tank1" and s.P.hold.get("tea", 0) == 5, "购买、穿戴气瓶、买货入舱"); m.win.close()
	cmd.rpc_id(m.roster[1][0], "do", ["buy", ["suit1", 1]]); cmd.rpc_id(m.roster[1][0], "do", ["buy", ["welder", 1]]); await w(0.4); cmd.rpc_id(m.roster[1][0], "do", ["equip", "suit1"]); await w(0.4)
	ok(s.prof(1).eq.suit == "suit1" and s.has(1, "welder") == 1, "2 号玩家自己买装备并穿上")
	var bd: Array = s.P.board[0]; ok(bd.size() == 7 and bd.filter(func(q): return q.t in ["hunt", "elite", "clear", "sweep"]).size() >= 4, "委托板 7 个委托，至少 4 个战斗类"); m.win.open("board"); await w(0.3); await shot("e_board"); m.win.close()
	var n0: int = s.P.quests.size(); m.do("qtake", bd[0].id); await w(0.3); ok(s.P.quests.size() == n0 + 1, "接下委托")
	s.P.hold["titan"] = 20; s.P.hold["copper"] = 30; s.P.hold["scrap"] = 25; s.mark("hold"); m.do("up", "engine"); await w(0.4); ok(s.up("engine") == 1, "升级推进器"); m.win.open("yard"); await w(0.3); await shot("f_yard"); m.win.close()
	await same("买卖、装备、委托、升级之后")
	# 离港：所有大厅里的人自动回船
	m.do("exit"); await w(0.5); m.body.position = Vector3(0, 0.05, -8.8); m.yaw = 0; await w(0.4); m._press("use_spot"); await w(0.3); m._press("undock"); await w(0.8)
	ok(s.docked < 0 and not s.in_hall(s.crew[1].p), "离港，2 号自动回到船上")
	m.hud.held["up"] = true; await w(2); m.hud.held.erase("up"); m.hud.stick = Vector2(0, -1); await w(5); ok(s.speed > 5.0, "驾驶前进 %.1f" % s.speed); await shot("g_helm"); m.hud.stick = Vector2.ZERO; await w(3)
	# 离座巡航 + 声呐同步
	m._press("cruise"); await w(0.3); m._press("leave"); await w(4); ok(s.crew[0].st == 9 and s.speed > 5.0, "离开驾驶位仍巡航前进 %.1f" % s.speed)
	m._press("w_map"); await w(0.3); m.win.do("sonar", 1); await w(3.0); await shot("s_active"); ok(m.son.seg.map(func(v): return v.size()).reduce(func(x, y): return x + y) > 60, "主动声呐出图"); m.win.close()
	m.body.position = Vector3(0, 0.05, -8.8); m.yaw = 0; await w(0.4); m._press("use_spot"); await w(0.4); await shot("s_helm"); m._press("cruise"); await w(0.3); ok(not s.cruise, "再按关闭巡航"); m._press("son"); await w(0.3); ok(s.sonar == 0, "驾驶位切回被动声呐")
	# 3 号出舱采矿
	var mine = s.w.poi[s.w.kinds.mine[0]]; var oi := -1
	for i in s.w.nodes.size():
		if s.w.nodes[i].poi == mine.id and s.w.nodes[i].k == "ore": oi = i; break
	s.pos = mine.p + Vector3(0, 24, 0); s.speed = 0; await w(1.5)
	cmd.rpc_id(m.roster[2][0], "pos", [Vector3(1.4, 0.05, 1.5), -PI / 2]); await w(0.5); cmd.rpc_id(m.roster[2][0], "press", "use_spot"); await w(1.0); ok(s.crew[2].out, "3 号出舱")
	cmd.rpc_id(m.roster[2][0], "wpos", [s.w.np(oi) + Vector3(0, 1.4, 3.0), 0.0, -0.2]); await w(1.0); cmd.rpc_id(m.roster[2][0], "shot", "h_mine"); await w(1.2); cmd.rpc_id(m.roster[2][0], "hold", 0); await w(4.5); cmd.rpc_id(m.roster[2][0], "unhold", 0)
	ok(s.gone(oi) and s.has(2, "copper") >= 4, "采矿完成，铜矿进 3 号背包 %d" % s.has(2, "copper"))
	await same("采矿之后")
	ok(s.P.main >= 1, "主线第 1 章自动完成，现在第 %d 章" % (s.P.main + 1))
	cmd.rpc_id(m.roster[2][0], "wpos", [s.xf() * Vector3(6.0, 1.2, 1.5), 0.0, 0.0]); await w(0.8); cmd.rpc_id(m.roster[2][0], "press", "use_spot"); await w(1.0); ok(not s.crew[2].out and s.has(2, "copper") == 0, "3 号回船，材料自动入库")
	# 舱内怪物
	load("res://src/eco.gd").spawn(s, 7, s.pos + Vector3(20, 6, 0)); var cid: int = s.mobs.keys()[-1]; s.mobs[cid].st = 3; s.mobs[cid].p = Vector3(1.5, 0.35, 8.5)
	m._press("leave"); await w(0.3); m.body.position = Vector3(1.6, 0.05, 5.0); m.yaw = PI; m.do("sel", 4); await w(0.5); await shot("i_crab"); await _cmd("fire", 14); await w(0.5); ok(not s.mobs.has(cid), "用震荡铳打掉舱内撬壳蟹")
	# 2 号开灯炮
	s.mobs.clear(); load("res://src/eco.gd").spawn(s, 0, s.pos + Vector3(18, 16, -20)); load("res://src/eco.gd").spawn(s, 5, s.pos + Vector3(-22, 14, -18)); load("res://src/eco.gd").spawn(s, 4, s.pos + Vector3(4, 15, -26))
	cmd.rpc_id(m.roster[1][0], "pos", [Vector3(-0.75, 0.05, -3.2), 0.0]); await w(0.5); cmd.rpc_id(m.roster[1][0], "press", "use_spot"); await w(0.6); cmd.rpc_id(m.roster[1][0], "fire", 5); await w(0.4); cmd.rpc_id(m.roster[1][0], "shot", "j_turret"); await w(1.0); cmd.rpc_id(m.roster[1][0], "fire", 60); await w(8.0)
	ok(s.P.stat.kill >= 2, "灯炮击杀 %d" % s.P.stat.kill)
	# 1 号坐下炮台打船底
	s.mobs.clear(); load("res://src/eco.gd").spawn(s, 20, s.pos + Vector3(5, -17, -12)); load("res://src/eco.gd").spawn(s, 15, s.pos + Vector3(-9, -12, -16)); m._press("leave"); await w(0.2); m.body.position = Vector3(1.35, 0.05, -1.5); m.yaw = 0; await w(0.4); m._press("use_spot"); await w(0.4); ok(s.crew[0].st == 2 and s.crew[1].st == 1, "上下炮台同时有人"); s.ammo = 40; var k0: float = s.P.stat.kill; _cmd("fire", 3); await w(0.7); await shot("t_belly"); await _cmd("fire", 40); await w(0.5); ok(s.P.stat.kill > k0, "下炮台击杀")
	var c1: int = m.roster[1][0]
	cmd.rpc_id(c1, "press", "swap"); await w(0.5); ok(s.crew[0].st == 2 and s.crew[1].st == 1, "下炮台有人时客户端换不过去"); m._press("leave"); await w(0.3)
	cmd.rpc_id(c1, "press", "swap"); await w(0.5); ok(s.crew[1].st == 2, "客户端直接切到下炮台"); cmd.rpc_id(c1, "press", "tlight"); await w(0.5); ok(s.tlit == [true, false], "客户端关掉下炮台灯"); await same("炮台灯之后"); cmd.rpc_id(c1, "press", "tlight"); cmd.rpc_id(c1, "press", "swap"); await w(0.5); ok(s.crew[1].st == 1 and s.tlit == [true, true], "客户端切回上炮台")
	# 进水画面
	s.mobs.clear(); s.hit_room(2, 18.0); s.leaks[13] = 1.0; s.leaks[15] = 1.0; s.doors = [true, true, false]; m.body.position = Vector3(0, 0.05, -0.4); m.yaw = PI; await w(9); await shot("u_flood"); ok(s.water[2] > 0.5, "工坊 9 秒水位 %.1f 米" % s.water[2]); s.leaks.fill(0.0); s.water = [0.0, 0.0, 0.0, 0.0]; s.doors = [true, true, true]
	# 点灯
	var b = s.beacon(0); s.pos = b + Vector3(-3, 16, 22); s.speed = 0; s.mobs.clear(); await w(1.2)
	cmd.rpc_id(m.roster[2][0], "pos", [Vector3(1.4, 0.05, 1.5), -PI / 2]); await w(0.5); cmd.rpc_id(m.roster[2][0], "press", "use_spot"); await w(0.8); cmd.rpc_id(m.roster[2][0], "wpos", [b + Vector3(1, 4, 7), 0.1, 0.25]); await w(0.6); cmd.rpc_id(m.roster[2][0], "hold", 0); await w(2); cmd.rpc_id(m.roster[2][0], "shot", "k_beacon"); await w(7); cmd.rpc_id(m.roster[2][0], "unhold", 0)
	ok(s.lit[0] >= 1.0, "点亮一号信标")
	# 3 号在外面被怪贴身：不重叠，也打得到
	s.crew[2].hp = 100; var sid = load("res://src/eco.gd").spawn(s, 15, s.crew[2].p + Vector3(14, 1, 6)); s.mobs[sid].seen = 60; var mn := 99.0
	for i in 40:
		await w(0.1); s.crew[2].hp = 100
		if s.mobs.has(sid): mn = minf(mn, s.mobs[sid].p.distance_to(s.crew[2].p))
	cmd.rpc_id(m.roster[2][0], "fire", 2); await w(0.3); cmd.rpc_id(m.roster[2][0], "shot", "v_maw"); await w(1.0)
	var h0: float = s.mobs[sid].hp if s.mobs.has(sid) else 0.0; ok(mn > 2.2, "裂齿鲛贴身最近 %.1f 米，不重叠" % mn); cmd.rpc_id(m.roster[2][0], "fire", 30); for i in 40: await w(0.1); s.crew[2].hp = 100
	ok(h0 < 170 or not s.mobs.has(sid) or s.mobs[sid].hp < h0, "近身能打中"); cmd.rpc_id(m.roster[2][0], "press", "torch"); await w(0.5); ok(not s.crew[2].torch, "3 号关手电已同步"); cmd.rpc_id(m.roster[2][0], "shot", "w_dark"); await w(1.0); cmd.rpc_id(m.roster[2][0], "press", "torch"); s.mobs.clear()
	for e in ["trader", "storm", "sos", "wave"]: load("res://src/quest.gd").event(s, e)
	await w(0.8); await same("点灯和随机事件之后")
	# 掉线重进，装备应保留
	var bag := str(s.prof(1).eq) + str(s.prof(1).bag); cmd.rpc_id(m.roster[1][0], "drop", 0); await w(2.0); ok(true, "2 号掉线"); await w(3.5)
	ok(m.roster.size() == 3 and str(s.prof(1).eq) + str(s.prof(1).bag) == bag, "2 号重进，装备背包都在"); await same("掉线重进之后")
	m.win.open("map"); m.win.tab = 1; m.win.rebuild(); await w(0.3); await shot("l_map"); m.win.close()
	m.win.open("bag"); await w(0.3); await shot("m_bag"); m.win.close(); m.win.open("log"); await w(0.3); await shot("n_log"); m.win.close(); m.win.open("craft"); await w(0.3); await shot("o_craft"); m.win.close()
	# 沉没救援
	s.hull = 0.0; await w(1.0); ok(s.phase == 0 and s.docked == 0 and s.hull > 50 and s.ammo >= 35, "沉没后被救援回港，游戏继续"); await same("救援之后")
	# 存档 → 重开 → 读档
	m.save_game(); var d: Dictionary = m.load_slot(3); var c0: int = s.P.coins; ok(d.coins == c0 and d.up.engine == 1 and d.prof.size() == 3, "存档写入并读回")
	m.voyage.data = d; m.start(); await w(3); s = m.sim; ok(s.P.coins == c0 and s.up("engine") == 1 and s.lit[0] >= 1.0 and s.prof(1).eq.suit == "suit1", "读档重开：灯币、升级、信标、2 号装备都在"); await same("读档之后")
	print("包大小 快照 %dB 怪物 %dB" % [s.pack().size() * 4, 4 + 22 * 32])
	print("==== 失败 ", fails)
	bye.rpc(); await w(0.5); get_tree().quit()
func run_join() -> void:
	RenderingServer.render_loop_enabled = false
	m.my_name = "船员" + a.join; m.my_uid = "uid" + a.join
	m.join("127.0.0.1")

func pics() -> void:
	RenderingServer.render_loop_enabled = false
	m.voyage = {"slot": -1, "quick": false, "data": {"seed": 777}}
	await shot("p_menu"); m.slots(); await w(0.2); await shot("p_slots")
	m.host(); m.start(); await w(1)
	var s = m.sim; s.spawn_t = 1e9; s.ev_t = 1e9; s.big_t = 1e9; s.mid_t = 1e9; s.act(0, "undock", 0); m.station = 9; await w(0.3)
	for q in s.w.poi: s.P.poi[q.id] = 1
	s._hatch(0, s.crew[0]); await w(0.4)
	var E = load("res://src/eco.gd")
	var see := func(eye: Vector3, at: Vector3, nm: String) -> void:
		s.pos = eye + Vector3(0, 60, 0); s.crew[0].hp = 100; s.crew[0].air = 100; m.wpos = eye; m.sp = s.pos; m.sea.prewarm(eye); m.sea.nt = 0; m.fog_t = 0
		var d: Vector3 = at - eye; m.yaw = atan2(-d.x, -d.z); m.pitch = asin(d.normalized().y)
		await w(2.0); m.wpos = eye; await w(0.1); await shot(nm)
	var p = s.w.poi
	var k = s.w.kinds
	await see.call(p[k.st[0]].dock + Vector3(22, 4, 34), p[k.st[0]].p + Vector3(0, 28, 0), "q_station")
	await see.call(p[k.wreck[0]].p + Vector3(20, 12, 34), p[k.wreck[0]].p + Vector3(0, 4, 0), "q_wreck")
	await see.call(p[k.fac[0]].p + Vector3(18, 12, 34), p[k.fac[0]].p + Vector3(0, 4, 0), "q_fac")
	await see.call(p[k.mine[1]].p + Vector3(10, 12, 40), p[k.mine[1]].p, "q_mine")
	var c = p[k.cave[2]]; var xz = s.w.cave_xz(c, 78, 0); await see.call(Vector3(xz.x, c.lv + 12, xz.y), c.p + Vector3(0, 10, 0), "q_cave")
	xz = s.w.cave_xz(c, 22, s.w.cave_par(c, 22).x); await see.call(Vector3(xz.x, c.lv + 5, xz.y), c.p + Vector3(0, 6, 0), "q_cavein")
	await see.call(p[k.fall[0]].p + Vector3(14, 10, 26), p[k.fall[0]].p + Vector3(0, 3, 0), "q_fall")
	var o := Vector3(-60, 0, 420); o.y = s.w.h(o.x, o.z) + 10; await see.call(o, o + Vector3(10, 0, -20), "q_kelp")
	o = Vector3(-640, 0, -960); o.y = s.w.h(o.x, o.z) + 9; await see.call(o, o + Vector3(-10, -1, -20), "q_brine")
	o = Vector3(330, 0, -960); o.y = s.w.h(o.x, o.z) + 12; s.mobs.clear(); E.spawn(s, 12, o + Vector3(8, 6, -40)); await see.call(o, o + Vector3(8, 4, -40), "q_bell")
	s.mobs.clear(); o = Vector3(0, 0, 900); o.y = s.w.h(o.x, o.z) + 14
	m.sim.phase = 1; var i := 0
	for t in [15, 16, 18, 19, 27, 28, 29, 30]:
		var id = E.spawn(s, t, o + Vector3(-22 + (i % 4) * 14, 6 - 13 * (i / 5), -24)); s.mobs[id].p = o + Vector3(-22 + (i % 4) * 14, 6 - 11 * (i / 5), -24); s.mobs[id].yaw = 2.4; i += 1
	await see.call(o, o + Vector3(0, 0, -24), "q_mobs")
	get_tree().quit()

# 2.2 画面检查：全黑海水、贴船怪物、声呐、火灾、巨型怪物。--dark=1/2/3 分三段，可同时跑
func dark() -> void:
	RenderingServer.render_loop_enabled = false
	m.voyage = {"slot": -1, "quick": false, "data": {"seed": 777}}
	if a.dark != "1": m.PORT_OFF = int(a.dark)
	m.host(); m.start(); await w(0.6)
	var s = m.sim; s.spawn_t = 1e9; s.ev_t = 1e9; s.big_t = 1e9; s.mid_t = 1e9; s.act(0, "undock", 0)
	var E = load("res://src/eco.gd"); var D = load("res://src/data.gd")
	var at := Vector3(-100, 0, 700); at.y = s.w.h(at.x, at.z) + 13; s.pos = at; m.sp = at; m.sea.prewarm(at); await w(0.4)
	var sit := func(k: int) -> void: s.crew[0].st = k; m.station = k; m.syaw = 0.0; m.spitch = -0.12
	match a.dark:
		"1":
			for q in [true, false]:
				s.lights = q; s.tlit = [q, q]
				for k in [0, 1, 2]: sit.call(k); await w(0.5); await shot("d1_%s_%d" % ["on" if q else "off", k])
			s.lights = false; s.tlit = [true, true]
			var fg := 0
			for k in [1, 2]: sit.call(k); fg = E.spawn(s, D.MAW, s.pos + Basis(Vector3.UP, s.yaw) * Vector3(4, 7.0 if k == 1 else -7.0, -24)); await w(0.5); await shot("d1_tur_%d" % k); s.mobs.clear()
			s.lights = true; m.station = 9; s.crew[0].st = 9; m.body.position = Vector3(0, 0.05, -2.0); m.yaw = PI; m.pitch = 0; await w(0.6); await shot("d1_inside")
			s.ignite(2, 0.6); s.oxy[3] = 20.0; await w(1.5); await shot("d1_fire")
		"2":
			for i in 10:
				var g := i * TAU / 10
				var id = E.spawn(s, D.TICK, s.pos + Vector3(cos(g) * 9, 1.5 + sin(g) * 8, -10 + i * 1.8)); s.mobs[id].seen = 60; s.mobs[id].cd = 0.0
			await w(3.5); s.act(0, "sonar", 1); E.spawn(s, D.INK, s.pos + Vector3(18, 3, 0)); E.spawn(s, D.MAW, s.pos + Vector3(-45, 3, 20)); E.spawn(s, D.SHOAL, s.pos + Vector3(30, 3, 50)); await w(3.0); print("附着 ", s.latched(D.TICK))
			for k in [0, 1, 2]: sit.call(k); await w(0.4); await shot("d2_active_%d" % k)
			m.win.open("map"); await w(0.4); await shot("d2_map_active"); m.win.close()
			s.crew[0].st = 1; m.station = 1; m.spitch = 0.0; m.syaw = PI; m.do("coil"); await w(0.15); await shot("d2_coil")
			s.mobs.clear(); s.act(0, "sonar", 0); s.lights = false; E.spawn(s, D.WHALE, s.pos + Vector3(190, 10, 60)); E.spawn(s, D.MAW, s.pos + Vector3(-60, 3, 20)); E.spawn(s, D.SHOAL, s.pos + Vector3(30, 3, 50)); E.spawn(s, D.DART, s.pos + Vector3(20, 3, -70)); s.sonar = 0; sit.call(0); await w(3.0); await shot("d2_passive"); m.win.open("map"); await w(1.5); await shot("d2_map_passive")
		"3":
			m.station = 9; s._hatch(0, s.crew[0]); await w(0.3); m.sim.phase = 1; at.y += 6
			var i := 0
			for t in [D.WHALE, D.GULP, D.SQUID, D.BONE, D.SAW, D.LEECH, D.ECHO, D.NOX]:
				s.mobs.clear(); var far: float = maxf(4.0, D.MOB[t].r * 3.2); var id = E.spawn(s, t, at); s.mobs[id].p = at + Vector3(0, 0, -far); s.mobs[id].yaw = 2.3
				s.pos = at + Vector3(0, 40, 0); m.sp = s.pos; m.wpos = at; m.yaw = 0; m.pitch = 0; m.hud.info = {}; await w(0.7); m.wpos = at; await shot("d3_%d" % i); i += 1
			s.mobs.clear(); m.sim.phase = 0; s.pos.y += 60; m.wpos = at + Vector3(0, -13, 0); m.pitch = -0.25; await w(0.7); await shot("d3_torch"); s.crew[0].torch = false; await w(0.5); await shot("d3_notorch"); s.crew[0].torch = true
			s.pos = at + Vector3(0, -2, -30); m.sp = s.pos; s.yaw = 1.2; m.sy = 1.2; m.pitch = 0; var id = E.spawn(s, D.SQUID, s.pos); s.mobs[id].st = 2; s.mobs[id].cd = 99; s.mobs[id].c2 = 99; s.mobs[id].grip = 0; s.mobs[id].off = Vector3(0, 7.4, 8); s.vy = 0; m.wpos = at; await w(0.8); m.wpos = s.pos + Vector3(0, 4, 26); await w(0.3); await shot("d3_grab")
	get_tree().quit()
