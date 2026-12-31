class_name Hud
extends Control
var game: Game
var font: Font
var panel: Control
var panel_kind := ""
var load_: Control
var load_t := 0.0
var toasts := []
var pops := []
var marks := []
var want_crouch := false
var spec := ""
var aimt := {}
var aim_t := 0.0
var inter := {}
var hurt_a := 0.0
var hit_a := 0.0
var map_on := false
var rot_mode := false
var mapimg: ImageTexture
var seen := {}
var known := {}
var tip := ""
var tip_t := 0.0
var rot_acc := Vector2.ZERO
var stick := -1
var so := Vector2.ZERO
var sp := Vector2.ZERO
var lookf := -1
var fingers := {}
var btns := {}
var held := {}
var insets := Vector2.ZERO
var tab := "item"
var mouse := false
var topbar: HBoxContainer
var throw_t := -1.0
var keyv := Vector2.ZERO
func setup(g: Game) -> Hud:
	game = g
	font = g.font
	theme = UI.theme(font)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	topbar = UI.hb([UI.btn("当铺", func(): open("shop"), true), UI.btn("航程", func(): open("route"), true), UI.btn("房间", func(): open("room"))])
	topbar.add_theme_constant_override("separation", 14)
	add_child(topbar)
	topbar.visible = false
	load_ = ColorRect.new()
	load_.color = Color("0a1216")
	load_.set_anchors_preset(PRESET_FULL_RECT)
	add_child(load_)
	load_.visible = false
	g.phase_changed.connect(func(): close(); map_on = false; rot_mode = false; want_crouch = false; refresh())
	return self
func modal() -> bool:
	return panel != null and panel_kind != "result" or load_.visible
func in_game() -> bool:
	return game.phase != "menu" and not load_.visible
# ------------ 面板 ------------
func close() -> void:
	if panel:
		panel.queue_free()
		panel = null
		panel_kind = ""
func frame(title: String, w := 980.0, h := 610.0, can := true) -> VBoxContainer:
	close()
	var p := PanelContainer.new()
	var vs := get_viewport_rect().size
	w = minf(w, vs.x - 40)
	h = minf(h, vs.y - 24)
	p.custom_minimum_size = Vector2(w, h)
	p.size = Vector2(w, h)
	p.position = (vs - p.size) * .5
	add_child(p)
	panel = p
	var v := UI.vb([], 12)
	p.add_child(v)
	var hd := UI.hb([UI.ex(UI.lab(title, 30, UI.LAMP))])
	if can:
		var b := UI.btn("关闭", close, false, 50)
		b.custom_minimum_size.x = 110
		hd.add_child(b)
	v.add_child(hd)
	return v
func open(k: String) -> void:
	match k:
		"shop":
			_shop()
		"route":
			_route()
		"room":
			_room()
		"pause":
			_pause()
		"set":
			settings()
		"book":
			book()
	panel_kind = k
func _shop() -> void:
	var keep := 0
	if panel_kind == "shop" and panel:
		var os = panel.find_children("*", "ScrollContainer", true, false)
		if os.size():
			keep = os[0].scroll_vertical
	var v := frame("潮汐当铺　　公账 %d 文" % game.run.money, 1080, 660)
	panel_kind = "shop"
	if game.meP == null:
		return
	var t := UI.hb()
	for q in [["item", "道具"], ["up", "个人升级"]]:
		var b := UI.btn(q[1], func(): tab = q[0]; _shop(), tab == q[0], 50)
		b.custom_minimum_size.x = 170
		t.add_child(b)
	t.add_child(UI.ex(UI.lab("　钱是全队共用的，买的道具和升级归自己", 18, UI.MUTE)))
	v.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	if tab == "item":
		for k in Data.ITEMS:
			var I: Dictionary = Data.ITEMS[k]
			g.add_child(_card(I.name, I.desc, I.price, func(): game.c_buy.rpc_id(1, k, false)))
	else:
		for k in Data.UPS:
			var h := game.meP.up(k)
			g.add_child(_card("%s　%d级" % [Data.UPS[k].name, h], Data.UPS[k].desc, Data.up_price(k, h), func(): game.c_buy.rpc_id(1, k, true)))
	var s := UI.scroll(g)
	v.add_child(s)
	if keep:
		await get_tree().process_frame
		if is_instance_valid(s):
			s.scroll_vertical = keep
func _card(n: String, d: String, pr: int, f: Callable) -> Control:
	var b := UI.btn("%d 文" % pr, f, game.run.money >= pr, 56, 20)
	b.custom_minimum_size.x = 118
	b.disabled = game.run.money < pr
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UI.sb(Color("142328"), Color("26404a"), 1, 10, 14))
	c.add_child(UI.hb([UI.ex(UI.vb([UI.lab(n, 22), UI.lab(d, 17, UI.MUTE, true)], 2)), b]))
	return UI.ex(c)
func _route() -> void:
	var v := frame("第 %d 夜　选择航程" % game.run.level, 1100, 560)
	panel_kind = "route"
	var h := UI.hb([], 16)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	for i in game.run.choices.size():
		var c: Array = game.run.choices[i]
		var th := Data.theme(c[0])
		var m: Dictionary = Data.MODS[c[1]]
		var pn := PanelContainer.new()
		pn.add_theme_stylebox_override("panel", UI.sb(Color(th.fog).lerp(Color(th.wall[1]), .22), Color(th.lamp), 2, 12, 18))
		var go := UI.btn("启航" if Net.host() else "等房主选择", func(): close(); game.start_level(i), true)
		go.disabled = not Net.host()
		var sp2 := Control.new()
		sp2.size_flags_vertical = SIZE_EXPAND_FILL
		pn.add_child(UI.vb([UI.lab(th.name, 30, Color(th.lamp)), UI.lab(th.desc, 18, UI.PAPER, true), UI.lab("契约：" + m.name, 22, UI.LAMP), UI.lab(m.desc, 18, UI.MUTE, true), UI.lab("货价 ×%.2f" % m.pay, 20), sp2, go]))
		h.add_child(UI.ex(pn))
	v.add_child(h)
	var pl := Data.level_plan(game.run.level, game.np(), "none")
	v.add_child(UI.lab("本夜约 %d 座秤台，总账额约 %d 文。当前 %d 人，账额、货量、怪物数量和伤害已按人数调整。" % [pl.scales, int(pl.quota), game.np()], 18, UI.MUTE, true))
func _room() -> void:
	var v := frame("房间", 860, 560)
	panel_kind = "room"
	for i in 3:
		var n := "空位"
		var c := UI.MUTE
		for k in Net.players:
			if Net.players[k].slot == i:
				n = Net.players[k].name + ("（房主）" if k == 1 else "")
				c = Data.PCOL[i]
		if not Net.active and i == 0:
			n = Store.s.name + "（单人）"
			c = Data.PCOL[0]
		v.add_child(UI.lab("%s　%s" % [Data.PCNAME[i], n], 26, c))
	if Net.host() and Net.active:
		v.add_child(UI.lab("把下面的地址告诉队友，端口 %d。用蒲公英时选它分配的虚拟 IP（通常是 10. 或 172. 开头）：" % Data.PORT, 19, UI.MUTE, true))
		v.add_child(UI.lab("　".join(Net.local_ips()), 28, UI.LAMP, true))
	elif Net.active:
		v.add_child(UI.lab("延迟 %d 毫秒" % Net.rtt(), 20, UI.MUTE))
	v.add_child(UI.hb([UI.ex(UI.btn("设置", func(): open("set"))), UI.ex(UI.btn("图鉴", func(): open("book"))), UI.ex(UI.btn("离开", _quit))]))
func _pause() -> void:
	var v := frame("暂停（游戏仍在进行）", 560, 470)
	panel_kind = "pause"
	for q in [["继续", close], ["房间与地址", func(): open("room")], ["设置", func(): open("set")], ["怪物与玩法图鉴", func(): open("book")], ["离开本局", _quit]]:
		v.add_child(UI.btn(q[0], q[1], q[0] == "继续"))
func _quit() -> void:
	if Net.host() and game.phase == "hub" and game.st.size():
		for pid in game.st:
			game.rec(game.st[pid].uid).inv = game.st[pid].inv
	if Net.host() and game.phase == "hub":
		game.save_run()
	Net.cancel()
	load_.visible = false
	game.leave()
func settings() -> void:
	var v := frame("设置", 860, 640)
	panel_kind = "set"
	var b := UI.vb([], 12)
	v.add_child(UI.scroll(b))
	var S: Dictionary = Store.s
	for q in [["视角灵敏度", "sens", .3, 2.5, .05], ["视野", "fov", 60, 100, 1], ["按钮大小", "btn", .75, 1.35, .05], ["总音量", "vol", 0, 1, .05], ["音乐音量", "mus", 0, 1, .05]]:
		var sl := HSlider.new()
		sl.min_value = q[2]
		sl.max_value = q[3]
		sl.step = q[4]
		sl.value = S[q[1]]
		sl.custom_minimum_size.y = 44
		var l := UI.lab(str(snappedf(S[q[1]], .01)), 20)
		l.custom_minimum_size.x = 60
		sl.value_changed.connect(_slide.bind(q[1], l))
		b.add_child(UI.hb([UI.ex(UI.lab(q[0]), .5), UI.ex(sl, 1.2), l]))
	for q in [["画质", "q", ["流畅", "均衡", "清晰"], [0, 1, 2]], ["帧率上限", "fps", ["30", "60", "90", "120"], [30, 60, 90, 120]], ["灯光阴影", "shadow", ["关", "开"], [false, true]], ["震动", "vib", ["关", "开"], [false, true]]]:
		var h := UI.hb([UI.ex(UI.lab(q[0]), .8)])
		for i in q[2].size():
			h.add_child(UI.ex(UI.btn(q[2][i], func(): _opt(q[1], q[3][i]), S[q[1]] == q[3][i], 50, 20)))
		b.add_child(h)
	panel.tree_exited.connect(func(): Store.save())
func _slide(x: float, k: String, l: Label) -> void:
	Store.s[k] = x
	l.text = str(snappedf(x, .01))
	Store.apply()
	if game.meP:
		game.meP.cam.fov = Store.s.fov
func _opt(k: String, v: Variant) -> void:
	Store.s[k] = v
	Store.apply()
	if game.meP and game.meP.spot:
		game.meP.spot.shadow_enabled = Store.s.shadow
	settings()
func book() -> void:
	var v := frame("图鉴", 1040, 660)
	panel_kind = "book"
	var b := UI.vb([], 8)
	v.add_child(UI.scroll(b))
	for s in ["怎么玩", "1. 用潮线抓起古物，搬进浮灯筏或直接送到亮着的铜秤台。磕碰会掉价，摔碎就没了。", "2. 敲秤台旁的钟开秤，凑够账额再敲一次落罩结账。落罩前离开铜盘，否则会被砸伤。", "3. 所有秤台结清后回到渡船敲号角离岸。船上剩余的古物按半价折算。", "4. 重物需要合力：两三个人同时抓同一件，拉力会叠加。", "5. 队友倒下会留下灯芯，搬到渡船上停两秒，或放上秤台一起结账，就能复活。倒下的人可以操控灯芯蹦跳。", "6. 对准队友时可以分给对方10点灯油，也能用潮线把人拽走。", "7. 蹲进桌子底下能躲开大多数怪物。关灯更难被发现。滚灯能撞晕小怪，也能躲掉一半伤害。", "怪物"]:
		b.add_child(UI.lab(s, 24 if s.length() < 5 else 19, UI.LAMP if s.length() < 5 else UI.PAPER, true))
	for k in Data.MON:
		var M: Dictionary = Data.MON[k]
		b.add_child(UI.lab("%s　%s　第%d夜起" % [M.name, ["", "一阶", "二阶", "三阶"][M.tier], M.lv], 21, [Color.WHITE, Color("a8d8a0"), Color("ffc060"), Color("ff7060")][M.tier]))
		b.add_child(UI.lab("　" + M.desc, 18, UI.MUTE, true))
	b.add_child(UI.lab("邪物", 24, UI.LAMP))
	for s in ["哭瓷娃：抓着会一直哭，引来怪物", "雷珠匣：碎了会爆炸", "飞天灯：抓住后几乎没有重量", "贪嘴罐：会咬抓着它的人", "招财磁石：把附近的小件吸过来", "药师像：抓着时慢慢恢复灯油", "冰封锦鲤：离开浮灯筏会融化掉价"]:
		b.add_child(UI.lab("　" + s, 18, UI.MUTE, true))
func result(d: Dictionary) -> void:
	await get_tree().create_timer(.1).timeout
	while load_.visible or game.building:
		await get_tree().process_frame
	var v := frame("灯灭了" if d.has("over") else "第 %d 夜　平安离岸" % d.level, 640, 380)
	panel_kind = "result"
	if d.has("over"):
		for s in ["倒在第 %d 夜的%s" % [d.level, d.theme], "累计入账 %d 文" % d.earned, "搬出 %d 件，摔碎 %d 件，击退怪物 %d 只" % [d.stats.get("items", 0), d.stats.get("broke", 0), d.stats.get("kill", 0)], "接下来在戏台上争夺灯王金冠" if game.phase == "ring" else "回到渡船，从第一夜重新开始"]:
			v.add_child(UI.lab(s, 24, UI.PAPER, true))
	else:
		for s in ["%s　入账 %d 文" % [d.theme, d.pay], "用时 %d 分 %d 秒" % [d.time / 60, d.time % 60], "没赶上船：" + "、".join(d.left) if d.left.size() else "全员归船"]:
			v.add_child(UI.lab(s, 24, UI.PAPER, true))
	var p := panel
	get_tree().create_timer(7).timeout.connect(func(): if panel == p and is_instance_valid(p): close())
func loading(d: Dictionary) -> void:
	for c in load_.get_children():
		c.queue_free()
	var th := Data.theme(d.theme)
	var a: String = {"hub": "渡船", "ring": "戏台擂赛"}.get(d.phase, th.name)
	var s: String = {"hub": "清点货物，准备下一趟", "ring": "把别人扫下台去，最后站着的戴金冠"}.get(d.phase, th.desc)
	var v := UI.vb([UI.lab(a, 58, Color(th.lamp) if d.phase == "level" else UI.LAMP), UI.lab(s, 24, UI.PAPER), UI.lab("第 %d 夜　%s" % [d.level, Data.MODS[d.mod].name + "：" + Data.MODS[d.mod].desc if d.phase == "level" else ""], 20, UI.MUTE), UI.lab("等待队友登岸…", 18, UI.MUTE)], 14)
	v.position = Vector2(90, 250)
	load_.add_child(v)
	load_.visible = true
	seen = {}
	known = {}
	mapimg = null
	marks = []
	aimt = {}
	inter = {}
	stick = -1
	lookf = -1
	fingers = {}
	held = {}
	move_child(load_, -1)
func started() -> void:
	load_.visible = false
	refresh()
	if game.phase == "level" and game.ltime < 5:
		toast("登岸：%s。先去找亮着的铜秤台" % game.theme.name)
	elif game.phase == "ring":
		toast("用铁锅把别人扫下台！")
func refresh() -> void:
	topbar.visible = game.phase == "hub"
	if panel_kind == "shop":
		_shop()
	elif panel_kind == "room":
		_room()
	queue_redraw()
func toast(s: String) -> void:
	if toasts.size() and toasts[-1].s == s and toasts[-1].t > 2:
		return
	else:
		toasts.append({s=s, t=4.5})
		if toasts.size() > 4:
			toasts.pop_front()
func pop(p: Vector3, s: String, c: Color) -> void:
	pops.append({p=p, s=s, c=c, t=1.6})
	if pops.size() > 14:
		pops.pop_front()
func mark_at(p: Vector3, s: String, c: Color, t: float) -> void:
	marks.append({p=p, s=s, c=c, t=t})
func hurt_fx(d: int) -> void:
	hurt_a = minf(1, .35 + d * .015)
func hitmark() -> void:
	hit_a = 1.0
func on_grab(o: Loot) -> void:
	rot_mode = false
	if o.base_mass * 16 > game.meP.strength() and o.spec != "raft":
		toast("太重了，叫队友一起抓")
func met(k: String) -> void:
	if not Store.s.tips.has(k):
		Store.s.tips[k] = 1
		Store.save()
		tip = "%s：%s" % [Data.MON[k].name, Data.MON[k].desc]
		tip_t = 7.0
# ------------ 逻辑 ------------
func _process(dt: float) -> void:
	for a in [toasts, pops, marks]:
		for e in a.duplicate():
			e.t -= dt
			if e.t <= 0:
				a.erase(e)
	hurt_a = maxf(0, hurt_a - dt * 1.3)
	hit_a = maxf(0, hit_a - dt * 5)
	tip_t -= dt
	queue_redraw()
	topbar.position = Vector2((size.x - topbar.size.x) * .5, 14)
	if load_.visible:
		load_t += dt
	if not in_game() or game.meP == null or game.gen == null:
		return
	var p := game.meP
	aim_t -= dt
	if aim_t < 0:
		aim_t = .1
		aimt = p.aim() if p.alive and p.grab == 0 else {}
		_find_inter()
		_see()
	# 键鼠(电脑测试/备用)
	var mv := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	var k := func(c): return Input.is_physical_key_pressed(c)
	if k.call(KEY_A):
		mv.x -= 1
	if k.call(KEY_D):
		mv.x += 1
	if k.call(KEY_W):
		mv.y -= 1
	if k.call(KEY_S):
		mv.y += 1
	keyv = mv.limit_length(1)
	var tv := Vector2.ZERO
	if stick >= 0:
		tv = (sp - so) / (78.0 * Store.s.btn)
	if modal():
		p.move = Vector2.ZERO
	elif not bot:
		p.move = keyv if keyv.length() > .1 else (tv.limit_length(1) if tv.length() > .12 else Vector2.ZERO)
		p.want_sprint = k.call(KEY_SHIFT) or tv.length() > 1.3 or (p.want_sprint and stick >= 0 and tv.length() > .9)
	if held.has("far"):
		p.gd = minf(p.gd + dt * 2.2, p.reach())
	if held.has("near"):
		p.gd = maxf(p.gd - dt * 2.2, 1.0)
	if throw_t >= 0:
		throw_t = minf(1, throw_t + dt * 1.4)
var bot := false
func _see() -> void:
	var g := game.gen
	if game.phase != "level":
		return
	var ci := g.cell_index(game.meP.position if game.meP.alive else game.speccam.position)
	for q in game.players.values():
		var c2 := g.cell_index(q.position)
		if c2 >= 0 and not seen.has(c2) and q.alive:
			seen[c2] = 1
			_mapimg()
	if ci >= 0:
		for o in game.objs.values():
			if o.worth() and not known.has(o.id) and o.position.distance_to(game.meP.position) < 9 and g.los(game.meP.position, o.position):
				known[o.id] = 1
func _find_inter() -> void:
	_fresh()
	inter = {}
	var p := game.meP
	if not p.alive:
		return
	var b := 2.7
	var f := p.look()
	f.y = 0
	f = f.normalized()
	if game.phase == "level":
		for i in game.scales.size():
			var d := game.bell_pos(i) - p.position
			if d.length() < b and game.scales[i].st in [1, 2]:
				b = d.length()
				inter = {k="bell", i=i, s="敲钟开秤" if game.scales[i].st == 1 else "敲钟结账"}
		var hd := game.gen.ferry + Vector3(0, 0, -3.4) - p.position
		if hd.length() < minf(b, 2.6) and p.grab == 0:
			b = hd.length()
			inter = {k="horn", i=0, s="鸣号离岸"}
		if inter.is_empty():
			for i in game.lv.door_nodes.size():
				var d: Vector3 = game.lv.door_nodes[i].p - p.position
				if d.length() < 2.3 and (f.dot(d.normalized()) > .2 or d.length() < 1):
					inter = {k="door", i=i, s="关门" if game.lv.door_nodes[i].open else "开门"}
	if aimt.has("p") and aimt.d < 3:
		inter = {k="share", i=aimt.p.slot, s="分灯油"}
	if aimt.has("o") and aimt.o.item != "" and not aimt.o.armed:
		inter = {k="pick", i=aimt.o.id, s="拾取 " + aimt.o.disp}
func _fresh() -> void: # 目标可能刚被移除
	if aimt.has("o") and not is_instance_valid(aimt.o) or aimt.has("p") and not is_instance_valid(aimt.p):
		aimt = {}
func press(id: String) -> void:
	_fresh()
	var p := game.meP
	if p == null:
		return
	if not p.alive:
		match id:
			"spec":
				game.spec_i += 1
			"hop":
				game.c_hop.rpc_id(1, Basis(Vector3.UP, game.specy) * Vector3.FORWARD)
			"menu":
				open("pause")
			"map":
				map_on = not map_on
		return
	match id:
		"grab":
			if p.grab == 0 and aimt.has("o") and aimt.o.item != "" and not aimt.o.armed:
				game.c_act.rpc_id(1, "pick", aimt.o.id)
			else:
				p.toggle_grab()
				rot_mode = false
		"jump":
			p.want_jump = true
		"crouch":
			want_crouch = not want_crouch
		"roll":
			p.do_roll()
		"lamp":
			p.lamp = not p.lamp
			Sfx.ui("click")
		"map":
			map_on = not map_on
		"rot":
			rot_mode = not rot_mode
		"menu":
			open("pause")
		"act":
			if not inter.is_empty():
				game.c_act.rpc_id(1, inter.k, inter.i)
		"use":
			use()
		"drop":
			if p.sel >= 0:
				game.c_act.rpc_id(1, "drop", p.sel)
		"ping":
			_ping()
		"s0", "s1", "s2":
			game.c_act.rpc_id(1, "sel", int(id[1]))
		"throw":
			throw_t = 0.0
func use() -> void:
	_fresh()
	var p := game.meP
	if p.cur() == null:
		return
	var tid = p.grab if p.grab > 0 and p.grab < 60000 else (aimt.o.id if aimt.has("o") else 0)
	game.c_use.rpc_id(1, p.eye(), p.look(), tid)
func _ping() -> void:
	_fresh()
	var p := game.meP
	var pos: Vector3
	var s := "看这里"
	if aimt.has("o"):
		pos = aimt.o.position
		s = aimt.o.disp
	else:
		var q := PhysicsRayQueryParameters3D.create(p.eye(), p.eye() + p.look() * 30, 17)
		var r := p.get_world_3d().direct_space_state.intersect_ray(q)
		pos = r.position if r else p.eye() + p.look() * 12
		for m in game.mons.values():
			var d: Vector3 = m.position + Vector3(0, 1, 0) - p.eye()
			if m.st != 7 and d.length() < 20 and d.normalized().dot(p.look()) > .94 and game.los(p.position, m.position):
				pos = m.position + Vector3(0, 1.6, 0)
				s = "当心" + (m.D.name if m.key != "mimic" else "！")
	game.c_ping.rpc(pos, s)
func release_btn(id: String) -> void:
	if id == "throw" and throw_t >= 0 and game.meP:
		game.meP.release(.45 + .55 * throw_t)
		throw_t = -1.0
		rot_mode = false
func _look(d: Vector2) -> void:
	var p := game.meP
	if p == null:
		return
	var s: float = .0042 * Store.s.sens
	if not p.alive:
		game.specy -= d.x * s
		game.specp = clampf(game.specp - d.y * s, -1.2, .6)
		return
	if rot_mode and p.grab > 0 and p.grab < 60000:
		var q := Basis(Vector3.UP, 0)
		p.grot = (Quaternion(Vector3.UP, d.x * s * 1.6) * Quaternion(Vector3.RIGHT, d.y * s * 1.6) * p.grot).normalized()
		return
	p.yaw = wrapf(p.yaw - d.x * s, -PI, PI)
	p.pitch = clampf(p.pitch - d.y * s, -1.45, 1.45)
func _input(e: InputEvent) -> void:
	if not in_game() or game.meP == null:
		return
	if modal():
		if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
			close()
		if e is InputEventScreenTouch and not e.pressed:
			_up(e.index)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index)
	elif e is InputEventScreenDrag:
		if e.index == stick:
			sp = e.position
			var r := 78.0 * float(Store.s.btn)
			var d := sp - so
			if d.length() > r * 1.6:
				so = sp - d.normalized() * r * 1.6
		elif e.index == lookf or fingers.get(e.index, "") in ["grab", "use", "throw", "jump"]:
			_look(e.relative)
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(e.relative * .6)
	elif e is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				press("use" if game.meP.cur() and game.meP.grab == 0 and aimt.is_empty() else "grab")
			MOUSE_BUTTON_RIGHT:
				use()
			MOUSE_BUTTON_WHEEL_UP:
				game.meP.gd = minf(game.meP.gd + .25, game.meP.reach())
			MOUSE_BUTTON_WHEEL_DOWN:
				game.meP.gd = maxf(game.meP.gd - .25, 1.0)
	elif e is InputEventKey and not e.echo:
		var m := {KEY_E: "act", KEY_SPACE: "jump", KEY_C: "crouch", KEY_Q: "roll", KEY_F: "lamp", KEY_TAB: "map", KEY_M: "map", KEY_R: "rot", KEY_G: "drop", KEY_Z: "ping", KEY_1: "s0", KEY_2: "s1", KEY_3: "s2", KEY_T: "throw", KEY_ESCAPE: "menu"}
		if e.physical_keycode == KEY_QUOTELEFT and e.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		if m.has(e.physical_keycode):
			if e.pressed:
				press(m[e.physical_keycode])
			else:
				release_btn(m[e.physical_keycode])
func _down(i: int, pos: Vector2) -> void:
	if topbar.visible and topbar.get_rect().grow(6).has_point(pos):
		return
	for id in btns:
		if pos.distance_to(btns[id].p) < btns[id].r * 1.12:
			fingers[i] = id
			held[id] = 1
			press(id)
			Store.vib(8)
			return
	if pos.x < size.x * .42 and stick < 0:
		stick = i
		so = pos
		sp = pos
	elif lookf < 0:
		lookf = i
func _up(i: int) -> void:
	if i == stick:
		stick = -1
		if game.meP:
			game.meP.want_sprint = false
	if i == lookf:
		lookf = -1
	if fingers.has(i):
		held.erase(fingers[i])
		release_btn(fingers[i])
		fingers.erase(i)
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST and game:
		if panel:
			close()
		elif in_game():
			open("pause")
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT:
		stick = -1
		lookf = -1
		fingers = {}
		held = {}
		throw_t = -1
# ------------ 绘制 ------------
func _t(p: Vector2, s: String, sz: int, c: Color, al := 0, out := 5) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := p - Vector2(w * [0.0, .5, 1.0][al], 0)
	if out:
		draw_string_outline(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out, Color(0, 0, 0, .75 * c.a))
	draw_string(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
func _bar(p: Vector2, w: float, h: float, f: float, c: Color) -> void:
	draw_rect(Rect2(p, Vector2(w, h)), Color(0, 0, 0, .55))
	draw_rect(Rect2(p + Vector2(2, 2), Vector2((w - 4) * clampf(f, 0, 1), h - 4)), c)
func _b(id: String, x: float, y: float, r: float, s: String, on := false, a := .42) -> void:
	var k: float = Store.s.btn
	var p := Vector2(size.x + x * k - insets.x if x < 0 else x * k + insets.x, size.y + y * k if y < 0 else y * k)
	r *= k
	btns[id] = {p=p, r=r}
	var h := held.has(id)
	draw_circle(p, r, Color(UI.LAMP, .75) if on or h else Color(.06, .11, .13, a))
	draw_arc(p, r, 0, TAU, 36, Color(UI.PAPER, .55), 2.0, true)
	_t(p + Vector2(0, r * .2), s, int(clampf(r * (.62 if s.length() < 2 else (.5 if s.length() < 3 else .36)), 15, 34)), UI.INK if on or h else UI.PAPER, 1, 0 if on or h else 4)
func _scr(p: Vector3) -> Variant:
	var c := get_viewport().get_camera_3d()
	if c == null or c.is_position_behind(p):
		return null
	return c.unproject_position(p)
func _edge(p: Vector3, s: String, c: Color) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var q = _scr(p)
	var m := Rect2(90 + insets.x, 150, size.x - 390 - insets.x, size.y - 400)
	var d := int(cam.global_position.distance_to(p))
	var v: Vector2
	if q != null and m.has_point(q):
		v = q
	else:
		var l := cam.to_local(p)
		var dir := Vector2(l.x, -l.y * .3 + (0.4 if l.z > 0 else 0.0)).normalized()
		var ce := m.get_center()
		var k := minf(m.size.x * .5 / maxf(.01, absf(dir.x)), m.size.y * .5 / maxf(.01, absf(dir.y)))
		v = ce + dir * k
	draw_colored_polygon(PackedVector2Array([v + Vector2(0, -9), v + Vector2(8, 0), v + Vector2(0, 9), v + Vector2(-8, 0)]), c)
	_t(v + Vector2(0, 28), "%s %dm" % [s, d], 17, c, 1)
func _mapimg() -> void:
	var g := game.gen
	var im := Image.create(g.W, g.H, false, Image.FORMAT_RGBA8)
	for z in g.H:
		for x in g.W:
			var show := false
			for a in [0, -1]:
				for b in [0, -1]:
					var ci: int = g.cell_at.get(Vector2i(floori((x + a) / 13.0), floori((z + b) / 13.0)), -1)
					if ci >= 0 and seen.has(ci):
						show = true
			if not show:
				continue
			var v := g.at(x, z)
			var c := Color(.55, .62, .58, .75)
			if v == 35:
				c = Color(.08, .13, .15, .85)
			elif v == 126:
				c = Color(.2, .45, .55, .8)
			elif v == 88:
				c = Color(0, 0, 0, .9)
			elif g._ish(v):
				c = Color(.72, .74, .62, .8)
			elif not g.walkable(v):
				c = Color(.36, .32, .26, .8)
			im.set_pixel(x, z, c)
	mapimg = ImageTexture.create_from_image(im)
func _draw() -> void:
	_fresh()
	btns = {}
	if not in_game() or game.meP == null or game.gen == null:
		return
	var p := game.meP
	var S := size
	var sa := DisplayServer.get_display_safe_area()
	var ws := DisplayServer.window_get_size()
	insets.x = maxf(0, float(sa.position.x) / maxf(1, ws.x) * S.x) if OS.has_feature("mobile") else 0.0
	var X := 20 + insets.x
	if p.danger > 0 or hurt_a > 0:
		var c := Color(.75, .08, .05, maxf(hurt_a * .55, minf(p.danger, 1) * (.12 + .06 * sin(Time.get_ticks_msec() * .008))))
		var z := Color(c, 0)
		var e := 150.0
		draw_polygon([Vector2(0, 0), Vector2(S.x, 0), Vector2(S.x, e), Vector2(0, e)], [c, c, z, z])
		draw_polygon([Vector2(0, S.y - e), Vector2(S.x, S.y - e), Vector2(S.x, S.y), Vector2(0, S.y)], [z, z, c, c])
		draw_polygon([Vector2(0, 0), Vector2(e, 0), Vector2(e, S.y), Vector2(0, S.y)], [c, z, z, c])
		draw_polygon([Vector2(S.x - e, 0), Vector2(S.x, 0), Vector2(S.x, S.y), Vector2(S.x - e, S.y)], [z, c, c, z])
	# 状态
	_bar(Vector2(X, 18), 230, 24, float(p.hp) / p.maxhp, Color("ff9a3c") if p.hp > 30 else UI.BAD)
	_t(Vector2(X + 8, 37), "灯油 %d" % p.hp, 17, Color.WHITE)
	_bar(Vector2(X, 46), 230, 12, p.sta / p.stamax, UI.TEAL.lightened(.2))
	var y := 84.0
	for q in game.players.values():
		if q == p:
			continue
		_t(Vector2(X, y), q.pname, 18, Data.PCOL[q.slot])
		if q.alive:
			_bar(Vector2(X + 96, y - 13), 110, 12, float(q.hp) / q.maxhp, Data.PCOL[q.slot])
		else:
			_t(Vector2(X + 96, y), "灯灭", 17, UI.BAD)
		y += 26
	_t(Vector2(X, y + 2), "公账 %d 文" % game.run.money, 18, Color("ffe090"))
	if game.phase == "level":
		var o := ""
		var cs := game.cur_scale
		if game.leave_t > 0:
			o = "离岸倒计时 %d" % ceili(game.leave_t)
		elif cs >= 0 and cs < game.scales.size():
			var s: Dictionary = game.scales[cs]
			o = "秤台 %d/%d　" % [cs + 1, game.scales.size()] + ("%d / %d 文" % [s.v, s.q] if s.st == 2 else ("账额 %d 文，去敲钟" % s.q if s.st == 1 else "落罩中"))
		elif game.scales.size():
			o = "账已结清，回渡船鸣号离岸"
		_t(Vector2(S.x * .5, 36), o, 24, UI.LAMP if not game.tide else UI.BAD, 1)
		_t(Vector2(S.x * .5, 60), "第%d夜 %s%s" % [game.run.level, game.theme.name, "·" + Data.MODS[game.mod].name if game.mod != "none" else ""], 16, UI.MUTE, 1)
		if cs >= 0:
			_edge(game.gen.scales[cs] + Vector3(0, 1.6, 0), "秤台", Color("ffd070"))
		elif game.scales.size():
			_edge(game.gen.ferry + Vector3(0, 1.6, 0), "渡船", Color("70e0d0"))
		for w in game.objs.values():
			if w.spec == "wick":
				_edge(w.position, (Net_name(w.owner_slot)) + "的灯芯", Data.PCOL[maxi(0, w.owner_slot)])
	elif game.phase == "ring":
		_t(Vector2(S.x * .5, 40), "灯王擂　把别人扫下台", 26, UI.LAMP, 1)
	for m in marks:
		_edge(m.p, m.s, Color(m.c, minf(1, m.t)))
	for q in pops:
		var v = _scr(q.p + Vector3(0, (1.6 - q.t) * .6, 0))
		if v != null:
			_t(v, q.s, 26, Color(q.c, minf(1, q.t * 2)), 1)
	var ty := 100.0
	for q in toasts:
		_t(Vector2(S.x * .5, ty), q.s, 21, Color(UI.PAPER, minf(1, q.t)), 1)
		ty += 29
	if tip_t > 0:
		_t(Vector2(S.x * .5, S.y * .3), tip, 23, Color("ff9070"), 1)
	if not Net.host() and game.last_snap > 0 and Time.get_ticks_msec() - game.last_snap > 2500:
		_t(Vector2(S.x * .5, S.y * .4), "等待房主响应…", 26, UI.BAD, 1)
	if Net.active and not Net.host():
		_t(Vector2(S.x - 220 - insets.x, 24), "%dms" % Net.rtt(), 14, UI.MUTE, 2)
	_b("menu", -40, 40, 28, "菜单")
	_b("map", -110, 40, 28, "地图", map_on)
	if not p.alive:
		_t(Vector2(S.x * .5, S.y - 120), "你的灯灭了" + ("　正在看 " + spec if spec != "" else ""), 26, UI.PAPER, 1)
		_b("spec", -110, -110, 52, "切换")
		if game.phase == "level":
			_b("hop", -240, -90, 52, "蹦跳")
		_map()
		return
	# 准星与目标
	var C := S * .5
	var g = game.objs.get(p.grab)
	draw_circle(C, 3, Color(1, 1, 1, .75))
	if hit_a > 0:
		for a in 4:
			var d := Vector2.from_angle(PI / 4 + a * PI / 2)
			draw_line(C + d * 9, C + d * 18, Color(1, .4, .3, hit_a), 3)
	var ao = g if g else aimt.get("o", null)
	if ao and not is_instance_valid(ao):
		ao = null
	if ao:
		if g == null:
			draw_arc(C, 15, 0, TAU, 28, Color(UI.LAMP, .9), 2.5, true)
		var need := ceili(ao.base_mass * 16.0 / 265.0)
		var s: String = ao.disp
		if ao.worth():
			s += "　%d文" % ao.value
		_t(C + Vector2(0, 46), s, 21, Color("ffe6b0"), 1)
		if ao.worth() and need > 1:
			_t(C + Vector2(0, 70), "偏重，约需%d人合力" % need, 17, Color("ffa070"), 1)
	elif aimt.has("p"):
		draw_arc(C, 15, 0, TAU, 28, Data.PCOL[aimt.p.slot], 2.5, true)
	# 摇杆
	var r: float = 78.0 * Store.s.btn
	var o0 := so if stick >= 0 else Vector2(150 + insets.x, S.y - 150)
	draw_circle(o0, r, Color(.06, .11, .13, .3))
	draw_arc(o0, r, 0, TAU, 44, Color(UI.PAPER, .35), 2, true)
	var kn := (sp - so).limit_length(r * 1.3) if stick >= 0 else Vector2.ZERO
	draw_circle(o0 + kn, 32, Color(UI.LAMP if p.sprint else UI.PAPER, .6))
	if stick >= 0:
		_t(o0 - Vector2(0, r + 12), "推到底奔跑", 15, Color(UI.PAPER, .5), 1)
	# 按钮
	_b("grab", -135, -130, 62, "放下" if p.grab else "抓取", p.grab != 0)
	_b("jump", -48, -232, 38, "跳")
	_b("crouch", -250, -58, 40, "蹲", p.crouch)
	_b("roll", -338, -52, 34, "滚灯")
	_b("lamp", -48, -318, 32, "灯", p.lamp)
	_b("ping", -48, -392, 28, "标记")
	if p.grab and p.grab < 60000 and (g == null or g.spec != "raft"):
		_b("throw", -240, -160, 42, "投掷", throw_t >= 0)
		_b("far", -150, -250, 32, "推远")
		_b("near", -150, -326, 32, "拉近")
		_b("rot", -240, -250, 32, "旋转", rot_mode)
		if throw_t >= 0:
			draw_arc(btns.throw.p, btns.throw.r + 7, -PI / 2, -PI / 2 + TAU * throw_t, 30, UI.LAMP, 6, true)
	elif p.cur():
		_b("use", -245, -165, 46, "使用")
		_b("drop", -330, -130, 28, "丢弃")
	for i in 3:
		var bx := S.x * .5 - 100 + i * 100
		var by := S.y - 42
		var it = p.inv[i]
		var on := p.sel == i
		btns["s%d" % i] = {p=Vector2(bx, by), r=40}
		draw_style_box(UI.sb(Color(UI.LAMP, .3) if on else Color(.06, .11, .13, .5), UI.LAMP if on else Color(UI.PAPER, .35), 2, 8), Rect2(bx - 45, by - 34, 90, 64))
		if it:
			_t(Vector2(bx, by), Data.ITEMS[it.id].name, 16, UI.PAPER, 1, 3)
			_t(Vector2(bx, by + 21), "×%d" % it.n if it.n < 900 else "", 14, Color("ffe090"), 1, 3)
	if not inter.is_empty():
		_b("act", -430, -190, 50, inter.s.left(4) if inter.k != "pick" else "拾取", true)
		if inter.k == "pick":
			_t(btns.act.p + Vector2(0, -62), inter.s, 18, UI.PAPER, 1)
	_map()
func Net_name(s: int) -> String:
	var q := game.by_slot(s)
	return q.pname if q else "队友"
func _map() -> void:
	if not map_on or game.phase != "level":
		return
	if mapimg == null:
		_mapimg()
	var g := game.gen
	var k := minf((size.y - 190) / g.H, size.x * .5 / g.W)
	var o := Vector2(size.x * .5 - g.W * k * .5, 86)
	draw_rect(Rect2(o - Vector2(8, 8), Vector2(g.W, g.H) * k + Vector2(16, 16)), Color(0, 0, 0, .4))
	draw_texture_rect(mapimg, Rect2(o, Vector2(g.W, g.H) * k), false)
	var f := func(p: Vector3) -> Vector2: return o + Vector2(p.x, p.z) * k
	draw_rect(Rect2(f.call(g.ferry) - Vector2(7, 9), Vector2(14, 18)), Color("70e0d0"))
	for i in g.scales.size():
		if game.scales.size() > i and game.scales[i].st != 0:
			draw_arc(f.call(g.scales[i]), 9, 0, TAU, 20, Color("708070") if game.scales[i].st == 4 else Color("ffd070"), 4)
	for i in known.keys():
		if game.objs.has(i):
			var ob: Loot = game.objs[i]
			if ob.raft == null:
				draw_circle(f.call(ob.position), 2.5 + minf(3, ob.value / 900.0), Color("ffe080"))
		else:
			known.erase(i)
	for r in game.rafts:
		draw_rect(Rect2(f.call(r.position) - Vector2(4, 4), Vector2(8, 8)), Color("ff9a3c"), false, 2)
	if game.meP.up("eye") > 0:
		for m in game.mons.values():
			if m.st != 7 and m.position.distance_to(game.meP.position) < 10 + 8 * game.meP.up("eye"):
				draw_circle(f.call(m.position), 5, UI.BAD)
	for q in game.players.values():
		if q.alive:
			var c: Vector2 = f.call(q.position)
			draw_circle(c, 6, Data.PCOL[q.slot])
			draw_line(c, c + Vector2(-sin(q.yaw), -cos(q.yaw)) * 14, Data.PCOL[q.slot], 3)
