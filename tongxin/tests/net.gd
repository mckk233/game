extends SceneTree
# 联机测试：一个进程里开 1 个房主 + N 个客户端，真实 ENet 收发，中间隔一层会延迟、抖动、丢包的代理。
# godot --headless --path . -s tests/net.gd -- port=25000 lv=3 [lag=60 jit=20 loss=3] [n=2] [lead=1] [mode=1] [do=join|drop|flow|boss]
const C := preload("res://src/c.gd")
const Bot := preload("res://tests/bot.gd")
var opt := {}
var ms := []
var bad := []
var prox := []
var maxgap := 0.0
func o(k: String, d := 0) -> int: return int(opt.get(k, d))
func _init() -> void: run.call_deferred()
class Proxy extends RefCounted: # 每个客户端一个：客户端 -> cport -> 房主
	var a := PacketPeerUDP.new()
	var b := PacketPeerUDP.new()
	var q := []
	var lag := 0
	var jit := 0
	var loss := 0
	var cut := false
	var bytes := [0, 0]
	func _init(cp: int, hp: int) -> void:
		a.bind(cp, "127.0.0.1")
		b.connect_to_host("127.0.0.1", hp)
	func poll() -> void:
		var t := Time.get_ticks_msec()
		for k in 2:
			var s: PacketPeerUDP = [a, b][k]
			while s.get_available_packet_count() > 0:
				var d := s.get_packet()
				bytes[k] += d.size() + 28
				if k == 0: a.set_dest_address(a.get_packet_ip(), a.get_packet_port())
				if cut or randi() % 100 < loss: continue
				q.append([t + lag + (randi() % (jit + 1)), k, d])
		var r := []
		for e in q:
			if e[0] <= t: [b, a][e[1]].put_packet(e[2])
			else: r.append(e)
		q = r
func mk(nm: String, cp: int):
	var v := SubViewport.new()
	v.own_world_3d = true
	v.world_2d = World2D.new()
	v.size = Vector2i(1280, 720)
	v.name = nm
	root.add_child(v)
	var api := SceneMultiplayer.new()
	set_multiplayer(api, NodePath("/root/" + nm))
	var m = load("res://main.tscn").instantiate()
	v.add_child(m)
	m.cfg.name = nm
	m.cfg.uid = nm
	m.cfg.all = true
	m.cfg.unlock = 0
	m.args = {"port": o("port", 25000), "cport": cp}
	ms.append(m)
	return m
func wait(f: Callable, sec: float, what: String) -> bool:
	var e := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < e:
		if f.call(): return true
		await process_frame
	bad.append("超时：" + what)
	return false
func sleep(s: float) -> void:
	var e := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < e: await process_frame
func same(tag: String) -> void: # 比对所有客户端和房主；途中的比对隔一会儿再看一次，两次都不同才算
	await sleep(1.2 / Engine.time_scale)
	var x := diffs(tag)
	if not x.is_empty():
		var ks := {}
		for e in x: ks[e.get_slice(" 差", 0)] = 1
		await sleep(1.5 / Engine.time_scale)
		x = diffs(tag).filter(func(e): return ks.has(e.get_slice(" 差", 0)))
	if tag != "途中" or not x.is_empty(): print("  [%s] 差异 %d %s" % [tag, x.size(), x.slice(0, 6)])
	bad.append_array(x)
func diffs(tag: String) -> Array:
	var all := []
	var h = ms[0].world
	for i in range(1, ms.size()):
		var c = ms[i].world
		if c == null: all.append("%s 客户端%d 没有世界" % [tag, i]); continue
		var n := 0
		var ex := []
		for id in h.ents: if not c.ents.has(id): ex.append("少了 %s#%d" % [h.ents[id].t, id])
		for id in c.ents:
			if not h.ents.has(id): ex.append("多了 %s#%d" % [c.ents[id].t, id]); continue
			var x = h.ents[id]
			var y = c.ents[id]
			if x.st != y.st and x.t != "foe": ex.append("%s#%d 状态 差%d/%d" % [x.t, id, x.st, y.st])
			if x.dyn and x.pos.distance_to(y.pos) > ((3.0 if x.t == "chase" else 0.35) + (_sp(x) * 0.35 if tag == "途中" else 0.0) if x.t != "foe" else 3.0) and not x.t in ["mover", "wheel", "swing", "log"]: ex.append("%s#%d 位置 差%.2f" % [x.t, id, x.pos.distance_to(y.pos)])
			if x.t == "foe" and absf(x.hp - y.hp) > 0.1: ex.append("foe#%d 血 差%.0f/%.0f" % [id, x.hp, y.hp])
			n += 1
		if h.heroes.keys().size() != c.heroes.keys().size(): ex.append("人数 %d/%d" % [h.heroes.size(), c.heroes.size()])
		for s in h.heroes:
			if not c.heroes.has(s): continue
			var a = h.heroes[s]
			var b = c.heroes[s]
			if a.pos().distance_to(b.pos()) > 1.0 + a.v.length() * 0.3: ex.append("英雄%d 位置 差%.2f" % [s, a.pos().distance_to(b.pos())])
			if a.hero != b.hero or a.hps != b.hps or a.dead != b.dead: ex.append("英雄%d 状态不同 %s %s" % [s, a.hps, b.hps])
		if absi(h.xp - c.xp) > (3 if tag == "途中" else 0) or h.cp != c.cp: ex.append("灯花/灯台 差%d/%d" % [h.xp, c.xp])
		for e in ex: all.append("%s 客户端%d %s" % [tag, i, e])
	return all
func _sp(x) -> float: return C.mt(x.body.linear_velocity).length() if "mass" in x and x.body else 0.0
func run() -> void:
	seed(o("seed", 5))
	var Lvs = load("res://src/levels.gd")
	var fix := func(v): return int(v) if v is float and v == floor(v) else v
	for a in OS.get_cmdline_user_args():
		if a.begins_with("["): # 只测某个房间：'["scale",5]'
			var r: Array = JSON.parse_string(a)
			r = r.map(func(v): return fix.call(v) if not v is Array else v.map(func(q): return q.map(fix) if q is Array else fix.call(q)))
			Lvs.custom.append(r)
			opt["room"] = a
	for a in OS.get_cmdline_user_args(): if "=" in a: opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var port := o("port", 25000)
	var n := o("n", 1)
	var sp := o("x", 1) # 加速倍数：网络延迟等比缩短
	Engine.time_scale = sp
	Engine.physics_ticks_per_second = 60 * sp
	Engine.max_physics_steps_per_frame = 8 * sp
	Engine.max_fps = 90 * sp
	var act: String = opt.get("do", "")
	process_frame.connect(func(): for p in prox: p.poll())
	var h = mk("host", 0)
	for i in n:
		var p := Proxy.new(port + 10 + i, port)
		p.lag = o("lag") / sp
		p.jit = o("jit") / sp
		p.loss = o("loss")
		prox.append(p)
		mk("cli%d" % (i + 1), port + 10 + i)
	await process_frame
	h.room.diff = o("diff", 1)
	h.room.mode = o("mode")
	h.open_room()
	h.room.diff = o("diff", 1)
	h.room.mode = o("mode")
	var early := n if act != "join" else 0
	for i in early:
		ms[i + 1].join("127.0.0.1")
		await wait(func(): return h.players.size() == i + 2 and ms[i + 1].online, 8, "客户端%d 加入" % (i + 1))
	h.start(o("lv", 1) - 1)
	await wait(func(): return h.world and not h.loading, 10, "房主建关")
	if act == "join":
		var hb := Bot.new() # 房主先玩半关，朋友再进
		h.auto = true
		h.world.god = true
		h.world.me.pad = hb.pad0()
		_play(hb, h)
		await sleep(o("after", 30))
		for i in n: ms[i + 1].join("127.0.0.1")
		for i in n: await wait(func(): return ms[i + 1].world and ms[i + 1].world.heroes.size() >= 2 and not ms[i + 1].loading, 10, "半路加入%d" % (i + 1))
		await sleep(1)
		await same("半路加入")
		for i in n: if ms[i + 1].world.me.pos().distance_to(h.world.cp) > 6: bad.append("加入者没有出现在灯台 %s %s" % [ms[i + 1].world.me.pos(), h.world.cp])
		return end()
	for i in n: await wait(func(): return ms[i + 1].world and not ms[i + 1].loading, 10, "客户端%d 建关" % (i + 1))
	for i in n: await wait(func(): return not h.world.heroes[i + 1].off, 5, "客户端%d 在场" % (i + 1))
	h.world.god = true
	if act == "drop": await drop(h); return end()
	if act == "gone": await gone(h); return end()
	if act == "flow": await flow(h); return end()
	var lead := o("lead", 1)
	var m = ms[lead]
	m.auto = true
	m.world.me.pad = Bot.new().pad0()
	var b := Bot.new()
	b.chw = h.world
	var t0 := Time.get_ticks_msec()
	var bs := [0, 0]
	if not prox.is_empty(): bs = prox[0].bytes.duplicate()
	var fin := [false]
	if o("trace") > 0: _trace(m, h, b, fin)
	_follow(m, fin)
	_mid(fin)
	await b.play(m.world, m.world.me, self)
	fin[0] = true
	for f in b.fails: bad.append("第%d关 %s" % [o("lv", 1), f])
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	if not prox.is_empty(): print("  流量：上行 %.1f KB/s 下行 %.1f KB/s，延迟读数 %d ms" % [(prox[0].bytes[0] - bs[0]) / dt / 1024, (prox[0].bytes[1] - bs[1]) / dt / 1024, h.rtt(1)])
	await wait(func(): return ms.all(func(x): return not x.res.is_empty()), 20, "所有人看到结算")
	await same("第%d关结束" % o("lv", 1))
	print("  用时 %.0f 秒" % dt)
	end()
func _play(b, m) -> void:
	b.play(m.world, m.world.me, self)
func _follow(m, fin: Array) -> void: # 其他人每隔几秒归队，保证能一起过终点
	while not fin[0]:
		await sleep(3 / Engine.time_scale)
		for x in ms:
			if x != m and x.world and m.world and x.world.me and not fin[0]:
				if m.world.me.on and m.world.me.floor_id == -2: x.world.me.warp(m.world.me.pos() + Vector2(-0.3, 0.05))
func _trace(m, h, b, fin: Array) -> void:
	var n := 0
	while not fin[0]:
		await physics_frame
		n += 1
		if n % o("trace") != 0: continue
		var c = m.world.me
		var r = h.world.heroes[m.slot]
		var s := "%.2f 客%s v%s on%d fl%d h%d | 房%s fl%d | %s" % [m.world.time, c.pos().snapped(Vector2(0.01, 0.01)), c.v.snapped(Vector2(0.1, 0.1)), int(c.on), c.floor_id, c.hero, r.pos().snapped(Vector2(0.01, 0.01)), r.floor_id, b.cur]
		for e in h.world.ents.values(): if e.dyn and m.world.ents.has(e.id): s += " %s%s%.2f/%s%.2f" % [e.t, e.pos.snapped(Vector2(0.01, 0.01)), e.rot, m.world.ents[e.id].pos.snapped(Vector2(0.01, 0.01)), m.world.ents[e.id].rot]
		print(s)
func _mid(fin: Array) -> void:
	while not fin[0]:
		await sleep(20 / Engine.time_scale)
		if not fin[0] and ms[0].world: await same("途中")
func drop(h) -> void:
	await sleep(1)
	var c = ms[1]
	prox[0].cut = true
	print("  断网")
	await wait(func(): return h.players.size() == ms.size() - 1, 40, "房主发现掉线")
	await wait(func(): return c.retry > 0, 40, "客户端发现断线")
	h.world.spawn({"t": "box", "x": 4.0, "y": 8.0, "s": 1.4, "own": 0, "r": 0.0, "m": 1.0})
	await sleep(1)
	prox[0].cut = false
	print("  恢复")
	await wait(func(): return c.online and c.world and not c.loading and h.players.size() == ms.size(), 30, "自动重连")
	await sleep(1)
	await same("重连后")
	h.leave() # 房主主动走
	await wait(func(): return c.world == null and c.ui.page == "join" and c.retry == 0, 4, "客户端知道房主走了")
func gone(h) -> void:
	var c = ms[1]
	prox[0].cut = true # 房主那边彻底没了
	h.want_leave = true
	h._close()
	await wait(func(): return c.world == null and c.ui.page == "join" and c.retry == 0, 95, "重试用完后回到加入页")
func flow(h) -> void:
	h.emote(2)
	await wait(func(): return ms.slice(1).all(func(x): return x.hud.bub.has(0)), 3, "表情")
	ms[1].cfg.skills = ["ink1"]
	ms[1].prof_changed()
	await wait(func(): return h.world.heroes[1].sk("ink1"), 3, "技能同步")
	if o("mode") == 1:
		var used := {}
		for x in h.world.heroes.values(): used[x.hero] = 1
		if used.size() != h.world.heroes.size(): bad.append("经典模式英雄重复")
		ms[1].world.act(["sw", h.world.heroes[0].hero])
		await sleep(0.6)
		if h.world.heroes[1].hero == h.world.heroes[0].hero: bad.append("经典模式换到了别人的英雄")
	h.world.finish()
	await wait(func(): return ms.all(func(x): return x.ui.page == "result"), 8, "结算页")
	for x in ms: if x.cfg.unlock < 1: bad.append("没有解锁下一关")
	h.start(6)
	await wait(func(): return ms.all(func(x): return x.world and not x.loading and x.world.idx == 6 and x.ui.page == ""), 10, "下一关")
	await sleep(2)
	await same("换关")
	h.end_game()
	await wait(func(): return ms.all(func(x): return x.world == null and x.ui.page == "lobby"), 5, "回房间")
	ms[-1].leave()
	await wait(func(): return h.players.size() == ms.size() - 1, 5, "主动离开")
	ms[-1].join("127.0.0.1")
	await wait(func(): return h.players.size() == ms.size(), 8, "再次加入")
	h.set_room("level", 11)
	await wait(func(): return ms.slice(1).all(func(x): return int(x.room.level) == 11), 3, "房间设置同步")
func end() -> void:
	for e in bad.slice(0, 12): print("  问题：", e)
	print("NET %s %s" % ["OK" if bad.is_empty() else "BAD", opt])
	quit(mini(bad.size(), 100))
