extends Node
# 主程序：存档、房间、联机、开局和结算。
# 联机模型：房主的手机是服务器，世界规则都由房主算；每个人自己的角色由自己的手机算移动，所以手感没有延迟。
const C := preload("res://src/c.gd")
const World := preload("res://src/world.gd")
const Hero := preload("res://src/hero.gd")
const Levels := preload("res://src/levels.gd")
const Lv := preload("res://src/lv.gd")
const Hud := preload("res://src/hud.gd")
const Ui := preload("res://src/ui.gd")
const Snd := preload("res://src/snd.gd")
const Disc := preload("res://src/disc.gd")
const XPP := 130
const SAVE := "user://tongxin.cfg"
var cfg := {"name": "", "uid": "", "ips": [], "hero": 0, "unlock": 0, "endless": 0, "xp": 0, "skills": [], "scr": {}, "best": {}, "vm": 0.6, "vs": 0.8, "ks": 1.0, "q": 1, "vib": true, "all": false, "fps": false, "seen": 0}
var ui: Ui
var hud: Hud
var snd: Snd
var disc: Disc
var fpsl: Label
var world = null
var demo = null
var host := true
var online := false       # 房间开着（房主在监听，或已连上房主）
var slot := 0
var players := {}         # slot -> {name, uid, hero, skills, id}
var room := {"level": 0, "mode": 0, "diff": 1, "seed": 0, "ingame": false, "gid": 0, "np": 1}
var res := {}
var loading := false
var evq := []             # 建关期间收到的事件
var ip := ""
var retry := 0
var retry_t := 0.0
var want_leave := false
var lost_t := 0.0
var conn_t := 0.0
var want_p := false       # 物理帧开头再真正暂停，免得刚体状态登记两次
var dying = null         # 正在告别的旧连接：晚一点再关，消息才送得到
var tick_n := 0
var insets := Vector2.ZERO
var args := {}
var auto := false         # 测试机器人接管操作

func _ready() -> void:
	get_tree().auto_accept_quit = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if "=" in a: args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_load()
	snd = Snd.new()
	add_child(snd)
	disc = Disc.new()
	add_child(disc)
	disc.changed.connect(func(): ui._rooms())
	var l1 := CanvasLayer.new()
	l1.layer = 5
	add_child(l1)
	hud = Hud.new()
	hud.g = self
	hud.visible = false
	l1.add_child(hud)
	var l2 := CanvasLayer.new()
	l2.layer = 10
	add_child(l2)
	ui = Ui.new()
	ui.g = self
	l2.add_child(ui)
	fpsl = Label.new()
	fpsl.position = Vector2(560, 2)
	fpsl.add_theme_font_size_override("font_size", 16)
	fpsl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l2.add_child(fpsl)
	multiplayer.peer_connected.connect(func(_i): pass)
	multiplayer.peer_disconnected.connect(_gone)
	multiplayer.connected_to_server.connect(_linked)
	multiplayer.connection_failed.connect(func(): _drop("连不上 %s" % ip))
	multiplayer.server_disconnected.connect(func(): _drop("和房主断开了"))
	get_viewport().size_changed.connect(_safe)
	_safe()
	apply_cfg()
	_demo()
	snd.music("menu")
	ui.chap = mini(int(cfg.unlock) / 5, 6)
	room.level = mini(int(cfg.unlock), Levels.count() - 1)
	ui.go("title")
func _safe() -> void: # 避开刘海和圆角
	var s := get_viewport().get_visible_rect().size
	var l := 0.0
	var r := 0.0
	if OS.has_feature("mobile"):
		var a := DisplayServer.get_display_safe_area()
		var w := DisplayServer.window_get_size()
		if w.x > 0 and a.size.x > 0:
			var k := s.x / w.x
			l = clampf(a.position.x * k, 0, 90)
			r = clampf((w.x - a.end.x) * k, 0, 90)
	insets = Vector2(l, r)
	ui.margins(l, r)
	hud.ml = l
	hud.mr = r

# ---------- 存档 ----------
func _load() -> void:
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f:
		var d = str_to_var(f.get_as_text())
		if d is Dictionary: for k in cfg: if d.has(k) and typeof(d[k]) == typeof(cfg[k]): cfg[k] = d[k]
	if cfg.uid == "": cfg.uid = "%08x%08x" % [randi(), Time.get_ticks_usec()]
	if cfg.name == "": cfg.name = "提灯人%02d" % (randi() % 100)
	for k in args: if cfg.has(k): cfg[k] = args[k] if cfg[k] is String else str_to_var(args[k])
	save()
func save() -> void:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(var_to_str(cfg))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE))
func apply_cfg() -> void:
	snd.vm = cfg.vm
	snd.vs = cfg.vs
	hud.S = cfg.ks
	fpsl.visible = cfg.fps
	for w in [world, demo]: if w: w.view.set_quality(int(cfg.q))
func points() -> int:
	var n: int = int(cfg.xp) / XPP + cfg.scr.size() / 3
	for id in cfg.skills: n -= C.SKILL[id][3]
	if n < 0 and not cfg.skills.is_empty():
		cfg.skills = []
		return int(cfg.xp) / XPP + cfg.scr.size() / 3
	return n
func open_lv(i: int) -> bool: return i >= 1000 or cfg.all or i <= int(cfg.unlock)
func skd(l) -> Dictionary:
	var d := {}
	for s in l: d[s] = 1
	return d

# ---------- 菜单背景 ----------
func _demo() -> void:
	if demo: demo.queue_free()
	demo = World.new()
	demo.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(demo)
	move_child(demo, 0)
	var l := Lv.new()
	l.theme = mini(int(cfg.unlock), 34) / 5
	l.block(-14, -11, 14, 11, 1)
	l.x = 0
	l.flat(6)
	l.up(1)
	l.flat(12)
	l.g -= 1
	l.flat(16)
	l.spawn = Vector2(9.5, 1)
	l.ent("check", 11.3, 1)
	demo.setup_custom(l)
	demo.view.set_quality(int(cfg.q))
	demo.view.fix = [Vector2(5.4, 2.7), 11.5]
	for i in 3:
		var h = demo.add_hero(i, "", i == 0, {}, [1, 0, 2][i], Vector2(8.0 + 1.55 * i, 1.05))
		h.pad = Hud.pad0()
		h.face = [1, 1, -1][i]
		h.on = true

# ---------- 房间 ----------
func solo() -> bool: return players.size() <= 1
func me_pub() -> Dictionary: return {"name": cfg.name, "uid": cfg.uid, "hero": int(cfg.hero), "skills": cfg.skills.duplicate(), "id": 1}
func host_room() -> bool:
	_bury()
	_close()
	var p := ENetMultiplayerPeer.new()
	host = true
	slot = 0
	players = {0: me_pub()}
	room.ingame = false
	online = true
	if p.create_server(int(args.get("port", C.PORT)), 6) != OK:
		hud.toast("联机端口被占用，这次只能单人玩")
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		return false
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	_adv()
	return true
func _adv() -> void: # 房间信息，给“找房间”用
	if host and online: disc.serve({"n": cfg.name, "c": players.size(), "l": ("进行中 · " if room.ingame else "") + ui._tl(int(room.level)), "p": C.PROTO})
func open_room() -> void:
	host_room()
	ui.go("lobby")
func quick() -> void:
	host_room()
	room.level = mini(int(cfg.unlock), Levels.count() - 1)
	start(int(room.level))
func join(a: String) -> void:
	disc.stop()
	ip = a
	_close()
	want_leave = false
	host = false
	var p := ENetMultiplayerPeer.new()
	if p.create_client(a, int(args.get("cport", args.get("port", C.PORT)))) != OK:
		_drop("连不上 %s" % a)
		return
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	lost_t = 0
	conn_t = 7.0
	ui.wait_box("正在连接 %s ……%s" % [a, "" if retry == 0 else "（第 %d 次重试）" % retry], func():
		retry = 0
		leave())
func _linked() -> void:
	(multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(1).set_timeout(32, 12000, 30000)
	var d := me_pub()
	d["proto"] = C.PROTO
	d["ver"] = C.VER
	c_hello.rpc_id(1, d)
func _bury() -> void:
	if dying: dying.close()
	dying = null
func _close() -> void:
	online = false
	disc.unserve()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
func leave() -> void: # 主动离开，回标题
	want_leave = true
	retry = 0
	retry_t = 0
	conn_t = 0
	if host and not peers().is_empty(): # 先告诉大家，免得他们傻等重连
		for i in peers(): s_no.rpc_id(i, "房主关了房间")
		multiplayer.multiplayer_peer.host.flush()
		dying = multiplayer.multiplayer_peer
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		get_tree().create_timer(0.6).timeout.connect(_bury)
	_quit_world()
	_close()
	players = {}
	host = true
	slot = 0
	room.ingame = false
	room.level = mini(int(cfg.unlock), Levels.count() - 1)
	get_tree().paused = false
	_demo_on()
	ui.go("title")
func leave_ask() -> void:
	if solo() or (not host and not online): leave()
	else: ui.ask("离开房间？" + ("你是房主，离开后房间就散了。" if host else "之后还能从“加入朋友”回来。"), [["离开", leave], ["留下", func(): pass]])
func _drop(why: String) -> void:
	if host or want_leave: return
	var was := online or retry > 0
	_close()
	if was and retry < 6: # 自动重连
		retry += 1
		retry_t = 1.0 + retry * 0.7
		ui.wait_box("%s，正在重新连接（%d/6）……" % [why, retry], leave)
		return
	retry = 0
	retry_t = 0
	leave()
	want_leave = false
	ui.go("join")
	ui.ask(why + "。\n检查：两边的贝锐蒲公英都显示已连接、在同一个组网里；房主已经点了“开房间”；IP 没有输错。", [["再试一次", func(): join(ip)], ["返回", func(): pass]])
func _demo_on() -> void:
	if demo == null: _demo()
	snd.music("menu")
func set_hero(i: int) -> void:
	cfg.hero = i
	prof_changed()
	ui.refresh()
func prof_changed() -> void:
	save()
	if players.has(slot):
		for k in ["name", "hero", "skills"]: players[slot][k] = me_pub()[k]
	if not online: return
	if host: _room_out()
	else: c_prof.rpc_id(1, me_pub())
	if world and world.heroes.has(slot): world.heroes[slot].skills = skd(cfg.skills)
func set_room(k: String, v: int) -> void:
	if not host: return
	room[k] = v
	_room_out()
	ui.refresh()
func peers() -> Array: # 已经进房间的其他手机
	var o := []
	if host and online: for s in players: if s != 0: o.append(players[s].id)
	return o
func _room_out() -> void:
	if not host: return
	_adv()
	for i in peers(): s_room.rpc_id(i, players, room)
func rtt(s: int) -> int:
	if not online or s == slot and host: return 0
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p == null: return 0
	var id := 0
	if host: id = players[s].id if players.has(s) else 0
	elif s == slot: id = 1
	if id == 0: return 0
	var q := p.get_peer(id)
	return maxi(1, int(q.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))) if q else 0
func back_page() -> String:
	if world: return "result" if not res.is_empty() else "pause"
	return "lobby" if online else "title"

# ---------- 联机消息 ----------
@rpc("any_peer", "call_remote", "reliable") func c_hello(d: Dictionary) -> void:
	if not host: return
	var id := multiplayer.get_remote_sender_id()
	if int(d.get("proto", 0)) != C.PROTO:
		s_no.rpc_id(id, "版本不同：房主是 %s，你是 %s。两边装同一个版本再来" % [C.VER, d.get("ver", "?")])
		return
	var s := -1
	for k in players: if k != 0 and players[k].uid == d.get("uid", ""): s = k # 掉线回来，原位置
	if s > 0 and players[s].id != id:
		var old: int = players[s].id
		_remove(s)
		if old in multiplayer.get_peers(): (multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(old, true)
	if s < 0: for k in [1, 2]: if not players.has(k): s = k; break
	if s < 0:
		s_no.rpc_id(id, "房间满了（最多三人）")
		return
	(multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id).set_timeout(32, 12000, 30000)
	players[s] = _clean(d, id)
	hud.toast("%s 进来了" % players[s].name)
	snd.play("revive", 0.5)
	s_hi.rpc_id(id, s, players, room)
	if world and room.ingame:
		_add_player(s)
		world.np = players.size()
		s_start.rpc_id(id, players, room, world.full())
	_room_out()
	for i in peers(): if i != id and world: s_add.rpc_id(i, s, players[s])
	if ui.page in ["lobby", "pause"]: ui.refresh()
func _clean(d: Dictionary, id: int) -> Dictionary: return {"name": str(d.get("name", "?")).left(8), "uid": str(d.get("uid", "")), "hero": clampi(int(d.get("hero", 0)), 0, 2), "skills": Array(d.get("skills", [])).filter(func(x): return C.SKILL.has(x)), "id": id}
@rpc("authority", "call_remote", "reliable") func s_no(why: String) -> void:
	want_leave = true
	leave()
	ui.go("join")
	ui.ask(why, [["知道了", func(): pass]])
@rpc("authority", "call_remote", "reliable") func s_hi(s: int, ps: Dictionary, rm: Dictionary) -> void:
	slot = s
	online = true
	conn_t = 0
	retry = 0
	players = ps
	room = rm
	cfg.ips.erase(ip)
	cfg.ips.push_front(ip)
	cfg.ips = cfg.ips.slice(0, 6)
	save()
	ui.pop()
	if not rm.ingame:
		_quit_world()
		_demo_on()
		ui.chap = mini(int(rm.level) / 5, 7) if rm.level < 1000 else 7
		ui.go("lobby")
@rpc("authority", "call_remote", "reliable") func s_room(ps: Dictionary, rm: Dictionary) -> void:
	players = ps
	var lv := int(room.level)
	room = rm
	if int(rm.level) != lv: ui.chap = mini(int(rm.level) / 5, 7) if rm.level < 1000 else 7
	if world: for s in ps: if world.heroes.has(s) and s != slot: world.heroes[s].skills = skd(ps[s].skills)
	if ui.page == "lobby": ui.refresh()
@rpc("any_peer", "call_remote", "reliable") func c_prof(d: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	for s in players:
		if players[s].id == id and s != 0:
			players[s] = _clean(d, id)
			if world and world.heroes.has(s): world.heroes[s].skills = skd(players[s].skills)
			_room_out()
			if ui.page == "lobby": ui.refresh()
@rpc("authority", "call_remote", "reliable") func s_start(ps: Dictionary, rm: Dictionary, full) -> void:
	players = ps
	room = rm
	_enter(full)
@rpc("authority", "call_remote", "reliable") func s_end() -> void:
	room.ingame = false
	_quit_world()
	_demo_on()
	ui.go("lobby")
@rpc("authority", "call_remote", "reliable") func s_add(s: int, p: Dictionary) -> void:
	players[s] = p
	if loading: evq.append([int(room.gid), [["_add", s]]])
	elif world: _add_player(s)
@rpc("authority", "call_remote", "reliable") func s_del(s: int) -> void:
	hud.toast("%s 离开了" % (players[s].name if players.has(s) else "队友"))
	players.erase(s)
	if world: world.del_hero(s)
@rpc("authority", "call_remote", "reliable") func s_ev(gid: int, l: Array) -> void:
	if gid != int(room.gid): return
	if loading or world == null: evq.append([gid, l])
	else: _run(l)
func _run(l: Array) -> void:
	for a in l:
		if a[0] == "_add": _add_player(a[1])
		else: world.run_ev(a)
@rpc("authority", "call_remote", "unreliable", 1) func s_snap(gid: int, b: PackedByteArray) -> void:
	lost_t = 0
	if world and gid == int(room.gid) and not loading: world.unpack(b)
@rpc("any_peer", "call_remote", "reliable") func c_act(gid: int, a: Array) -> void:
	var s := _slot_of(multiplayer.get_remote_sender_id())
	if world and gid == int(room.gid) and s > 0 and not a.is_empty(): world.do_act(s, a)
@rpc("any_peer", "call_remote", "unreliable", 1) func c_state(gid: int, b: PackedByteArray) -> void:
	var s := _slot_of(multiplayer.get_remote_sender_id())
	if world == null or gid != int(room.gid) or s <= 0 or not world.heroes.has(s) or b.size() < 30: return
	var sp := StreamPeerBuffer.new()
	sp.data_array = b
	var h = world.heroes[s]
	var d := Hero.read(sp)
	if h.off:
		h.off = false
		h.position = C.px(Vector2(d.x, d.y))
	h.net_in(d)
@rpc("any_peer", "call_remote", "reliable") func x_emo(s: int, k: int) -> void:
	if host:
		s = _slot_of(multiplayer.get_remote_sender_id())
		for i in peers(): if i != multiplayer.get_remote_sender_id(): x_emo.rpc_id(i, s, k)
	_emo(s, k)
func _slot_of(id: int) -> int:
	for s in players: if players[s].id == id and s != 0: return s
	return -1
func _emo(s: int, k: int) -> void:
	if k < 0 or k >= Hud.EMO.size(): return
	hud.bub[s] = [Hud.EMO[k], 3.0]
	snd.play("switch", 0.6)
func emote(k: int) -> void:
	_emo(slot, k)
	if host: for i in peers(): x_emo.rpc_id(i, 0, k)
	elif online: x_emo.rpc_id(1, slot, k)
func _gone(id: int) -> void:
	if not host: return
	var s := _slot_of(id)
	if s > 0:
		hud.toast("%s 掉线了，回来后会接着玩" % players[s].name)
		_remove(s)
		if ui.page in ["lobby", "pause"]: ui.refresh()
func _remove(s: int) -> void:
	players.erase(s)
	if world:
		world.del_hero(s)
		world.np = players.size()
	for i in peers(): s_del.rpc_id(i, s)
	_room_out()

# ---------- 开局 ----------
func start(i: int) -> void:
	if not host: return
	room.level = i
	room.gid = int(room.gid) + 1
	room.seed = randi() % 100000 if i >= 1000 else 0
	room.ingame = true
	room.np = players.size()
	if int(room.mode) == 1: # 经典：开局各拿一位
		var used := []
		for s in players:
			var h: int = players[s].hero
			for k in 3: if h in used: h = (h + 1) % 3
			used.append(h)
			players[s].hero = h
	for p in peers(): s_start.rpc_id(p, players, room, null)
	_adv()
	_enter(null)
func _quit_world() -> void:
	hud.end()
	res = {}
	if world: world.queue_free()
	world = null
	evq.clear()
	loading = false
func _enter(full) -> void:
	get_tree().paused = false
	loading = true
	_quit_world()
	loading = true
	if demo: demo.queue_free()
	demo = null
	ui.go("loading")
	for i in 3: await get_tree().process_frame
	if not room.ingame: loading = false; return
	var gid := int(room.gid)
	var i := int(room.level)
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	move_child(world, 0)
	world.np = int(room.np)
	world.setup(self, i, int(room.seed), host, {"mode": int(room.mode), "diff": int(room.diff)})
	world.view.set_quality(int(cfg.q))
	if full != null: world.cp = Vector2(full.cp[0], full.cp[1])
	for s in players: _add_player(s)
	if full != null: world.apply_full(full)
	hud.begin(world)
	var th := Levels.theme(i)
	hud.card = [Levels.title(i), "%s · 第 %d 关" % [Levels.CH[th][0], i + 1] if i < 1000 else "随机拼成，没有两次一样", Levels.L[i][1] if i < 1000 else "", 5.0]
	snd.music("t%d" % th)
	ui.go("")
	loading = false
	lost_t = 0
	var q := evq
	evq = []
	for e in q: if e[0] == gid: _run(e[1])
func _add_player(s: int) -> void:
	if world == null or world.heroes.has(s) or not players.has(s): return
	var p: Dictionary = players[s]
	var h = world.add_hero(s, p.name, s == slot, skd(p.skills), int(p.hero))
	if s == slot: h.pad = Hud.pad0()
	elif host: h.off = true # 等对方建好关卡、发来第一帧位置才算在场
func end_game() -> void:
	room.ingame = false
	for i in peers(): s_end.rpc_id(i)
	_quit_world()
	get_tree().paused = false
	_demo_on()
	_adv()
	ui.chap = mini(int(room.level) / 5, 6) if int(room.level) < 1000 else 7
	ui.go("lobby")

# ---------- 世界回调 ----------
func send_ev(l: Array) -> void: for i in peers(): s_ev.rpc_id(i, int(room.gid), l)
func send_act(a: Array) -> void: if online: c_act.rpc_id(1, int(room.gid), a)
func sound(n: String, p: Vector2, pitch := 1.0) -> void:
	var v := 1.0
	if world and world.me: v = clampf(1.25 - world.me.pos().distance_to(p) / 21.0, 0, 1)
	snd.play(n, v, pitch)
func toast(s: String) -> void: hud.toast(s)
func talk(k: String, d: Dictionary) -> void:
	var s: String = d.s
	var tm := 2.2 + s.length() * (0.13 if k == "say" else 0.15)
	hud.talks.append({"who": int(d.get("who", -1)) if k == "say" else -1, "s": s, "t": tm, "t0": tm})
	if hud.talks.size() > 3: hud.talks.pop_front()
func arena(st: int, b: String) -> void:
	if b != "":
		hud.boss = b if st == 1 else ""
		hud.bossk = 1.0
		snd.music(("final" if b == "umbra" else "boss") if st == 1 else "t%d" % Levels.theme(int(room.level)))
	if st == 1: snd.play("roar" if b != "" else "down", 0.8)
	elif st == 2: snd.play("win", 0.7)
func hurt_flash() -> void:
	hud.red = 1.0
	if cfg.vib: Input.vibrate_handheld(35)
func dmg_num(p: Vector2, n: int) -> void:
	hud.nums.append([p, str(n), 0.8])
	if hud.nums.size() > 12: hud.nums.pop_front()
func level_done(d: Dictionary) -> void:
	res = d
	var i: int = d.idx
	cfg.xp = int(cfg.xp) + int(d.xp)
	if i < 1000:
		cfg.unlock = maxi(int(cfg.unlock), mini(i + 1, Levels.count() - 1))
		if d.scroll > 0: cfg.scr[str(i)] = 1
		var b: Dictionary = cfg.best.get(str(i), {})
		d["rec"] = not b.is_empty() and d.time < b.t
		cfg.best[str(i)] = {"t": minf(d.time, b.get("t", 1e9)), "s": maxi(int(d.scroll > 0), int(b.get("s", 0)))}
	else: cfg.endless = maxi(int(cfg.endless), i - 999)
	save()
	snd.play("win")
	var w = world
	await get_tree().create_timer(1.6).timeout
	if w != world or w == null or res.is_empty(): return
	hud.end()
	ui.go("result")
func modal() -> bool: return ui.page != "" or ui.over != null
func pause() -> void:
	if world == null or modal() or not res.is_empty(): return
	hud.clear()
	ui.go("pause")
	snd.play("tap")
	want_p = host and solo()
func resume() -> void:
	want_p = false
	get_tree().paused = false
	ui.go("")
func regroup() -> void: if world: world.act(["regroup"])

# ---------- 每拍 ----------
func _physics_process(dt: float) -> void:
	tick_n += 1
	if want_p:
		want_p = false
		if world and ui.page == "pause": get_tree().paused = true
	if world and world.me and not loading and not get_tree().paused:
		if world.me.pad.is_empty(): world.me.pad = Hud.pad0()
		if auto: pass
		elif hud.on: hud.feed(world.me)
		else: world.me.pad = Hud.pad0()
		if online and tick_n % 2 == 0:
			if host:
				var ps := peers()
				if not ps.is_empty():
					var b: PackedByteArray = world.pack()
					for i in ps: s_snap.rpc_id(i, int(room.gid), b)
			else:
				var sp := StreamPeerBuffer.new()
				world.me.pack(sp)
				c_state.rpc_id(1, int(room.gid), sp.data_array)
	if get_tree().paused and not solo(): get_tree().paused = false # 暂停时有人进来
	if not host and world and online:
		lost_t += dt
		if lost_t > 2.5 and int(lost_t * 2) % 6 == 0 and hud.toasts.is_empty(): hud.toast("网络卡住了，等房主的消息……")
	if conn_t > 0:
		conn_t -= dt
		if conn_t <= 0: _drop("连不上 %s" % ip)
	if retry_t > 0:
		retry_t -= dt
		if retry_t <= 0: join(ip)
func _process(_dt: float) -> void:
	if cfg.fps: fpsl.text = "%d 帧" % Engine.get_frames_per_second()
func _notification(n: int) -> void:
	match n:
		NOTIFICATION_WM_CLOSE_REQUEST:
			save()
			get_tree().quit()
		NOTIFICATION_WM_GO_BACK_REQUEST: _back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if hud: hud.clear()
			if n == NOTIFICATION_APPLICATION_PAUSED:
				save()
				if world and host and solo(): pause()
func _back() -> void:
	if ui.over: ui.pop() if retry == 0 and online else null
	elif world and ui.page == "": pause()
	elif ui.page == "pause": resume()
	elif ui.page in ["skills", "settings", "help"]: ui.go(back_page())
	elif ui.page == "join":
		disc.stop()
		ui.go("title")
	elif ui.page == "lobby": leave_ask()
	elif ui.page == "title": ui.ask("退出游戏？", [["退出", func():
		save()
		get_tree().quit()], ["不", func(): pass]])
