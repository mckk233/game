class_name Menu
extends Control
## 主菜单 / 加入 / 大厅 / 选关 / 设置 / 帮助
signal do_host
signal do_solo
signal do_join(ip: String)
signal do_leave
signal do_start(i: int)

const CHAPTERS := [[0, "传送入门"], [5, "折射"], [10, "硬光"], [14, "抛射与炮塔"], [17, "光球与机械"], [20, "凝胶"], [24, "牵引光束"], [27, "融会贯通"]]
var page := ""
var body: Control
var msg: Label
var msg_t := 0.0
var pick := 0
var t := 0.0
var rooms_box: VBoxContainer
var ip_edit: LineEdit
var busy := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); theme = UI.theme()
	Net.roster_changed.connect(func(): if page == "lobby": show_page("lobby"))
	Net.rooms_changed.connect(_fill_rooms)
	msg = UI.label("", 21, Color(1, 0.9, 0.7)); msg.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); msg.offset_top = -56; msg.offset_bottom = -20
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(msg)
	show_page("home")

func say(s: String, sec := 5.0) -> void: msg.text = s; msg_t = sec

func _process(dt: float) -> void:
	t += dt; msg_t -= dt; msg.modulate.a = clampf(msg_t, 0, 1)
	queue_redraw()

func _draw() -> void:
	## 背景：两扇缓慢呼吸的大门
	draw_rect(Rect2(Vector2.ZERO, size), UI.BG)
	var s := size
	for i in range(0, int(s.x / 80) + 1): draw_line(Vector2(i * 80, 0), Vector2(i * 80, s.y), Color(1, 1, 1, 0.018), 1.0)
	for i in range(0, int(s.y / 80) + 1): draw_line(Vector2(0, i * 80), Vector2(s.x, i * 80), Color(1, 1, 1, 0.018), 1.0)
	if page != "home": return
	for k in 2:
		var c := Vector2(s.x * (0.655 if k == 0 else 0.86), s.y * 0.50); var col: Color = [UI.ACC, UI.ORG][k]
		draw_set_transform(c, 0.10 * (1 if k else -1), Vector2(0.52, 1.0))
		var R := s.y * 0.285 + sin(t * 0.9 + k * 2.0) * 3.0
		for j in 7: draw_circle(Vector2.ZERO, R + 34 - j * 4.5, Color(col, 0.028))
		draw_circle(Vector2.ZERO, R, col.darkened(0.80))
		for j in 9:
			var a := t * (0.5 + j * 0.05) * (1 if k else -1) + j * 1.7
			draw_arc(Vector2.ZERO, R * (0.18 + j * 0.088), a, a + 2.2, 26, Color(col, 0.10 + j * 0.02), R * 0.055, true)
		draw_arc(Vector2.ZERO, R, 0, TAU, 72, col, 13.0, true)
		draw_arc(Vector2.ZERO, R, 0, TAU, 72, Color(1, 1, 1, 0.85), 3.5, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ==================== 页面 ====================
func show_page(p: String) -> void:
	if body: body.visible = false; body.queue_free()
	page = p
	var m := MarginContainer.new(); m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var s := UI.safe_margins(get_viewport())
	for k in [["left", 44 + s.x], ["top", 28 + s.y], ["right", 44 + s.z], ["bottom", 28 + s.w]]: m.add_theme_constant_override("margin_" + k[0], int(k[1]))
	body = m; add_child(m); move_child(m, 0)
	match p:
		"home": _home(m)
		"join": _join(m)
		"lobby": _lobby(m)
		"levels": _levels(m)
		"settings": _settings(m)
		"help": _help(m)

func back() -> void:
	## 返回键
	match page:
		"home": get_tree().quit()
		"lobby": do_leave.emit(); show_page("home")
		"levels": show_page("lobby")
		_: show_page("home")

func _head(title: String, cb: Callable, extra: Control = null) -> HBoxContainer:
	var h := UI.row(16)
	var b := UI.button("返回", cb, "", 50, 20); b.custom_minimum_size.x = 96; h.add_child(b)
	var l := UI.label(title, 30); l.size_flags_vertical = SIZE_SHRINK_CENTER; h.add_child(UI.grow(l))
	if extra: h.add_child(extra)
	return h

func _home(m: Control) -> void:
	var h := UI.row(0); m.add_child(h)
	var v := UI.col(12); v.custom_minimum_size.x = 430; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v)
	v.add_child(UI.label("折跃三人行", 62, Color.WHITE))
	v.add_child(UI.label("三个人，六扇门，%d 间密室" % Levels.count(), 22, UI.DIM))
	v.add_child(UI.gap(18))
	v.add_child(UI.button("创建房间", func(): do_host.emit(), "main", 66, 26))
	v.add_child(UI.button("加入房间", func(): show_page("join"), "", 66, 26))
	v.add_child(UI.button("单人练习", func(): do_solo.emit()))
	var r := UI.row(); r.add_child(UI.grow(UI.button("怎么玩", func(): show_page("help")))); r.add_child(UI.grow(UI.button("设置", func(): show_page("settings")))); v.add_child(r)

func _join(m: Control) -> void:
	var v := UI.col(14); m.add_child(v)
	v.add_child(_head("加入房间", func(): do_leave.emit(); show_page("home")))
	var h := UI.row(28); h.size_flags_vertical = SIZE_EXPAND_FILL; v.add_child(h)
	var a := UI.col(12); h.add_child(UI.grow(a))
	a.add_child(UI.label("房主的蒲公英 IP", 21, UI.DIM))
	var r := UI.row(); a.add_child(r)
	ip_edit = LineEdit.new(); ip_edit.placeholder_text = "例如 172.16.0.12"; ip_edit.custom_minimum_size = Vector2(0, 62)
	ip_edit.add_theme_font_size_override("font_size", 26); ip_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	if not Settings.last_ips.is_empty(): ip_edit.text = Settings.last_ips[0]
	ip_edit.text_submitted.connect(func(_s): _go())
	r.add_child(UI.grow(ip_edit))
	var go := UI.button("连接", _go, "main", 62, 24); go.custom_minimum_size.x = 130; r.add_child(go)
	if Settings.last_ips.size() > 0:
		a.add_child(UI.label("最近连过", 19, UI.DIM))
		var fl := HFlowContainer.new(); a.add_child(fl)
		for ip in Settings.last_ips.slice(0, 4): fl.add_child(UI.button(ip, func(): ip_edit.text = ip; _go(), "", 48, 20))
	a.add_child(UI.gap(4))
	a.add_child(UI.label("三台手机都要登录同一个蒲公英网络。房主创建房间后，大厅里会显示自己的 IP。", 19, UI.DIM, true))
	var b := UI.col(10); h.add_child(UI.grow(b))
	var rr := UI.row(); b.add_child(rr)
	var sl := UI.label("搜索到的房间", 21, UI.DIM); sl.size_flags_vertical = SIZE_SHRINK_CENTER; rr.add_child(UI.grow(sl))
	rr.add_child(UI.button("重新搜索", func(): Net.scan(); say("正在搜索…", 2.0), "", 46, 19))
	rooms_box = UI.col(10); b.add_child(UI.scroll(rooms_box))
	_fill_rooms()
	Net.scan()

func _fill_rooms() -> void:
	if page != "join" or not is_instance_valid(rooms_box): return
	for c in rooms_box.get_children(): c.queue_free()
	for ip in Net.rooms:
		var q: Dictionary = Net.rooms[ip]
		var st: String = "大厅中" if q.lvl < 0 else "第 %d 关" % (q.lvl + 1)
		var b := UI.button("%s 的房间    %d/3 人   %s\n%s" % [q.name, q.n, st, ip], func(): ip_edit.text = ip; _go(), "main" if q.n < 3 else "", 78, 20)
		rooms_box.add_child(b)
	if Net.rooms.is_empty(): rooms_box.add_child(UI.label("还没有搜到。搜不到也没关系，直接输入 IP 连接即可。", 19, UI.DIM, true))

func _go() -> void:
	var ip := ip_edit.text.strip_edges().replace("。", ".").replace("：", ":").replace(" ", "")
	if ip == "": say("请先输入房主的 IP"); return
	say("正在连接 %s …" % ip, 12.0)
	do_join.emit(ip)

func _lobby(m: Control) -> void:
	var on := Net.state != Net.OFF
	var v := UI.col(16); m.add_child(v)
	v.add_child(_head("房间" if on else "单人练习", func(): do_leave.emit(); show_page("home")))
	var h := UI.row(28); h.size_flags_vertical = SIZE_EXPAND_FILL; v.add_child(h)
	var a := UI.col(12); h.add_child(UI.grow(a, 1.1))
	for i in 3:
		var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UI.box(Color(0.105, 0.128, 0.165), 14, 2 if i == Net.my_char() else 0, Pal.BODY[i], 18))
		var r := UI.row(14); p.add_child(r); p.custom_minimum_size.y = 76
		var dot := ColorRect.new(); dot.color = Pal.BODY[i]; dot.custom_minimum_size = Vector2(8, 44); dot.size_flags_vertical = SIZE_SHRINK_CENTER; r.add_child(dot)
		var c: int = Net.ctrl[i]
		var l := UI.label(Net.name_of(i) if c != 0 else "等待加入", 25, UI.TXT if c != 0 else Color(0.5, 0.56, 0.64)); l.size_flags_vertical = SIZE_SHRINK_CENTER; r.add_child(UI.grow(l))
		if c == 0: r.add_child(UI.button("换到这个颜色", func(): Net.switch_to(i), "", 44, 18))
		elif i == Net.my_char(): r.add_child(_tag("你"))
		elif c == 1: r.add_child(_tag("房主"))
		a.add_child(p)
	if Net.humans() < 3: a.add_child(UI.label("不足三人也能开始：空闲角色由在场的人用“换人”键轮流操控。" if on else "一个人操控三个角色，用右上角的“换人”键切换。", 19, UI.DIM, true))
	var b := UI.col(12); h.add_child(UI.grow(b))
	if Net.state == Net.HOST:
		b.add_child(UI.label("把下面的 IP 告诉朋友", 21, UI.DIM))
		var ips := Net.local_ips(); var n := 0
		for ip in ips.slice(0, 3):
			var r := UI.row()
			var l := UI.label(ip[0], 32 if n == 0 else 24, UI.TXT if n == 0 else UI.DIM); r.add_child(l)
			var k := UI.label(ip[1], 18, UI.OK if ip[2] else UI.DIM); k.size_flags_vertical = SIZE_SHRINK_CENTER; r.add_child(UI.grow(k))
			r.add_child(UI.button("复制", func(): DisplayServer.clipboard_set(ip[0]); say("已复制 " + ip[0], 2.0), "", 44, 18))
			b.add_child(r); n += 1
		if ips.is_empty() or not ips[0][2]: b.add_child(UI.label("没有检测到蒲公英网卡。请先打开蒲公英并登录，再重新创建房间；在蒲公英里看到的本机虚拟 IP 也可以直接发给朋友。", 18, Color(1.0, 0.8, 0.5), true))
	elif Net.state == Net.CLIENT:
		b.add_child(UI.label("已连接，延迟 %d ms" % Net.ping_ms if Net.ping_ms > 0 else "已连接", 22, UI.OK))
		b.add_child(UI.label("等房主选关开始。", 22, UI.DIM))
	var sp := Control.new(); sp.size_flags_vertical = SIZE_EXPAND_FILL; b.add_child(sp)
	if Net.is_host():
		pick = clampi(pick if pick > 0 else (Settings.unlocked - 1), 0, Levels.count() - 1)
		b.add_child(UI.button("从第 %d 关开始" % (pick + 1), func(): do_start.emit(pick), "main", 74, 28))
		b.add_child(UI.button("选择关卡", func(): show_page("levels")))

func _tag(s: String) -> Control:
	var l := UI.label(s, 18, UI.DIM); l.size_flags_vertical = SIZE_SHRINK_CENTER; return l

func _levels(m: Control) -> void:
	var v := UI.col(12); m.add_child(v)
	var ua := UI.button("解锁全部：%s" % ("开" if Settings.unlock_all else "关"), func(): Settings.unlock_all = not Settings.unlock_all; Settings.save(); show_page("levels"), "", 46, 19)
	v.add_child(_head("选择关卡", func(): show_page("lobby"), ua))
	v.add_child(level_list(func(i): do_start.emit(i)))

static func level_list(cb: Callable) -> ScrollContainer:
	var g := UI.col(8)
	var all := Levels.list()
	for c in CHAPTERS.size():
		var a: int = CHAPTERS[c][0]; var b: int = CHAPTERS[c + 1][0] if c + 1 < CHAPTERS.size() else all.size()
		g.add_child(UI.label("第%s章  %s" % ["一二三四五六七八"[c], CHAPTERS[c][1]], 21, UI.DIM))
		var gr := GridContainer.new(); gr.columns = 5; gr.add_theme_constant_override("h_separation", 10); gr.add_theme_constant_override("v_separation", 10)
		for i in range(a, b):
			var ok: bool = i < Settings.unlocked or Settings.unlock_all
			var d := LevelData.new(); d.index = i; all[i].call(d)
			var s := "%d  %s%s" % [i + 1, d.title if ok else "未解锁", ("\n最快 " + UI.mmss(Settings.best[i])) if Settings.best.has(i) else ""]
			var bt := UI.button(s, func(): cb.call(i), "", 74, 19); bt.disabled = not ok
			gr.add_child(UI.grow(bt))
		for i in range(b - a, 5): gr.add_child(UI.grow(Control.new()))
		g.add_child(gr); g.add_child(UI.gap(4))
	return UI.scroll(g)

func _settings(m: Control) -> void:
	var v := UI.col(14); m.add_child(v)
	v.add_child(_head("设置", func(): Settings.save(); show_page("home")))
	var c := MarginContainer.new(); c.add_theme_constant_override("margin_right", 24); c.add_child(SettingsBox.new()); v.add_child(UI.scroll(c))

func _help(m: Control) -> void:
	var v := UI.col(12); m.add_child(v)
	v.add_child(_head("怎么玩", func(): show_page("home")))
	var c := UI.col(16)
	for q in [
		["目标", "三个人都站到发光的出口平台上，就过关。每个人有自己颜色的一对门，三对门互不相通，但谁都可以走。"],
		["操作", "左手推摇杆走路，右手在空白处滑动看四周。两个椭圆键各开一扇门，双箭头是跳，“互动”用来抓取和按按钮。按住开门键滑动也能转视角。"],
		["开门", "只有白色墙面能开门。准星中间的点变亮，说明对准的地方能开。门弹能穿过铁网，穿不过玻璃和净化场。"],
		["折射方块", "拿在手里时，两个开门键会变成旋转，每次 45 度；对准接收器附近会自动吸附。"],
		["符号", "按钮和它控制的门、桥、碾压机会标着同样的符号。圆按钮谁都能压，方按钮只认方块。"],
		["配合", "右上角的准星键可以在墙上做标记，气泡键能发快捷短语，“3、2、1，走！”会让三台手机同时倒数。"],
		["蒲公英联机", "三台手机装好“蒲公英”，登录同一个账号的网络（或加入同一个组网），确认都显示在线。房主点“创建房间”，把大厅里显示的 IP 发给朋友；朋友点“加入房间”，搜索或输入 IP 连接。掉线会自动重连，回到原来的角色。"],
		["联机有问题", "三个人的安装包版本必须一样。连不上时，先在蒲公英里互相测试是否连通；手机如果弹出“允许使用网络”，请选允许；切到后台太久也会断开，切回来等几秒即可。"],
	]:
		var r := UI.row(20); var l := UI.label(q[0], 22, UI.ORG); l.custom_minimum_size.x = 130; l.size_flags_vertical = SIZE_SHRINK_BEGIN
		r.add_child(l); r.add_child(UI.grow(UI.label(q[1], 21, Color(0.88, 0.91, 0.95), true))); c.add_child(r)
	var mg := MarginContainer.new(); mg.add_theme_constant_override("margin_right", 24); mg.add_child(c); v.add_child(UI.scroll(mg))
