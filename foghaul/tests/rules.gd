extends Node
## 规则自检: --rules  配合 --fixed-fps 60 --headless
var main
var g: Game
var fails := 0
func ok(c: bool, s: String) -> void:
	print("  ", "OK  " if c else "FAIL", " ", s)
	if not c:
		fails += 1
func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
func lvl(lv: int, md := "none", th := "pawn") -> void:
	Store.del_run(2)
	g.host_new(2, false)
	await wait(.8)
	g.run.level = lv
	g.run.choices[0] = [th, md]
	g.start_level(0)
	await wait(.5)
	while g.building or g.starting:
		await wait(.1)
	await wait(.8)
	g.spawnq = []
func mon(k: String, off: Vector3) -> Monster:
	var id := 100 + g.mons.size()
	g._mkmon(id, k, g.meP.position + off)
	return g.mons[id]
func clear_mon() -> void:
	for m in g.mons.values():
		m.queue_free()
	g.mons = {}
func heal() -> void:
	for s in g.st.values():
		s.hp = 100
		s.alive = true
	g.mark()
func _ready() -> void:
	g = main.game
	main.hud.bot = true
	await wait(.4)
	await lvl(3)
	var p := g.meP
	var c: Vector3 = g.gen.scales[0]
	p.position = c + Vector3(0, .15, 3.6)
	await wait(.3)
	var part := ""
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--rules="):
			part = q.substr(8)
	# 武器/怪物
	var S: Dictionary = g.st[1]
	for w in [] if part != "a" else ["oar", "wok", "harpoon", "popgun", "nailgun", "talisgun", "bomb", "lime", "cracker", "mine"]:
		clear_mon()
		heal()
		p.position = c + Vector3(0, .15, 3.6)
		p.knock = Vector3.ZERO
		p.velocity = Vector3.ZERO
		p.yaw = 0.0
		p.pitch = -1.0 if Data.ITEMS[w].type == "throw" else -.15
		var m := mon("drown", Vector3(0, 0, -1.7))
		S.inv = [{id=w, n=5}, null, null]
		S.sel = 0
		g.mark()
		await wait(.1)
		g.throwcd[1] = 0
		g.c_use.rpc_id(1, p.eye(), p.look(), 0)
		await wait(3.0 if Data.ITEMS[w].type in ["throw", "mine"] else .2)
		ok(m.hp < 220 or m.st == 4, "武器 %s 命中 (hp %.0f)" % [Data.ITEMS[w].name, m.hp])
	# 怪物攻击
	var mk: Array = Data.MON.keys()
	for k in (mk.slice(0, 6) if part == "b" else (mk.slice(6) if part == "c" else [])):
		clear_mon()
		S.inv = [null, null, null]
		S.sel = -1
		p.position = c + Vector3(0, .15, 0)
		p.lamp = true
		p.sta = 60
		heal()
		await wait(.2)
		var hp0: int = S.hp
		var m := mon(k, Vector3(0, 0, -3.0))
		m.yaw = PI
		m.cd = .2
		p.yaw = PI if k == "clay" else 0.0
		var seen := {}
		var va: Loot = null
		var gnaw := []
		if k == "rat":
			va = g._spawn("vase", p.position + Vector3(2, .5, -4), 900)
		var low := 100
		for i in 220:
			await wait(.1)
			seen[m.st] = 1
			if k == "rat":
				var nv: int = va.value if is_instance_valid(va) and g.objs.has(va.id) else 0
				if gnaw.is_empty() or gnaw[-1] != nv:
					gnaw.append(nv)
			low = mini(low, S.hp)
			if k == "watch":
				p.move = Vector2(.5 if i % 20 < 10 else -.5, 0) if m.st == 6 else Vector2.ZERO
			if low < 100 and i > 30 or not S.alive:
				break
		p.move = Vector2.ZERO
		if k == "conch":
			ok(seen.has(6), "怪物 哨螺 尖啸")
		else:
			ok(low < hp0 or k == "debt" and seen.has(5) or k == "rat" and gnaw.size() > 1, "怪物 %s 起作用 (最低 %d, 状态 %s)%s" % [Data.MON[k].name, low, seen.keys(), " 花瓶价值 %s" % str(gnaw) if k == "rat" else ""])
		for o in g.objs.values().filter(func(o): return o.spec == "wick"):
			g.remove(o)
		heal()
		g._sync_players()
		g.over_t = -1
	if part in ["a", "b", "c"]:
		print("RULES %s fails=%d" % [part, fails])
		get_tree().quit()
		return
	if part != "e" and part != "f":
		# 特殊躲避
		clear_mon()
		p.lamp = false
		p.position = c + Vector3(0, .15, 0)
		var mo := mon("moth", Vector3(0, 0, -5))
		await wait(3)
		ok(mo.st != 2, "关灯后噬灯蛾不追")
		p.lamp = true
		clear_mon()
		# 死亡/灯芯/复活
		heal()
		g.hurt(p, 999, Vector3.ZERO, "测试")
		await wait(.3)
		var wk = g.objs.values().filter(func(o): return o.spec == "wick")
		ok(wk.size() == 1 and not S.alive, "死亡留下灯芯")
		g.players[99] = _dummy()
		if wk.size():
			var sf: Vector3 = wk[0].safe
			wk[0].position = Vector3(c.x, -12, c.z)
			await wait(.4)
			ok(g.objs.has(wk[0].id) and not S.alive and wk[0].position.distance_to(sf) < 3, "灯芯掉坑回到坑边且不复活")
			wk[0].position = g.gen.ferry + Vector3(0, .5, 0)
			wk[0].linear_velocity = Vector3.ZERO
		await wait(3.0)
		ok(S.alive and S.hp > 0, "灯芯放船上复活 hp=%d" % S.hp)
		if g.players.has(99):
			g.players[99].queue_free()
			g.players.erase(99)
		# 抓取重物: 单人抬不动, 臂力升级后可以
		var o := g._spawn("vase", c + Vector3(0, 1, 0), 900)
		await wait(.6)
		p.position = c + Vector3(0, .15, 2.4)
		p.yaw = 0
		var d := o.global_position - p.eye()
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await wait(.2)
		p.toggle_grab()
		ok(p.grab == o.id, "潮线抓取花瓶")
		p.pitch = .1
		await wait(1.2)
		ok(o.position.y > .9, "花瓶被提起 y=%.2f" % o.position.y)
		var v0 := o.value
		p.release(1.0)
		await wait(1.5)
		ok(not g.objs.has(o.id) or o.value < v0, "投掷摔损")
		var li := g._spawn("safe", c + Vector3(0, .9, 0), 2500)
		await wait(.8)
		p.grab = li.id
		p.gd = 2.2
		p.pitch = .2
		await wait(1.5)
		ok(li.position.y < 1.0, "单人提不起密押柜 y=%.2f" % li.position.y)
		S.ups["str"] = 5
		g.mark()
		await wait(2.0)
		ok(li.position.y > .9, "臂力5级能提起 y=%.2f" % li.position.y)
		p.release()
		# 浮灯筏
		var r: Loot = g.rafts[0]
		r.position = c + Vector3(0, .5, 0)
		r.rotation = Vector3.ZERO
		await wait(.5)
		var cg := g._spawn("vase", r.position + Vector3(0, .6, 0), 900)
		await wait(1)
		p.position = r.position + Vector3(0, -.3, 2)
		p.yaw = 0
		p.grab = r.id
		for i in 40:
			p.move = Vector2(0, -.6)
			p.yaw += .04
			await wait(.05)
		p.move = Vector2.ZERO
		await wait(.5)
		ok(r.inside(cg.position) and cg.value > 700, "货物稳在筏里 价值 %d/900" % cg.value)
		ok(r.global_basis.y.y > .97, "筏保持水平")
		p.release()
		if part == "d":
			print("RULES d fails=", fails)
			get_tree().quit()
			return
	if part == "f":
		for m in Data.MODS.keys():
			await lvl(7, m, "ice")
			await wait(1.0)
			ok(g.objs.size() > 15 and g.phase == "level", "契约 %s 物件 %d" % [m, g.objs.size()])
		print("RULES f fails=", fails)
		get_tree().quit()
		return
	# 失败结算/存档
	var n0: int = g.run.level
	g.save_run()
	ok(int(Store.load_run(2).run.level) == n0, "存档读写")
	g.hurt(p, 999, Vector3.ZERO, "测试")
	await wait(9)
	ok(g.phase == "hub" and g.run.level == 1, "全灭后回到第一夜")
	# 擂台
	g.go_ring()
	await wait(2)
	ok(g.phase == "ring" and g.meP.cur() != null, "擂台开局持锅")
	await wait(8)
	ok(g.phase == "hub", "擂台结束回船")
	print("RULES fails=", fails)
	get_tree().quit()
func _dummy() -> Player:
	var q := Player.new()
	q.setup(g, 99, 2, "假人", false)
	q.position = g.gen.ferry
	g.add_child(q)
	return q
