extends Node
## 主控：菜单 <-> 对局 切换、关卡加载、暂停/结算/重连界面
var g: Game
var st: Stage
var hud: Hud
var menu: Menu
var layer: CanvasLayer
var over: Control            # 结算/重连/载入遮罩
var over_kind := ""
var was_ctrl := [0, 0, 0]
var was_names := ["", "", ""]

func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	get_tree().set_quit_on_go_back(false)
	layer = CanvasLayer.new(); add_child(layer)
	menu = Menu.new(); layer.add_child(menu)
	menu.do_host.connect(_host); menu.do_solo.connect(_solo); menu.do_join.connect(_join); menu.do_leave.connect(_leave); menu.do_start.connect(_start)
	Net.joined.connect(_joined); Net.failed.connect(_failed); Net.lost.connect(_lost); Net.roster_changed.connect(_roster)
	apply_quality()
	Sfx.music("music_menu")

func apply_quality() -> void:
	var q := Settings.quality()
	var v := get_viewport()
	v.scaling_3d_scale = q.scale
	v.msaa_3d = Viewport.MSAA_2X if q.msaa else Viewport.MSAA_DISABLED
	Engine.max_fps = 60 if Settings.gfx < 2 else 0

# ==================== 房间 ====================
func _mk_game() -> void:
	_drop_game()
	g = Game.new(); g.name = "Game"
	g.level_loaded.connect(_enter); g.level_done.connect(_done); g.stopped.connect(_to_lobby)
	add_child(g)

func _drop_view() -> void:
	if hud: hud.release_all(); hud.queue_free(); hud = null
	if st: st.get_parent().remove_child(st); st.queue_free(); st = null

func _drop_game() -> void:
	_drop_view()
	if g: remove_child(g); g.queue_free(); g = null

func _host() -> void:
	var e := Net.host()
	if e != "": menu.say(e); return
	_mk_game(); menu.pick = 0; menu.show_page("lobby")

func _solo() -> void:
	Net.solo(); _mk_game(); menu.pick = 0; menu.show_page("lobby")

func _join(ip: String) -> void:
	_mk_game()                  # 先建好节点，主机的数据可能比“已加入”先到
	var e := Net.join(ip)
	if e != "": _drop_game(); menu.say(e)

func _leave() -> void:
	Net.leave(); _drop_game(); _cover_off()

func _joined() -> void:
	_cover_off()
	Settings.last_ips.erase(Net.host_ip); Settings.last_ips.push_front(Net.host_ip); Settings.last_ips = Settings.last_ips.slice(0, 5); Settings.save()
	if g == null: _mk_game()
	menu.say("已加入房间", 2.0)
	if st == null: menu.show_page("lobby")

func _failed(s: String) -> void:
	_drop_game(); _cover_off(); _show_menu("join"); menu.say(s, 9.0)

func _lost(s: String) -> void:
	if s == "": _cover_off(); return
	var v := UI.col(18)
	v.add_child(_mid(UI.label(s, 28)))
	v.add_child(_mid(UI.label("回来后会接着玩，位置和进度都在。", 20, UI.DIM)))
	v.add_child(UI.button("不等了，退出房间", func(): _leave(); _show_menu("home")))
	_cover(v, "lost", 520)

func _roster() -> void:
	if hud and st:
		st.refresh_self()
		for i in 3:
			if was_ctrl[i] != Net.ctrl[i] and Net.state != Net.OFF:
				if Net.ctrl[i] == 0 and not (was_ctrl[i] in Net.ctrl): hud.feed.append(["%s 离开了，可以用“换人”接管这个角色" % was_names[i], Pal.BODY[i], 6.0])
				elif Net.ctrl[i] != 0 and not (Net.ctrl[i] in was_ctrl): hud.feed.append(["%s 来了" % Net.name_of(i), Pal.BODY[i], 5.0])
	was_ctrl = Net.ctrl.duplicate()
	for i in 3: was_names[i] = Net.name_of(i)

# ==================== 关卡 ====================
func _start(i: int) -> void:
	if g == null or over_kind == "load": return
	var v := UI.col(10)
	v.add_child(_mid(UI.label("第 %d 关" % (i + 1), 26, UI.DIM))); v.add_child(_mid(UI.label("正在布置房间…", 30)))
	_cover(v, "load", 420, 1.0)
	for k in 3: await get_tree().process_frame
	if g: g.start(i)

func _enter(_i: int) -> void:
	_drop_view()
	st = Stage.new(); g.add_child(st); st.setup(g)
	hud = Hud.new(); layer.add_child(hud); layer.move_child(hud, 0); hud.setup(g, st)
	hud.open_pause.connect(_pause)
	menu.visible = false; menu.process_mode = Node.PROCESS_MODE_DISABLED
	_cover_off()
	Sfx.music("music_game")
	if not Settings.seen_help:
		Settings.seen_help = true; Settings.save()
		hud.hint_n = 0

func _to_lobby() -> void:
	_drop_view(); _cover_off(); _show_menu("lobby")

func _show_menu(p: String) -> void:
	menu.visible = true; menu.process_mode = Node.PROCESS_MODE_INHERIT
	menu.pick = g.last_level if g and g.last_level >= 0 else menu.pick
	menu.show_page(p); Sfx.music("music_menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(dt: float) -> void:
	if st and g and g.w: st.frame(dt)

func _done(s: Dictionary) -> void:
	var i: int = s.level
	Settings.unlocked = maxi(Settings.unlocked, mini(i + 2, Levels.count()))
	var rec: bool = not Settings.best.has(i) or s.time < Settings.best[i]
	if rec: Settings.best[i] = s.time
	Settings.save()
	if hud: hud.close(); hud.release_all(); hud._capture(false)
	Sfx.at("win", null)
	await get_tree().create_timer(0.9).timeout
	if g == null or not g.finished: return
	var last: bool = i + 1 >= Levels.count()
	var v := UI.col(16)
	v.add_child(_mid(UI.label("全部通关！" if last else "过关", 46, UI.OK)))
	v.add_child(_mid(UI.label("第 %d 关  %s" % [i + 1, g.w.data.title], 24, UI.DIM)))
	var r := UI.row(10)
	for q in [["用时", UI.mmss(s.time) + ("  新纪录" if rec else "")], ["开门", str(s.portals)], ["阵亡", str(s.deaths)]]:
		var c := UI.col(2); c.add_child(_mid(UI.label(q[0], 18, UI.DIM))); c.add_child(_mid(UI.label(q[1], 26))); r.add_child(UI.grow(c))
	v.add_child(r)
	if last: v.add_child(_mid(UI.label("从第一扇门走到最后一扇门，谢谢你们三个。", 21, UI.TXT)))
	if Net.is_host():
		if not last: v.add_child(UI.button("下一关", func(): _start(i + 1), "main", 68, 26))
		var b := UI.row(); b.add_child(UI.grow(UI.button("再来一次", func(): _start(i)))); b.add_child(UI.grow(UI.button("回到大厅", func(): g.stop()))); v.add_child(b)
	else: v.add_child(_mid(UI.label("等房主进入下一关…", 21, UI.DIM)))
	_cover(v, "done", 560)

func _pause() -> void:
	if hud == null: return
	var v := UI.col(12)
	v.add_child(UI.button("继续", hud.close, "main"))
	if Net.is_host():
		v.add_child(UI.button("重新开始本关", func(): hud.close(); _start(g.level)))
		v.add_child(UI.button("选择关卡", _pause_levels))
	v.add_child(UI.button("卡住了，让我重生", func():
		var m := g.me(); hud.close()
		if m: m.die("reset")))
	v.add_child(UI.button("设置", _pause_settings))
	if Net.is_host(): v.add_child(UI.button("回到大厅", func(): g.stop()))
	v.add_child(UI.button("退出房间" if Net.state != Net.OFF else "退出练习", func(): _leave(); _show_menu("home"), "warn"))
	hud._sheet("菜单", v, 460)

func _pause_settings() -> void:
	var s := SettingsBox.new(true); s.custom_minimum_size.x = 620
	s.changed.connect(func(): apply_quality(); if st: st.fov = Settings.fov)
	var mg := MarginContainer.new(); mg.add_theme_constant_override("margin_right", 20); mg.add_child(s)
	var c := UI.scroll(mg); c.custom_minimum_size = Vector2(680, 470)
	hud._sheet("设置", c, 700)
	hud.modal.tree_exited.connect(func():
		Settings.save()
		if hud and is_instance_valid(hud): hud._layout())

func _pause_levels() -> void:
	var c := Menu.level_list(func(i): hud.close(); _start(i)); c.custom_minimum_size = Vector2(980, 480)
	hud._sheet("选择关卡", c, 1020)

# ==================== 遮罩 ====================
func _mid(l: Label) -> Label: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; return l

func _cover(c: Control, kind: String, w := 480.0, a := 0.72) -> void:
	_cover_off()
	over_kind = kind
	var d := UI.dim_layer(); d.theme = UI.theme(); d.color.a = a
	var p := PanelContainer.new(); p.add_child(c); d.add_child(UI.center(p, w)); layer.add_child(d)
	over = d
	if hud: hud.release_all(); hud.set_process_input(false)

func _cover_off() -> void:
	if over: over.queue_free(); over = null
	over_kind = ""
	if hud: hud.set_process_input(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if menu == null: return
		if menu.visible: menu.back()
		elif hud:
			if hud.modal: hud.close()
			elif over == null: _pause()
