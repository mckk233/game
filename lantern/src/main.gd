extends Node
const Sim := preload("res://src/sim.gd")
const D := preload("res://src/data.gd")
const Q := preload("res://src/quest.gd")
const Ship := preload("res://src/ship.gd")
const Sea := preload("res://src/seaworld.gd")
const Hud := preload("res://src/hud.gd")
const Win := preload("res://src/win.gd")
const Sonar := preload("res://src/sonar.gd")
const Eco := preload("res://src/eco.gd")
const Sfx := preload("res://src/sfx.gd")
const K := preload("res://src/kit.gd")
const PORT := 24545
var PORT_OFF := 0 # 只给自动测试并行开多局用
const PROTO := 5
const COLS := [Color("ffb347"), Color("5fe0c0"), Color("ff7a90")]
const SENS := 0.0042
const AMB := Color("ffc46b")
const SEAC := Color("6fe3cf")
const BAD := Color("ff6b5a")
const HELP := "交互：走近并面朝物体，会出现文字提示，再按右侧大按钮。文字本身点了没有反应。\n驾驶：左摇杆前后推进、左右转向；按“巡航”后，离开驾驶位也会一直朝船头开，撞上东西会自动停。靠近站点减速后按“停靠”。\n出舱：工坊右舷舱口。采矿、开箱、修设施、点信标都要出舱长按。材料回船自动入库。\n站点：停靠后从舱口走进大厅，可以买卖、接委托、升级潜艇、治疗、付费拖航。\n快捷栏：点底部格子选中。武器选中后出现开火键，消耗品选中后出现使用键。\n背包：左上角按钮。可以穿戴头盔、潜服、气瓶、脚蹼，设置快捷栏。\n深度：船和潜服都有耐压上限，超过会持续受伤。升级船壳、换潜服才能下得更深。\n炮台：灯炮舱里有上、下两个炮位，下炮台专打船底的怪。坐上去后可以直接切换上下炮台。炮台灯有自己的开关，关了船灯、断了电都能亮，但也会让怪物更容易发现你。\n进水：破口越多水涨得越快，水泵只能拖时间，先关舱门隔开，再把裂缝堵上。\n灯光：海里没有灯就什么也看不见。船灯和手电会引来怪物，关灯能躲开不少，但畏光魇专挑没灯的下手。\n放电线圈：驾驶位和炮台都能按，耗 35% 电池，电晕并震落贴在船壳上的东西。外面有潜水员时别按。\n电池：反应炉多发的电会存起来，缺电时自动顶上。\n火灾：船舱受重击或反应炉过热会起火，靠近长按灭火，带灭火器更快。关门能闷死火，积水能浇灭。\n舱内氧气：制氧机靠供电运转，断电、着火都会让舱里缺氧。\n流血：被咬会流血，用绷带或急救包止住，血味会引来怪物。\n声呐：被动能听到会动的东西，圈边亮弧是远处的响动，又宽又亮的是巨型怪物；主动能扫出地形和回波，但回波不分敌我，还会惊动怪物。\n舱内怪物：撬壳蟹会钻进来，关舱门能挡住它，用武器打掉。\n沉船不会结束游戏：会被拖回上个站点，损失一小部分灯币和材料。\n存档：房主自动存档，每个人的装备和技能都存在房主那里。"

var roster := {} # slot -> [peer, name, uid]
var my_slot := 0
var my_name := "船员"
var my_uid := ""
var voyage := {"slot": -1, "quick": true, "data": {}}
var playing := false
var sim: Sim
var ship: Node3D
var sea: Node3D
var hud: Control
var win: Control
var sfx: Node
var ui := CanvasLayer.new()
var hudl := CanvasLayer.new()
var cam := Camera3D.new()
var hand := MeshInstance3D.new()
var dlamp: SpotLight3D
var fill: Array[OmniLight3D] = []
var env: Environment
var body: CharacterBody3D
var avatars := {}
var yaw := 0.0
var pitch := 0.0
var out := false
var wpos := Vector3.ZERO
var wvel := Vector3.ZERO
var station := 9
var seat_t := 0.0 # 刚换岗位，等房主确认
var syaw := 0.0
var spitch := 0.0
var son := Sonar.new()
var slow_t := 0.0
var sp := Vector3.ZERO
var sy := 0.0
var t := 0.0
var send_t := 0.0
var snap_t := 0.0
var flush_t := 0.0
var save_t := 0.0
var hold_t := 0.0
var fire_t := 0.0
var fog_t := 0.0
var fog_c := Color.BLACK
var fog_d := 1.0
var shake := 0.0
var targets := []
var tap := {}
var hold := {}
var got_snap := false
var lobby_lbl: Label
var status: Label

func _ready() -> void:
	randomize()
	get_tree().quit_on_go_back = false
	add_child(ui)
	add_child(hudl)
	sfx = Sfx.new()
	add_child(sfx)
	hud = Hud.new()
	hudl.add_child(hud)
	win = Win.new()
	win.m = self
	hudl.add_child(win)
	hudl.visible = false
	hud.pressed.connect(_press)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = fog_c
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK # 海里没有环境光；舱内靠 fill 补光
	env.ambient_light_energy = 0.0
	env.fog_enabled = true
	env.fog_light_color = fog_c
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	# 舱内和大厅的补光。必须用点光源：手机渲染器里平行光不分图层，会把海里也照亮
	var fr := Node3D.new()
	add_child(fr)
	for p in [Vector3(0, 1.7, -8.5), Vector3(0, 1.7, -3.5), Vector3(0, 1.7, 1.5), Vector3(0, 1.7, 6.0), Vector3(-3.5, 502, 1), Vector3(3.5, 502, 1)]:
		var l := K.omni(fr, p, Color("8fa4c8"), 0.0, 6.5 if p.y < 100 else 13.0, 1)
		l.omni_attenuation = 0.5
		l.light_specular = 0.0
		fill.append(l)
	add_child(cam)
	cam.near = 0.05
	cam.far = 330
	cam.fov = 72
	dlamp = K.spot(cam, Vector3(0.3, -0.2, 0), Vector3.ZERO, Color("ffe6b8"), 12, 42, 34, 3)
	dlamp.visible = false
	var hb := BoxMesh.new()
	hb.size = Vector3(0.035, 0.05, 0.3)
	hand.mesh = hb
	hand.position = Vector3(0.2, -0.17, -0.55)
	hand.layers = 4
	cam.add_child(hand)
	K.omni(cam, Vector3(0.1, 0.3, 0.0), Color("ffe6c8"), 0.7, 2.0, 4)
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(func(): c_join.rpc_id(1, PROTO, my_name, my_uid))
	multiplayer.connection_failed.connect(func(): quit_to_menu("连不上房主：检查 IP、两边蒲公英是否都在线"))
	multiplayer.server_disconnected.connect(func(): quit_to_menu("和房主的连接断开了，可以重新加入"))
	var cf := ConfigFile.new()
	cf.load("user://me.cfg")
	my_name = cf.get_value("me", "name", my_name)
	my_uid = cf.get_value("me", "uid", "")
	if my_uid == "":
		my_uid = "%x%x" % [randi(), Time.get_ticks_usec()]
		cf.set_value("me", "uid", my_uid)
		cf.save("user://me.cfg")
	menu()
	if ResourceLoader.exists("res://tests/driver.gd"): add_child(load("res://tests/driver.gd").new())

# ---------- 菜单 ----------
func _clear() -> void:
	for c in ui.get_children(): c.queue_free()
func _btn(p: Control, s: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 23)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Win.sb(Color("1d4450") if st != "pressed" else Color("b5803a"), Color("ffb347"), 2, 10))
	b.pressed.connect(f)
	p.add_child(b)
	return b
func _lbl(p: Control, s: String, sz: int, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	return l
func _page(w := 680) -> VBoxContainer:
	_clear()
	var bg := ColorRect.new()
	bg.color = Color("08152a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(w, 0)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 11)
	ui.add_child(v)
	return v
func _edit(p: Control, s: String, ph: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = s
	e.placeholder_text = ph
	e.custom_minimum_size = Vector2(0, 54)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.add_theme_font_size_override("font_size", 24)
	p.add_child(e)
	return e
func menu(msg := "") -> void:
	var v := _page()
	_lbl(v, "沉灯号", 58, AMB)
	_lbl(v, "三人深海远航", 22, SEAC)
	status = _lbl(v, msg, 19, Color("ff8a78"))
	var cf := ConfigFile.new()
	cf.load("user://me.cfg")
	var nm := _edit(v, my_name, "你的名字")
	nm.max_length = 8
	var ip := _edit(v, cf.get_value("me", "ip", ""), "房主的蒲公英 IP，例如 172.16.0.5")
	var save := func():
		my_name = nm.text.strip_edges() if nm.text.strip_edges() != "" else "船员"
		cf.set_value("me", "name", my_name)
		cf.set_value("me", "ip", ip.text.strip_edges())
		cf.save("user://me.cfg")
	_btn(v, "当房主", func(): save.call(); slots())
	_btn(v, "加入房间", func(): save.call(); join(ip.text.strip_edges()))
	_btn(v, "怎么玩", help)
func help() -> void:
	var v := _page(900)
	_lbl(v, "怎么玩", 30, AMB)
	_lbl(v, HELP, 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn(v, "返回", func(): menu())
func save_path(i: int) -> String: return "user://save_%d.sav" % i
func load_slot(i: int) -> Dictionary:
	for p in [save_path(i), save_path(i) + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var f := FileAccess.open(p, FileAccess.READ)
		var d = f.get_var() if f else null
		if d is Dictionary and d.get("v", 0) == 2: return d
	return {}
func slots() -> void:
	var v := _page(820)
	_lbl(v, "选择航程", 34, AMB)
	status = _lbl(v, "自由航行会自动存档，完成主线后可以一直玩下去", 18, SEAC)
	for i in [1, 2, 3]:
		var d := load_slot(i)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		v.add_child(h)
		var s := "航程 %d    新建" % i
		if not d.is_empty(): s = "航程 %d    %s · 船队 %d 级 · %d 灯币 · %d 分钟" % [i, "第 %d 章" % (d.main + 1) if d.main < D.MAIN.size() else "主线完成", D.level(d.xp), d.coins, int(d.time / 60)]
		_btn(h, s, func(): _voy(i, false, d)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not d.is_empty():
			var b := _btn(h, "删除", func(): pass)
			b.custom_minimum_size.x = 130
			b.pressed.connect(func():
				if b.text == "删除": b.text = "确定删除"
				else:
					DirAccess.remove_absolute(save_path(i))
					DirAccess.remove_absolute(save_path(i) + ".bak")
					slots())
	_btn(v, "快速行动    点亮前 3 座信标后回港，不存档", func(): _voy(-1, true, {}))
	_btn(v, "返回", func(): menu())
func _voy(i: int, q: bool, d: Dictionary) -> void:
	voyage = {"slot": i, "quick": q, "data": d}
	host()
func my_ips() -> String:
	var a := []
	for s in IP.get_local_addresses():
		if s.count(".") == 3 and not s.begins_with("127.") and not s.begins_with("169.254."): a.append(s)
	return "\n".join(a) if a.size() > 0 else "没读到，请在蒲公英 App 里查看本机 IP"
func lobby() -> void:
	var v := _page()
	_lbl(v, "准备下潜", 36, AMB)
	if multiplayer.is_server():
		_lbl(v, "把你的蒲公英 IP 发给朋友（以蒲公英 App 显示的为准）：\n" + my_ips(), 20, SEAC)
	lobby_lbl = _lbl(v, "", 24)
	if multiplayer.is_server(): _btn(v, "开始游戏", start)
	else: _lbl(v, "等待房主开始……", 20)
	_btn(v, "退出房间", func(): quit_to_menu(""))
	_show_roster()
func _show_roster() -> void:
	if is_instance_valid(lobby_lbl):
		var s := "船员 %d / 3\n" % roster.size()
		for k in roster: s += "%d号  %s\n" % [k + 1, roster[k][1]]
		lobby_lbl.text = s

# ---------- 存档 ----------
func save_game() -> void:
	if not sim or not playing or not multiplayer.is_server() or voyage.slot < 1: return
	save_t = 0.0
	sim.want_save = false
	var p := save_path(voyage.slot)
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if not f: return
	f.store_var(sim.save_data())
	f.close()
	if FileAccess.file_exists(p): DirAccess.rename_absolute(p, p + ".bak")
	DirAccess.rename_absolute(p + ".tmp", p)

# ---------- 联机 ----------
func host() -> bool:
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT + PORT_OFF, 2) != OK:
		if is_instance_valid(status): status.text = "开房失败：端口 %d 被占用，重启游戏再试" % PORT
		return false
	multiplayer.multiplayer_peer = p
	my_slot = 0
	roster = {0: [1, my_name, my_uid]}
	lobby()
	return true
func join(ip: String) -> void:
	if not ip.is_valid_ip_address():
		status.text = "请填写正确的房主 IP"
		return
	var p := ENetMultiplayerPeer.new()
	if p.create_client(ip, PORT) != OK:
		status.text = "网络初始化失败"
		return
	multiplayer.multiplayer_peer = p
	status.text = "正在连接 " + ip + " ……"
var back_t := -9.0
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST: save_game()
	if what != NOTIFICATION_WM_GO_BACK_REQUEST: return
	if not playing:
		if roster.is_empty(): get_tree().quit()
		else: quit_to_menu("")
	elif win.visible: win.close()
	elif Time.get_ticks_msec() / 1000.0 - back_t < 2.5: quit_to_menu("")
	else:
		back_t = Time.get_ticks_msec() / 1000.0
		hud.say("再按一次返回键退出本局")
func quit_to_menu(msg: String) -> void:
	save_game()
	_stop()
	if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	roster = {}
	menu(msg)
func slot_of(peer: int) -> int:
	if peer == 0: peer = 1
	for k in roster:
		if roster[k][0] == peer: return k
	return -1
func _left(peer: int) -> void:
	if not multiplayer.is_server(): return
	var s := slot_of(peer)
	if s < 0: return
	var nm: String = roster[s][1]
	roster.erase(s)
	if sim: sim.drop_crew(s)
	s_roster.rpc(roster)
	if playing: s_events.rpc([["msg", nm + " 掉线了，可以重新加入"]])
@rpc("any_peer", "call_remote", "reliable")
func c_join(proto: int, nm: String, uid: String) -> void:
	if not multiplayer.is_server(): return
	var id := multiplayer.get_remote_sender_id()
	if proto != PROTO:
		s_full.rpc_id(id, "游戏版本不一样，请装同一个安装包")
		return
	uid = uid.left(40)
	for k in roster:
		if roster[k][2] == uid: uid += "_" + str(k) # 同一份数据克隆出的手机也能分开存
	for k in 3:
		if not roster.has(k):
			roster[k] = [id, nm.left(8), uid]
			s_welcome.rpc_id(id, k)
			s_roster.rpc(roster)
			if playing:
				sim.add_crew(k, uid, nm.left(8))
				s_start.rpc_id(id, sim.save_data(), sim.quick)
				s_events.rpc([["msg", nm.left(8) + " 上船了"]])
			return
	s_full.rpc_id(id, "房间满了")
@rpc("authority", "call_remote", "reliable")
func s_full(why: String) -> void: quit_to_menu.call_deferred(why)
@rpc("authority", "call_remote", "reliable")
func s_welcome(k: int) -> void:
	my_slot = k
	lobby()
@rpc("authority", "call_local", "reliable")
func s_roster(r: Dictionary) -> void:
	roster = r
	_show_roster()
func start() -> void:
	# 先在房主这里建好世界，再把完整状态发给大家
	var tmp := Sim.new()
	var d: Dictionary = voyage.data
	tmp.setup(d.get("seed", randi() % 1000000), d, voyage.quick)
	tmp.P.slots = {}
	for k in roster: tmp.add_crew(k, roster[k][2], roster[k][1])
	s_start.rpc(tmp.save_data(), voyage.quick)
@rpc("authority", "call_local", "reliable")
func s_start(data: Dictionary, q: bool) -> void:
	_stop()
	_clear()
	sim = Sim.new()
	sim.setup(data.seed, data.duplicate(true), q)
	if multiplayer.is_server():
		for k in roster: sim.add_crew(k, roster[k][2], roster[k][1])
		sim.dirty.clear()
	ship = Ship.new()
	add_child(ship)
	sea = Sea.new()
	add_child(sea)
	sea.build(sim.w)
	body = CharacterBody3D.new()
	var c := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.3
	cs.height = 1.7
	c.shape = cs
	c.position.y = 0.86
	body.add_child(c)
	add_child(body)
	body.position = Vector3(-0.8 + my_slot * 0.8, 0.05, 0.5)
	yaw = 0.0
	pitch = 0.0
	out = false
	station = 9
	son.clear()
	slow_t = 0.0
	hud.ink = 0.0
	sp = sim.pos
	sy = sim.yaw
	sea.prewarm(sp)
	got_snap = multiplayer.is_server()
	hud.reset()
	hud.ban = ["", "", 0.0]
	win.map_tex = null
	hudl.visible = true
	playing = true
	_hall_sign()
	if q: hud.banner("快速行动", "点亮一、二、三号信标，再回到归灯港停靠")
	else:
		var md := Q.main_def(sim)
		if md.is_empty(): hud.banner("自由航行", "主线已完成，海域一直开放")
		else: hud.banner(md.ti, md.de)
func _stop() -> void:
	playing = false
	hudl.visible = false
	win.close()
	for n in [ship, sea, body]:
		if is_instance_valid(n): n.free()
	avatars.clear()
	sim = null
	dlamp.visible = false
	for p in [sfx.hum, sfx.leak, sfx.alarm]: p.stop()

func do(k: String, a = 0) -> void: c_act.rpc_id(1, k, a)
@rpc("any_peer", "call_local", "unreliable_ordered")
func c_move(p: Vector3, y: float, pt: float, o: bool) -> void:
	if not sim or not multiplayer.is_server(): return
	var s := slot_of(multiplayer.get_remote_sender_id())
	if s < 0 or not sim.crew.has(s): return
	var c: Dictionary = sim.crew[s]
	c.yaw = y
	c.pitch = pt
	if c.out == o and c.dead <= 0.0 and not (Sim.in_hall(p) and sim.docked < 0): c.p = p
@rpc("any_peer", "call_local", "unreliable_ordered")
func c_helm(v: Vector3) -> void:
	if not sim or not multiplayer.is_server(): return
	var s := slot_of(multiplayer.get_remote_sender_id())
	if s >= 0 and sim.crew.has(s) and sim.crew[s].st == 0:
		if v.y < -0.3: sim.cruise = false # 往后拉就取消巡航
		sim.ctrl = v.clamp(-Vector3.ONE, Vector3.ONE)
		if sim.cruise and absf(v.y) < 0.3: sim.ctrl.y = 1.0
@rpc("any_peer", "call_local", "reliable")
func c_act(k: String, a) -> void:
	if sim and multiplayer.is_server(): sim.act(slot_of(multiplayer.get_remote_sender_id()), k, a)
@rpc("any_peer", "call_local", "reliable")
func c_fire(a: Vector3, b: Vector3, ids: Array) -> void:
	if sim and multiplayer.is_server(): sim.fire(slot_of(multiplayer.get_remote_sender_id()), a, b, ids)
@rpc("authority", "call_remote", "unreliable_ordered")
func s_snap(a: PackedFloat32Array) -> void:
	if not sim: return
	sim.unpack(a)
	if not got_snap or sp.distance_to(sim.pos) > 40.0:
		got_snap = true
		sp = sim.pos
		sy = sim.yaw
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func s_mobs(a: PackedFloat32Array) -> void:
	if sim: sim.unpack_mobs(a)
@rpc("authority", "call_local", "reliable")
func s_state(d: Dictionary) -> void:
	if not sim: return
	if not multiplayer.is_server():
		for k in d: sim.P[k] = d[k]
	sim.ver += 1
@rpc("authority", "call_local", "reliable")
func s_events(es: Array) -> void:
	if not sim: return
	for e in es: _event(e[0], e[1])

func _event(n: String, a) -> void:
	match n:
		"msg": hud.say(a)
		"say":
			if a[0] == my_slot: hud.say(a[1])
		"hit":
			sfx.play("hit", 0 if not out else -8)
			shake = clampf(a[1] / 16.0, 0.3, 1.2)
			if not out: hud.flash = 0.35
			hud.say(Sim.ROOM_NAME[int(a[0])] + "受损！", true)
		"door": sfx.play("door")
		"click": sfx.play("click")
		"craft": sfx.play("craft")
		"coin": sfx.play("coin")
		"node":
			sim.P.nodes[a[0]] = a[1]
			if sea.nds.has(a[0]) and sim.gone(a[0]) and sim.w.nodes[a[0]].k != "gen":
				sea.burst(sea.nds[a[0]].position, SEAC, 8, 3)
				sea.nds[a[0]].queue_free()
				sea.nds.erase(a[0])
		"loot":
			if a[0] == my_slot and a[2] > 0:
				sfx.play("craft")
				hud.say("获得 %s ×%d" % [D.IT[a[1]].n, a[2]])
		"hatch", "respawn":
			sfx.play("door")
			if a[0] == my_slot:
				var was := out
				out = n == "hatch" and a[1]
				station = 9
				win.close()
				if out:
					wpos = a[2]
					wvel = Vector3.ZERO
					yaw += sy
				else:
					body.position = a[2] if n == "hatch" else a[1]
					body.velocity = Vector3.ZERO
					yaw = 0.0 if Sim.in_hall(body.position) else PI / 2
					if was: pitch = 0.0
		"lit":
			sfx.play("lit")
			hud.banner(sim.w.poi[sim.w.kinds.beacon[a]].n + "已点亮", "这里成为安全区，潜水员靠近可以补氧")
		"shot":
			if a[0] != my_slot:
				if a[3] == 2:
					var inv := sea.transform.affine_inverse()
					sea.beam(inv * a[1], inv * a[2], false)
				else: sea.beam(a[1], a[2], a[3] == 1)
				sfx.play("shot", -9)
		"kill":
			sfx.play("kill")
			var p: Vector3 = sea.transform.affine_inverse() * a[1] if a[2] else a[1]
			var big: bool = a[0] in D.BOSSES
			sea.burst(p, Color("ffb0a0"), 60 if big else 22, 10 if big else 6)
		"boom":
			sfx.play("boom", clampf(-sp.distance_to(a) * 0.1, -18, 0))
			sea.burst(a, Color("ffb347"), 40, 12)
			if sp.distance_to(a) < 20: shake = 0.8
		"spit":
			sea.glob(a[0], a[1], a[2], a[3] == D.DART)
			sfx.play("spit", -6)
		"roar": sfx.play("roar", -4)
		"pulse":
			sfx.play("boom", -2, 0.5)
			sea.burst(a, Color("c08aff"), 60, 20)
			hud.say("渊钟放出脉冲，供电骤降", true)
		"latch":
			sfx.play("roar", -8, 1.8)
			hud.say({D.VEIL: "丝帆吸在船顶偷电，用灯炮打掉它", D.EEL: "缠舵鳗缠住了螺旋桨，航速大减", D.CRAWL: "撬壳蟹正在撬船壳！", D.TICK: "附壳虱爬上船壳，正在啃出破口", D.SQUID: "拽渊乌贼抱住了船，正往深处拖！开炮或放电", D.LEECH: "钻舱蛭贴上船壳，正在找破口"}.get(a, "有东西附在船上"), true)
		"flood":
			hud.say(Sim.ROOM_NAME[a[0]] + ["", "开始积水", "水位过半，关门或堵漏！", "快淹满了！"][a[1]], a[1] > 1)
			sfx.play("spit", -4, 0.5)
		"ping":
			son.ping(sim, t)
			sfx.play("ping", -2 if not out else -8)
		"zap":
			sfx.play("spit", 0, 2.0)
			sea.burst(a, Color("8fd8ff"), 40, 14)
			if (wpos if out else sp).distance_to(a) < 24: shake = 0.6
		"ink":
			sea.burst(a, Color("1a1020"), 40, 5)
			# 在船里只是船外灯被墨遮住，不再整屏盖黑
			if out:
				if wpos.distance_to(a) < 22: hud.ink = 4.0
			elif sp.distance_to(a) < 22:
				ship.ink = 5.0
				hud.say("墨汁遮住了船外灯", true)
		"grab":
			if a == my_slot:
				slow_t = 2.2
				hud.say("被墨囊章缠住了，打它才能脱身", true)
		"board":
			sfx.play("roar", 0, 1.4)
			hud.banner(D.MOB[a[1]].n + "钻进了" + Sim.ROOM_NAME[a[0]], "关上舱门困住它，用武器打掉，再去堵漏")
		"big":
			sfx.play("roar", -10, 0.45)
			hud.say("远处传来巨大的动静，被动声呐能听出方向", true)
		"loose": hud.say("乌贼松手了")
		"coil":
			sfx.play("spit", 0, 2.4)
			sfx.play("boom", -8, 1.8)
			ship.arc = 0.9
			shake = 0.4
		"fire":
			sfx.play("boom", -6, 1.4)
			hud.banner(Sim.ROOM_NAME[a] + "起火", "靠近长按灭火，带灭火器更快；关上舱门能闷住火势")
		"oxy": hud.say(Sim.ROOM_NAME[a] + "缺氧！恢复供电或灭火，打开舱门通风", true)
		"drain": sfx.play("fix", -4, 0.5)
		"bite":
			sfx.play("kill", -4, 1.6)
			if a == my_slot: hud.flash = 0.4
		"deep": hud.say("超过耐压深度，快上浮！", true)
		"boss":
			sfx.play("roar", 2, 0.6)
			hud.banner("首领出现：" + D.MOB[a].n, D.MOB[a].tip)
		"salvage":
			sfx.play("coin")
			hud.say("打捞到 %d 份废料" % a if a > 0 else "货舱满了，废料没捞上来")
		"down": hud.say(roster.get(a, [0, "船员"])[1] + " 倒下了，10 秒后在工坊醒来", true)
		"lure":
			sea.flare(a[0], a[1])
			sfx.play("spit", -4, 1.5)
		"scan":
			if a == my_slot: sea.scan_t = 20.0
			sfx.play("ping")
		"found":
			sfx.play("ping", -4)
			var o: Dictionary = sim.w.poi[a]
			hud.banner("发现%s：%s" % [D.POI_KN[o.k], o.n], "%s，危险 %d" % [D.BIO[o.bio].n, o.d])
		"fac":
			sfx.play("level")
			hud.banner(sim.w.poi[a].n + "恢复运转", "灯币 +150，周边地点已标上海图，靠近可补氧")
		"dock":
			sfx.play("door")
			_hall_sign()
			hud.banner(D.st(a).n, "从工坊右舷舱口走进站点大厅")
			if station == 0: station = 9
		"undock":
			sfx.play("door", 0, 0.8)
			hud.say("离港")
		"tow":
			sp = sim.pos
			sy = sim.yaw
			sea.prewarm(sp)
		"mile":
			sfx.play("level")
			hud.banner("长期目标达成：%s %s" % [a[0], ["", "铜", "银", "金"][a[1]]], "灯币 +%d" % a[2])
		"upg":
			sfx.play("level")
			hud.say("%s升到 %d 级" % [D.UP[a[0]].n, a[1]])
		"qdone":
			sfx.play("level", -4)
			hud.say("委托完成：" + a)
		"qpaid":
			sfx.play("coin")
			hud.banner("委托结算：" + a[0], "灯币 +%d，经验 +%d" % [a[1], a[2]])
		"chapter":
			sfx.play("level")
			hud.banner("完成 " + a[0], "灯币 +%d，经验 +%d。新目标见右上角" % [a[1], a[2]])
		"final": hud.banner("所有信标都亮了", "主线完成。海域一直开放：接委托、挑战首领、升满沉灯号")
		"rand":
			sfx.play("ping", 0, 0.7)
			hud.banner(a[0], a[1])
		"quake":
			sfx.play("boom", 2, 0.5)
			shake = 1.2
		"rescue":
			sfx.play("hit")
			sp = sim.pos
			sy = sim.yaw
			sea.prewarm(sp)
			hud.banner("沉灯号被救援队拖回了站点", "损失 %d 灯币和三成材料。先在船坞修好再出发" % a)
		"cont": hud.banner("继续航行", "可以自由探索，快速行动不存档")
		"end": sfx.play("lit" if a == 1 else "hit")
func _hall_sign() -> void:
	if sim.docked < 0: return
	var s := D.st(sim.docked)
	ship.hall_sign.text = s.n
	ship.hall_sign.modulate = s.col
	ship.hall_who.text = s.who + " 欢迎你们"
	ship.hall_mat.emission = s.col
	ship.hall_mat.albedo_color = s.col

# ---------- 主循环 ----------
func me() -> Dictionary: return sim.crew.get(my_slot, {})
func ship_xf() -> Transform3D: return Transform3D(Basis(Vector3.UP, sy), sp)
func cur_item() -> String:
	var f: Dictionary = sim.prof(my_slot)
	return "" if f.is_empty() or me().is_empty() else f.hot[me().sel]

func _physics_process(dt: float) -> void:
	if not playing: return
	if multiplayer.is_server():
		sim.step(dt)
		snap_t += dt
		if snap_t >= 1.0 / 20.0:
			snap_t = 0.0
			s_snap.rpc(sim.pack())
			s_mobs.rpc(sim.pack_mobs())
		flush_t += dt
		if flush_t > 0.12 and not sim.dirty.is_empty():
			flush_t = 0.0
			var d := {}
			for k in sim.dirty: d[k] = sim.P[k]
			sim.dirty.clear()
			s_state.rpc(d)
		if sim.events.size() > 0:
			var es := sim.events
			sim.events = []
			s_events.rpc(es)
		save_t += dt
		if playing and (save_t > 60.0 or (sim.want_save and save_t > 2.0)): save_game()
	if not playing or me().is_empty(): return
	_move(dt)

func _move(dt: float) -> void:
	var c := me()
	var alive: bool = c.dead <= 0.0 and sim.phase == 0
	var st: Vector2 = hud.stick
	var kb := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	if kb != Vector2.ZERO: st = kb.normalized()
	if not alive or win.visible: st = Vector2.ZERO
	var up := float(hud.held.has("up")) - float(hud.held.has("down"))
	var quickk: float = 1.35 if c.stim > 0.0 else 1.0
	if station != 9: pass
	elif out:
		var b := Basis.from_euler(Vector3(pitch, yaw, 0))
		var w := (b * Vector3(st.x, 0, st.y)) * 5.5 * sim.eq(my_slot, "fins", "spd", 1.0) * quickk + Vector3(0, up * 4.0, 0)
		slow_t = maxf(0.0, slow_t - dt)
		if slow_t > 0.0: w *= 0.3 # 被墨囊章缠住
		wvel = wvel.lerp(w if alive else Vector3(0, -0.5, 0), minf(1, dt * 3.0))
		wpos += wvel * dt
		# 怪物有实体：身体互相挡开，不会重叠
		for id in sea.mobs:
			var n: Node3D = sea.mobs[id]
			if n.get_meta("in", false): continue
			var o: Vector3 = wpos - n.position
			var mn := Eco.gap(D.MOB[n.get_meta("ty")].r * n.scale.x) - 0.1
			if o.length() < mn:
				var push := o.normalized() if o.length() > 0.05 else Vector3.UP
				wpos += push * minf(mn - o.length(), dt * 9.0)
				wvel = wvel.slide(push)
		wpos = sim.w.solve(wpos, 0.9)
		# 不穿过船壳
		var x := ship_xf()
		var l := x.affine_inverse() * wpos
		if absf(l.z) < 12.5:
			var q := Vector2(l.x, l.y - 1.5)
			if q.length() < 4.0:
				q = q.normalized() * 4.0 if q.length() > 0.01 else Vector2(4, 0)
				wpos = x * Vector3(q.x, q.y + 1.5, l.z)
	else:
		var hall := Sim.in_hall(body.position)
		var wl: float = 0.0 if hall else sim.water[Sim.room_of(body.position.z)]
		var sp_ := (3.6 if not hall else 4.6) - clampf(wl, 0, 1.6) * 1.1
		var w := Basis(Vector3.UP, yaw) * Vector3(st.x, 0, st.y) * sp_ * quickk
		body.velocity.x = w.x
		body.velocity.z = w.z
		if wl > 1.4: body.velocity.y = clampf((minf(wl - 1.35, 1.2) - body.position.y) * 2.0, -1.5, 1.5)
		else: body.velocity.y -= 12.0 * dt
		body.move_and_slide()
		if body.position.y < -1 or (body.position.y > 5 and body.position.y < 498): body.position = Vector3(0, 0.1, 1.5)
	send_t += dt
	if send_t >= 0.05:
		send_t = 0.0
		var gn := station in [1, 2]
		c_move.rpc_id(1, wpos if out else body.position, syaw if gn else yaw, spitch if gn else pitch, out)
		if station == 0:
			c_helm.rpc_id(1, Vector3(st.x, -st.y, up))
	hold_t += dt
	if hold_t >= 0.1 and alive:
		hold_t = 0.0
		if hud.held.has("fix") and not hold.is_empty():
			do(hold.k, hold.a)
			sfx.play("fix", -6)

func _process(dt: float) -> void:
	if not playing: return
	if me().is_empty() or not got_snap: return
	t += dt
	hud.locked = win.visible
	var c := me()
	var k := 1.0 if multiplayer.is_server() else 1.0 - exp(-dt * 11.0)
	sp = sp.lerp(sim.pos, k)
	sy = lerp_angle(sy, sim.yaw, k)
	sea.transform = ship_xf().affine_inverse()
	ship.apply(sim, dt, t)
	son.step()
	sea.apply(sim, dt, wpos if out else sp)
	if c.dead > 0.0:
		station = 9
		if win.visible: win.close()
	seat_t -= dt
	if station != 9 and seat_t <= 0.0 and c.st != station: station = c.st # 两人同时抢一个岗位时，以房主为准
	_look(dt)
	_crew(dt)
	_near()
	_buttons()
	_info(dt)
	_fire(dt)
	var lk := 0.0
	for l in sim.leaks: lk += l
	var hall: bool = not out and Sim.in_hall(body.position)
	sfx.loop(sfx.hum, true, -26 if hall else (-14 if not out else -24), 0.7 + sim.ratio * 0.3 + absf(sim.speed) * 0.04)
	sfx.loop(sfx.leak, lk > 0.0 and not out and not hall, -20 + minf(lk * 5, 12))
	sfx.loop(sfx.alarm, sim.phase == 0 and not hall and (sim.hull < 30 or sim.temp > 98 or sim.burn.max() > 0.0 or sim.water.max() > 1.5), -12)
	if c.dead > 0.0: hud.tint = Color(0, 0, 0, 0.75)
	elif not out and not hall and sim.water[Sim.room_of(body.position.z)] > body.position.y + 1.6 and station == 9: hud.tint = Color(0.05, 0.3, 0.4, 0.45)
	elif c.psn > 0.0: hud.tint = Color(0.3, 0.6, 0.1, 0.16)
	else: hud.tint = Color(0, 0, 0, 0)

func _look(dt: float) -> void:
	var l: Vector2 = hud.look * SENS
	hud.look = Vector2.ZERO
	if win.visible: l = Vector2.ZERO
	shake = maxf(0.0, shake - dt * 1.4)
	for i in 2: ship.hazes[i].visible = station == i + 1 and ship.ink <= 0.0
	var sh := Vector3(sin(t * 61), sin(t * 47), 0) * shake * 0.025
	if station != 9:
		syaw = syaw - l.x
		spitch = clampf(spitch - l.y, -0.6 if station != 2 else -1.35, 1.3)
		if station == 0:
			syaw = clampf(syaw, -1.4, 1.4)
			spitch = clampf(spitch, -0.7, 0.7)
			cam.transform = Transform3D(Basis.from_euler(Vector3(spitch, syaw, 0) + sh), Vector3(0, 1.75, -10.0))
		elif station == 2:
			spitch = clampf(spitch, -1.35, 0.35)
			ship.gun2.rotation = Vector3(spitch, syaw, 0)
			cam.transform = Transform3D(Basis.from_euler(Vector3(spitch, syaw, 0) + sh), Ship.BELLY + Vector3(0, -0.75, 0))
		else:
			ship.gun.rotation = Vector3(spitch, syaw, 0)
			cam.transform = Transform3D(Basis.from_euler(Vector3(spitch, syaw, 0) + sh), Ship.TURRET + Vector3(0, 0.9, 0))
	else:
		yaw -= l.x
		pitch = clampf(pitch - l.y, -1.45, 1.45)
		var bs := Basis.from_euler(Vector3(pitch, yaw, 0) + sh)
		if out: cam.transform = sea.transform * Transform3D(bs, wpos)
		else: cam.transform = Transform3D(bs, body.position + Vector3(0, 1.6, 0))
	var hall: bool = not out and Sim.in_hall(body.position)
	dlamp.visible = (out and me().get("torch", true)) or (not out and sim.ratio < 0.3 and not hall)
	var lp: float = sim.eq(my_slot, "helm", "lamp", 1.0)
	dlamp.spot_range = 42.0 * lp
	dlamp.light_energy = 12.0 * lp
	# 手持物
	var id := cur_item()
	hand.visible = station == 9 and id != "" and sim.has(my_slot, id) > 0 and me().dead <= 0.0
	if hand.visible: hand.material_override = K.mat(win.col_of(id).darkened(0.35), 0.4, 0.5, 0.15)
	hand.position.z = -0.55 + clampf(fire_t, 0, 0.15) * 0.6
	# 海水全黑，生态区只影响浑浊程度（灯能照多远）
	fog_t -= dt
	var eye: Vector3 = wpos if out else sp
	if fog_t <= 0.0:
		fog_t = 0.5
		var b: Dictionary = D.BIO[sim.w.biome(eye.x, eye.z)]
		fog_d = b.fd
	var base := 0.0 if hall else (0.021 if (out or station != 9) else 0.016)
	env.fog_density = lerpf(env.fog_density, base * fog_d, minf(1.0, dt * 3.0))
	for q in fill: q.light_energy = lerpf(q.light_energy, 0.0 if out else (1.1 if hall else 0.15 + 0.4 * sim.ratio), minf(1.0, dt * 4.0))

func _crew(dt: float) -> void:
	for s in avatars.keys():
		if not sim.crew.has(s) or s == my_slot:
			avatars[s].queue_free()
			avatars.erase(s)
	for s in sim.crew:
		if s == my_slot: continue
		var c: Dictionary = sim.crew[s]
		if not avatars.has(s):
			var cw := Ship.crewman(self, COLS[s], 3)
			var a: Node3D = cw[0]
			var lb := Label3D.new()
			lb.text = roster.get(s, [0, "船员"])[1]
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lb.font_size = 40
			lb.pixel_size = 0.004
			lb.position.y = 2.1
			lb.modulate = COLS[s]
			a.add_child(lb)
			var hd := K.box(a, Vector3(0.08, 0.1, 0.6), Vector3(0.36, 0.8, -0.45), K.mat(Color.WHITE), Vector3.ZERO, 3)
			var fl := K.spot(a, Vector3(0, 1.6, -0.35), Vector3.ZERO, Color("ffe6b8"), 7, 36, 30, 3)
			K.cone(fl, Vector3.ZERO, Vector3.ZERO, 22.0, 9.0)
			a.set_meta("torch", fl)
			a.set_meta("parts", cw[1])
			a.set_meta("held", hd)
			a.set_meta("p", c.p)
			a.set_meta("o", c.out)
			K.relayer(cw[0], 2 if c.out else 1)
			avatars[s] = a
		var n: Node3D = avatars[s]
		var p: Vector3 = n.get_meta("p")
		var tgt: Vector3 = c.p
		if c.st == 0: tgt = Vector3(0, 0, -9.4)
		elif c.st == 1: tgt = Vector3(-0.75, 0.3, -4.3)
		elif c.st == 2: tgt = Vector3(1.35, -0.4, -2.3)
		var sw: bool = n.get_meta("o") != c.out or p.distance_to(tgt) > 15.0
		p = tgt if sw else p.lerp(tgt, 1.0 - exp(-dt * 12.0))
		var v: float = 0.0 if sw else (p - Vector3(n.get_meta("p"))).length() / maxf(dt, 0.001)
		n.set_meta("p", p)
		if n.get_meta("o") != c.out: K.relayer(n, 2 if c.out else 1)
		n.set_meta("o", c.out)
		var f: Dictionary = sim.prof(s)
		var hd: MeshInstance3D = n.get_meta("held")
		var id: String = "" if f.is_empty() else f.hot[c.sel]
		hd.visible = id != "" and c.st == 9
		if hd.visible: hd.material_override = K.mat(win.col_of(id).darkened(0.35), 0.4, 0.5, 0.15)
		var local := Transform3D(Basis.from_euler(Vector3((c.pitch - 0.5) if c.out else (1.4 if c.dead > 0 else 0.0), c.yaw if c.st == 9 else 0.0, 0)), p - (Vector3(0, 1.4, 0) if c.out else Vector3.ZERO))
		n.transform = sea.transform * local if c.out else local
		n.get_meta("torch").visible = c.out and c.torch and c.dead <= 0.0
		if c.st == 1: ship.gun.rotation = Vector3(c.pitch, c.yaw, 0)
		elif c.st == 2: ship.gun2.rotation = Vector3(c.pitch, c.yaw, 0)
		var ps: Array = n.get_meta("parts")
		var sg := sin(t * 9.0) * clampf(v / 3.0, 0, 1) * 0.6
		ps[0].rotation.x = sg
		ps[2].rotation.x = -sg
		ps[1].rotation.x = 0.35 - sg + (0.9 + sin(t * 20) * 0.2 if c.act > 0 else 0.0)
		ps[3].rotation.x = 0.35 + sg + (0.9 if c.act > 0 else 0.0)

# ---------- 交互点 ----------
func _t(n: String, d: String, b: String, ic: String, p: Vector3, k: String, a, hd: bool, dist: float, reach: float, col := AMB, pr := 0.0) -> void:
	targets.append({"n": n, "d": d, "b": b, "ic": ic, "p": p, "k": k, "a": a, "hold": hd, "dist": dist, "reach": reach, "col": col, "pr": pr, "face": true})
func _near() -> void:
	targets = []
	tap = {}
	hold = {}
	if station != 9 or me().dead > 0.0 or sim.phase != 0 or win.visible: return
	var pg: float = me().prog
	if out:
		var o: Transform3D = sea.transform
		var hp := ship_xf() * Sim.HATCH
		_t("沉灯号舱口", "回船，材料自动入库", "进舱", "hatch", o * hp, "hatch", 0, false, hp.distance_to(wpos), 6.0, SEAC)
		for b in 7:
			if sim.lit[b] >= 1.0: continue
			var p: Vector3 = sim.beacon(b) + Vector3(0, 4, 0)
			if p.distance_to(wpos) < 60: _t(sim.w.poi[sim.w.kinds.beacon[b]].n, "长按点亮，照亮周围并形成安全区", "点亮", "lamp", o * p, "light", b, true, p.distance_to(wpos), 8.5, AMB, sim.lit[b])
		var rg := 26.0
		if sea.scan_t > 0.0: rg = 90.0
		elif sim.eq(my_slot, "helm", "scan", 0.0) > 0.0: rg = 45.0
		for i in sim.w.nodes_near(wpos, rg):
			var n: Dictionary = sim.w.nodes[i]
			if sim.gone(i) or n.k == "salv": continue
			var p: Vector3 = sim.w.np(i)
			var ds := p.distance_to(wpos)
			var q := p + Vector3(0, 0.8, 0)
			match n.k:
				"ore": _t(D.IT[n.it].n + "矿" if n.it == "lumen" or n.it == "obsid" else ("废料堆" if n.it == "scrap" else D.IT[n.it].n), "长按采集 %d 份" % n.n + ("，需要等离子钻" if n.it == "obsid" else ""), "采集", "ore", o * q, "node", i, true, ds, 5.0, win.col_of(n.it), pg)
				"relic": _t("古灯残件", "稀有材料，可高价出售或用于顶级升级", "拾取", "lamp", o * q, "node", i, true, ds, 5.0, AMB, pg)
				"plant": _t("海笔囊", "长按收集生物胶", "采集", "plant", o * q, "node", i, true, ds, 5.0, Color("9dffb0"), pg)
				"crate": _t("货箱", "长按撬开，里面有灯币和物资", "撬开", "crate", o * q, "node", i, true, ds, 5.0, AMB, pg)
				"gen": _t(sim.w.poi[n.poi].n + " 发电机", "修好后恢复设施。声音会引来怪物", "维修", "wrench", o * q, "node", i, true, ds, 5.5, SEAC, pg)
		for q in sim.P.quests:
			if q.st == 0 and q.has("node") and q.p.distance_to(wpos) < 60: _t(q.lab, "委托目标：" + q.ti, "长按", q.ic, o * q.p, "qnode", q.id, true, q.p.distance_to(wpos), 6.0, Color("ff9ad0"), pg)
	else:
		var p := body.position + Vector3(0, 0.9, 0)
		var hall := Sim.in_hall(body.position)
		var fwd := -Basis(Vector3.UP, yaw).z
		var room := Sim.room_of(p.z)
		for s in (ship.hall if hall else ship.spots):
			var d: Vector3 = s.p - p
			d.y = 0
			var nm: String = s.n
			var ds: String = s.d
			var bt: String = s.b
			if s.k == "door":
				bt = "关门" if sim.doors[s.a] else "开门"
				if d.length() > 4.0: continue
			elif not hall and Sim.room_of(s.p.z) != room and d.length() > 3.0: continue
			if s.k == "pump": bt = "关水泵" if sim.pump else "开水泵"
			if s.k == "hatch" and sim.docked >= 0:
				bt = "进站"
				nm = "通往" + D.st(sim.docked).n
			# 朝向的那个优先
			_t(nm, ds, bt, s.ic, s.p, s.k, s.a, false, maxf(0.05, d.length() - d.normalized().dot(fwd) * 0.5), 1.7 if not hall else 2.3)
			targets[-1].face = d.length() < 0.5 or d.normalized().dot(fwd) > 0.6 # 必须面朝它，避免误开
		if not hall:
			for i in Sim.LEAKS:
				if sim.leaks[i] <= 0.0: continue
				var q := Sim.leak_pos(i)
				if Sim.room_of(q.z) == room or q.distance_to(p) < 3.0: _t("裂缝", "长按堵漏，带焊枪更快", "堵漏", "leak", q, "leak", i, true, q.distance_to(p), 2.4, BAD, 1.0 - sim.leaks[i])
			for i in 4:
				var fp := Sim.fire_pos(i)
				if sim.burn[i] > 0.0 and (Sim.room_of(fp.z) == room or fp.distance_to(p) < 3.2): _t("起火", "长按灭火，带灭火器更快", "灭火", "leak", fp + Vector3(0, 0.6, 0), "douse", i, true, fp.distance_to(p) * 0.6, 2.2, BAD, 1.0 - sim.burn[i])
				if sim.cond[i] < 95.0 and Sim.room_of(Ship.MACH[i].z) == room: _t(Sim.MACH_NAME[i] + "受损", "长按维修，带扳手更快", "维修", "wrench", Ship.MACH[i] + Vector3(0, 0.7, 0), "fix", i, true, Ship.MACH[i].distance_to(p) + 0.6, 2.7, BAD, sim.cond[i] / 100.0)
	targets.sort_custom(func(a, b): return a.dist < b.dist)
	for g in targets:
		if g.dist > g.reach or not g.face: continue
		if g.hold and hold.is_empty(): hold = g
		elif not g.hold and tap.is_empty(): tap = g

func _b(id: String, x: float, y: float, r: float, s: String, hot := false, p := 0.0, ic := "") -> void:
	var b := {"id": id, "c": Vector2(hud.size.x - x, hud.size.y - y), "r": r, "t": s, "hot": hot, "p": p}
	if ic != "": b.ic = ic
	hud.btns.append(b)
func _buttons() -> void:
	hud.btns = []
	if win.visible: return
	var W: float = hud.size.x
	var H: float = hud.size.y
	if sim.phase != 0:
		if multiplayer.is_server():
			_b("again", W / 2 + 80, 190, 56, "再来\n一局", true)
			if sim.phase == 1: _b("cont", W / 2 - 80, 190, 56, "继续\n航行", true)
		return
	var i := 0
	for q in [["w_bag", "bag", "背包"], ["w_map", "map", "海图"], ["w_log", "quest", "任务"], ["w_menu", "gear", "菜单"]]:
		_b(q[0], W - 74 - i * 64, H - 200, 27, q[2], false, 0.0, q[1])
		i += 1
	if me().dead > 0.0: return
	if station == 0:
		_b("lights", 215, 90, 42, "关灯" if sim.lights else "开灯", sim.lights)
		_b("leave", 325, 80, 38, "离开")
		if sim.docked >= 0: _b("undock", 95, 190, 60, "离港", true)
		else:
			_b("up", 95, 250, 52, "上浮")
			_b("down", 95, 125, 52, "下潜")
			_b("cruise", 215, 190, 42, "巡航中" if sim.cruise else "巡航", sim.cruise)
			_b("son", 325, 285, 42, "主动\n声呐" if sim.sonar == 1 else "被动\n声呐", sim.sonar == 1)
			_coil_btn(435, 185)
			if sim.near_dock() >= 0: _b("dock", 325, 185, 50, "停靠", true)
		return
	if station in [1, 2]:
		_b("fire", 130, 160, 74, "开火\n%d" % int(sim.ammo), sim.ammo > 0)
		_b("leave", 290, 80, 42, "离开")
		_coil_btn(290, 190)
		_b("tlight", 130, 290, 42, "关\n炮台灯" if sim.tlit[station - 1] else "开\n炮台灯", sim.tlit[station - 1])
		_b("swap", 290, 300, 46, "切到\n下炮台" if station == 1 else "切到\n上炮台", true)
		return
	var id := cur_item()
	var gun: bool = id != "" and D.IT[id].c == "gun" and sim.has(my_slot, id) > 0
	var usable: bool = id != "" and (D.IT[id].c in ["use", "ship"] or id == "scanner") and sim.has(my_slot, id) > 0
	var ft := "开火"
	if gun and D.IT[id].has("am"): ft = "开火\n%d" % sim.has(my_slot, D.IT[id].am)
	if out:
		if gun: _b("fire", 105, 130, 60, ft, true)
		elif usable: _b("use", 105, 130, 60, "使用\n" + D.IT[id].n, true)
		_b("up", 235, 185, 44, "上浮")
		_b("down", 235, 80, 44, "下潜")
		_b("torch", 235, 285, 40, "关手电" if me().torch else "开手电", me().torch)
		if not tap.is_empty(): _b("use_spot", 105, 270, 52, tap.b, true)
	else:
		if not tap.is_empty(): _b("use_spot", 110, 140, 62, tap.b, true)
		if gun and not Sim.in_hall(body.position): _b("fire", 110, 285, 50, ft)
		elif usable: _b("use", 110, 285, 50, "使用\n" + D.IT[id].n)
	if not hold.is_empty(): _b("fix", 350 if out else 260, 130 if out else 110, 56, hold.b + "\n长按", true, hold.pr)

func _coil_btn(x: float, y: float) -> void:
	_b("coil", x, y, 42, "放电\n%s" % ("%d秒" % ceili(sim.coil) if sim.coil > 0.0 else "线圈"), sim.coil <= 0.0 and sim.batt >= Sim.COIL_E, 1.0 - sim.coil / 12.0 if sim.coil > 0.0 else 0.0)

func _press(id: String) -> void:
	if not playing: return
	if id.begins_with("sel"):
		do("sel", int(id.substr(3)))
		return
	if id.begins_with("w_"):
		win.open(id.substr(2))
		return
	match id:
		"again": start()
		"cont": do("cont")
		"leave":
			station = 9
			do("leave")
		"lights": do("lights")
		"cruise": do("cruise")
		"coil": do("coil")
		"tlight": do("tlight")
		"swap": if station in [1, 2]: _sit(3 - station) # 保持原来的朝向
		"son": do("sonar", 1 - sim.sonar)
		"torch": do("torch")
		"dock": do("dock")
		"undock": do("undock")
		"use": do("use", cur_item())
		"use_spot":
			if tap.is_empty(): return
			match tap.k:
				"seat":
					if _sit(tap.a): syaw = 0.0
				"win": win.open(tap.a)
				_: do(tap.k, tap.a)

func _sit(k: int) -> bool:
	for o in sim.crew:
		if o != my_slot and sim.crew[o].st == k:
			hud.say("这个岗位有人了")
			return false
	station = k
	seat_t = 2.0
	spitch = 0.0
	do("seat", k)
	return true

func _fire(dt: float) -> void:
	fire_t -= dt
	if not hud.held.has("fire") or fire_t > 0.0 or win.visible: return
	var tur := station in [1, 2]
	var id := cur_item()
	if not tur and (station != 9 or id == "" or D.IT[id].c != "gun" or sim.has(my_slot, id) < 1): return
	var g: Dictionary = {"cd": 0.16, "rg": 110.0} if tur else D.IT[id]
	if tur and sim.ammo < 1.0:
		fire_t = 0.6
		hud.say("没弹药了：做或买弹药箱，再到装弹口装弹")
		return
	if g.has("am") and sim.has(my_slot, g.am) < 1:
		fire_t = 0.8
		hud.say("没有%s了，去工作台做或到站点买" % D.IT[g.am].n)
		return
	fire_t = g.cd
	var inside := not tur and not out
	var inv: Transform3D = sea.transform.affine_inverse()
	var a: Vector3 = cam.position
	var d0: Vector3 = -cam.basis.z
	var muz: Vector3 = cam.transform * (Vector3(0.35, -0.7 if station == 1 else 0.6, -1.5) if tur else Vector3(0.26, -0.2, -0.8))
	var ids := []
	var end: Vector3 = a + d0 * g.rg
	for p in g.get("pel", 1):
		var d := d0
		if p > 0: d = (d0 + cam.basis.x * randf_range(-0.09, 0.09) + cam.basis.y * randf_range(-0.09, 0.09)).normalized()
		var best: float = g.rg if not inside else minf(g.rg, 9.0)
		if not inside:
			var s := 3.0
			while s < best:
				var q: Vector3 = inv * (a + d * s)
				if sim.w.h(q.x, q.z) > q.y or (q.y > sim.w.lid(q.x, q.z).x and q.y < sim.w.lid(q.x, q.z).y):
					best = s
					break
				s += 3.0
		var hit := -1
		for m in sea.mobs:
			var n: Node3D = sea.mobs[m]
			if n.get_meta("in", false) != inside: continue
			var o: Vector3 = n.global_position - a
			var al := o.dot(d)
			var mr: float = D.MOB[n.get_meta("ty")].r * n.scale.x
			var close: bool = o.length() < mr + 1.6 and al > -0.3 * mr # 贴脸时放宽判定
			if (al > 0 and al < best + (1.5 if g.rg < 6 else 0.0) and (o - d * al).length() < mr + (0.5 if g.rg > 6 else 1.2) + (0.12 * al if g.has("knock") or g.has("slow") else 0.0)) or close:
				if g.has("prc"): ids.append(m) # 贯穿、范围武器
				else:
					best = clampf(al, 0.5, best)
					hit = m
		if hit >= 0:
			ids.append(hit)
			sea.burst(inv * (a + d * best), Color("ffe08a"), 6, 4)
		if g.rg > 6: sea.beam(inv * muz, inv * (a + d * best), tur)
		if p == 0: end = a + d * best
	sfx.play("shot", -4 if tur else -8, 1.0 if tur else (0.7 if g.has("spl") else 1.5))
	if inside: c_fire.rpc_id(1, muz, end, ids)
	else: c_fire.rpc_id(1, inv * muz, inv * end, ids)

func goals() -> Array: # [位置, 名称, 颜色]
	var a := []
	if sim.quick:
		for b in [0, 1, 2]:
			if sim.lit[b] < 1.0: a.append([sim.beacon(b) + Vector3(0, 4, 0), sim.w.poi[sim.w.kinds.beacon[b]].n, AMB])
		if a.is_empty(): a.append([sim.dock_xf(0).origin, "回归灯港", AMB])
	else:
		var p = Q.main_target(sim)
		if p != null: a.append([p, "主线", AMB])
		for q in sim.P.quests:
			if q.has("p") and q.st == 0: a.append([q.p, q.ti, Color("ff9ad0")])
	if sim.trader_t > 0.0: a.append([sim.trader, "漂流商船", Color("d6b0ff")])
	if sim.P.way != null:
		var w: Vector3 = sim.P.way
		a.append([Vector3(w.x, sim.w.h(w.x, w.z) + 20.0, w.z), "航标", SEAC])
	return a

func _info(dt: float) -> void:
	var c := me()
	var here: Vector3 = wpos if out else sp
	var hall: bool = not out and Sim.in_hall(body.position)
	var gs := goals()
	var marks := []
	if out or station != 9:
		for g in gs: if not out or here.distance_to(g[0]) > 14.0: _mark(marks, g[0], "%s %d 米" % [g[1], int(here.distance_to(g[0]))], g[2], 9)
		for i in sim.w.near_poi(here.x, here.z):
			var o: Dictionary = sim.w.poi[i]
			if sim.P.poi.has(i) and o.k != "beacon" and o.p.distance_to(here) > 45: _mark(marks, o.p + Vector3(0, 18, 0), o.n, Color(D.POI_COL[o.k], 0.8), 6)
	if station in [1, 2] or out:
		for id in sea.mobs:
			var n: Node3D = sea.mobs[id]
			if n.get_meta("in", false) or n.position.distance_to(here) > 90: continue
			var ty: int = n.get_meta("ty")
			if not sim.mobs.has(id): continue
			if sim.mobs[id].get("el", false):
				_mark(marks, n.position, "强化%s %d%%" % [D.MOB[ty].n, int(100.0 * sim.mobs[id].hp / D.MOB[ty].hp / 3.5)], Color("ff9ad0"), 18)
				continue
			var ds := n.position.distance_to(here)
			var lit: bool = me().get("torch", true) if out else (sim.lights or (station in [1, 2] and sim.tlit[station - 1]))
			if ty in D.BIG:
				if ds < 55.0 and lit: _mark(marks, n.position, "%s %d%%" % [D.MOB[ty].n, int(100.0 * sim.mobs[id].hp / D.MOB[ty].hp)], BAD if ty not in D.PASSIVE else Color("8ee07a"), 16)
				continue
			if ty not in D.BOSSES and ds > (20.0 if lit else 6.0): continue # 黑暗里只标出近处的，没灯时要贴脸才知道
			if ty == D.LURE and sim.mobs.has(id) and sim.mobs[id].st == 0: continue
			_mark(marks, n.position, "" if ty not in D.BOSSES else "%s %d%%" % [D.MOB[ty].n, int(100.0 * sim.mobs[id].hp / D.MOB[ty].hp) if sim.mobs.has(id) else 0], BAD if ty not in D.PASSIVE else Color("8ee07a"), 14)
	if out or station != 9:
		for s in avatars:
			if sim.crew.has(s) and sim.crew[s].out: _mark(marks, sim.crew[s].p, roster.get(s, [0, "船员"])[1], COLS[s], 5)
	var icons := []
	for g in targets:
		if g.dist > (60.0 if out else 7.0) or icons.size() > 16: break
		if cam.is_position_behind(g.p): continue
		var on: bool = g == tap or g == hold
		var at := cam.unproject_position(g.p)
		icons.append({"s": at, "ic": g.ic, "col": g.col, "n": g.n, "d": g.d, "near": g.dist < g.reach + 0.6, "lab": g.dist < g.reach * (2.2 if not out else 3.0), "card": on})
	icons.sort_custom(func(x, y): return int(x.card) < int(y.card)) # 卡片画在最上层
	var leak := []
	for r in 4:
		var on := 0
		for k in 6:
			if sim.leaks[r * 6 + k] > 0.0: on += 1
		for m in sim.mobs.values():
			if m.st == 3 and Sim.room_of(m.p.z) == r and int(t * 4) % 2 == 0: on = 6
		leak.append(on)
	var cr := []
	for s in sim.crew: cr.append([sim.crew[s].p.z, sim.crew[s].p.x, sim.crew[s].out or Sim.in_hall(sim.crew[s].p), COLS[s]])
	var big := ""
	var big2 := ""
	if sim.phase == 1:
		big = "三座信标全部点亮，平安归港！"
		big2 = "用时 %d 分 %d 秒" % [int(sim.time) / 60, int(sim.time) % 60]
	elif sim.phase == 2:
		big = "沉灯号沉没了"
		big2 = "看看是漏水没堵住，还是没电了"
	elif c.dead > 0.0:
		big = "你倒下了"
		big2 = "%d 秒后在工坊醒来" % ceili(c.dead)
	if sim.phase != 0 and not multiplayer.is_server(): big2 += "，等房主操作"
	# 右上角任务追踪
	var gt := "快速行动"
	var track := []
	if not sim.quick:
		var md := Q.main_def(sim)
		gt = md.ti if not md.is_empty() else "自由航行"
		if not md.is_empty(): track.append([(md.de as String).left(30) + ("  %d/%d" % [sim.P.have, md.n] if md.get("n", 1) > 1 else ""), Color(1, 1, 1, 0.95)])
		for q in sim.P.quests:
			if track.size() > 3: break
			var s: String = q.ti
			if q.st == 1: s += "  回站点领赏"
			elif q.t == "ore": s += "  %d/%d" % [mini(q.need, sim.P.hold.get(q.it, 0)), q.need]
			elif q.need > 1: s += "  %d/%d" % [q.have, q.need]
			if q.tl > 0.0: s += "  剩 %d 分" % ceili((q.tl - sim.time) / 60.0)
			track.append([s, Color("ff9ad0") if q.st == 0 else Color("9dffb0")])
	else: track.append(["点亮前 3 座信标，然后回归灯港", Color.WHITE])
	var b := sim.w.biome(here.x, here.z)
	var dep := int(200 - here.y)
	var lim: float = sim.eq(my_slot, "suit", "dep", 320.0) if out else sim.crush()
	var sub := "%s · 危险 %d · 深度 %d/%s" % [D.BIO[b].n, D.BIO[b].d, dep, "∞" if lim > 900 else str(int(lim))]
	if hall: sub = D.st(maxi(0, sim.docked)).n + " 大厅 · 灯币 %d" % sim.P.coins
	elif station == 0: sub += " · 航速 %.1f" % sim.speed
	if sim.cruise: sub += " · 巡航中"
	var hot := []
	var f: Dictionary = sim.prof(my_slot)
	for i in 5:
		var id: String = "" if f.is_empty() else f.hot[i]
		hot.append({"ic": D.IT[id].ic if id != "" else "", "t": D.IT[id].n if id != "" else "", "n": sim.has(my_slot, id) if id != "" else 0})
	var id := cur_item()
	var fx := ""
	if c.bleed > 0.0: fx = "流血 %d" % ceili(c.bleed)
	elif c.psn > 0.0: fx = "中毒"
	elif out and dep > lim: fx = "水压过大"
	elif not out and not hall and sim.oxy[Sim.room_of(body.position.z)] < 30.0: fx = "舱内缺氧"
	elif c.stim > 0.0: fx = "提神 %d" % int(c.stim)
	hud.info = {
		"bars": [["船体", sim.hull / sim.max_hull(), BAD if sim.hull < 35 else Color("d9cfa8"), "%d" % ceili(sim.hull)],
			["供电", sim.ratio, BAD if sim.ratio < 0.5 else AMB, "%d%%" % int(sim.ratio * 100)],
			["电池", sim.batt / 100, BAD if sim.batt < Sim.COIL_E else Color("a8e4ff"), "%d%%" % int(sim.batt)],
			["炉温", sim.temp / 120, BAD if sim.temp > 92 else Color("ff9d5c"), "%d度" % int(sim.temp)],
			["燃料", sim.fuel / 100, BAD if sim.fuel < 15 else SEAC, "%d" % ceili(sim.fuel)],
			["弹药", sim.ammo / sim.mag(), Color("ffe08a"), "%d" % int(sim.ammo)],
			["货舱", float(sim.load_n()) / sim.cap(), Color("b9c4c8"), "%d/%d" % [sim.load_n(), sim.cap()]]],
		"water": sim.water, "leak": leak, "cond": sim.cond, "fire": sim.burn, "oxy": sim.oxy, "doors": sim.doors, "rooms": Sim.ROOM_NAME, "crew": cr,
		"goal": gt, "sub": sub, "track": track, "icons": icons, "hot": hot, "sel": c.sel, "fx": fx, "jam": sim.storm > 0.0,
		"marks": marks, "helm": station == 0, "son": son, "sim": sim, "pos": sp, "yaw": sy, "now": t, "goals": gs,
		"hp": c.hp, "air": c.air, "aim": station in [1, 2] or (station == 9 and id != "" and D.IT[id].c == "gun" and not hall),
		"big": big, "big2": big2}
func _mark(a: Array, w: Vector3, s: String, col: Color, r: float) -> void:
	var p: Vector3 = sea.transform * w
	if cam.is_position_behind(p): return
	a.append([cam.unproject_position(p), s, col, r])
