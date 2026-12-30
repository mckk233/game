extends Control
# 菜单：标题、加入、房间、技能、设置、帮助、暂停、结算
const C := preload("res://src/c.gd")
const Levels := preload("res://src/levels.gd")
const Disc := preload("res://src/disc.gd")
var g
var page := ""
var box: Control          # 当前页
var root: MarginContainer
var dim: ColorRect
var sbs := {}
var chap := 0
var ipin := ""
var refs := {}
var over: Control         # 弹窗
var fnt: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	fnt = load("res://assets/font.ttf")
	theme = _theme()
	dim = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	root = MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
func margins(l: float, r: float) -> void:
	for k in [["left", l + 28], ["right", r + 28], ["top", 18], ["bottom", 18]]: root.add_theme_constant_override("margin_" + k[0], int(k[1]))
func sb(c: Color, r := 12, bd = null, bw := 2) -> StyleBoxFlat:
	var k := [c, r, bd, bw]
	if sbs.has(k): return sbs[k]
	if sbs.size() > 300: sbs.clear()
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(12)
	if bd != null:
		s.border_color = bd
		s.set_border_width_all(bw)
	sbs[k] = s
	return s
func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = fnt
	t.default_font_size = 24
	t.set_stylebox("normal", "Button", sb(Color(0.09, 0.11, 0.24, 0.86), 12, Color(1, 0.82, 0.5, 0.35)))
	t.set_stylebox("hover", "Button", sb(Color(0.13, 0.16, 0.32, 0.9), 12, Color(1, 0.82, 0.5, 0.6)))
	t.set_stylebox("pressed", "Button", sb(Color(0.55, 0.3, 0.16, 0.95), 12, Color(1, 0.85, 0.55, 0.9)))
	t.set_stylebox("disabled", "Button", sb(Color(0.06, 0.07, 0.14, 0.6), 12, Color(1, 1, 1, 0.08)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: t.set_color(k, "Button", C.PAPER)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.6, 0.7, 0.6))
	t.set_color("font_color", "Label", C.PAPER)
	t.set_stylebox("panel", "PanelContainer", sb(Color(0.04, 0.055, 0.13, 0.84), 18, Color(1, 0.82, 0.5, 0.22)))
	t.set_stylebox("normal", "LineEdit", sb(Color(0.02, 0.03, 0.08, 0.9), 10, Color(1, 0.82, 0.5, 0.4)))
	t.set_stylebox("focus", "LineEdit", sb(Color(0.02, 0.03, 0.08, 0.0), 10, C.GOLD))
	t.set_color("font_color", "LineEdit", C.PAPER)
	t.set_stylebox("slider", "HSlider", sb(Color(1, 1, 1, 0.16), 6))
	t.set_stylebox("grabber_area", "HSlider", sb(Color(1, 0.75, 0.35, 0.75), 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(Color(1, 0.75, 0.35, 0.75), 6))
	return t

# ---------- 小零件 ----------
func lab(s: String, sz := 24, c := C.PAPER, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
func btn(s: String, f: Callable, w := 0.0, h := 58.0, sz := 26) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", sz)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		g.snd.play("tap")
		f.call())
	return b
func sel(b: Button, on: bool, c := C.GOLD) -> Button: # 选中样式
	if on:
		b.add_theme_stylebox_override("normal", sb(Color(c.r * 0.4, c.g * 0.32, c.b * 0.25, 0.95), 12, c))
		b.add_theme_stylebox_override("hover", sb(Color(c.r * 0.4, c.g * 0.32, c.b * 0.25, 0.95), 12, c))
		b.add_theme_stylebox_override("disabled", sb(Color(c.r * 0.34, c.g * 0.28, c.b * 0.22, 0.9), 12, Color(c, 0.7)))
		b.add_theme_color_override("font_disabled_color", C.PAPER)
	return b
func hb(sep := 12) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b
func vb(sep := 12) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b
func gap(n := 0.0) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if n > 0: c.custom_minimum_size = Vector2(n, n)
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c
func pan(c: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_child(c)
	return p
func scroll(c: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(c)
	return s
func head(s: String, back: Callable) -> HBoxContainer:
	var h := hb()
	h.add_child(btn("返回", back, 110, 52, 24))
	h.add_child(gap(8))
	h.add_child(lab(s, 38, C.GOLD))
	h.add_child(gap())
	return h

# ---------- 页面 ----------
func go(p: String) -> void:
	page = p
	refs.clear()
	pop()
	if box: box.queue_free()
	box = null
	dim.color = {"": Color(0, 0, 0, 0), "title": Color(0.01, 0.02, 0.06, 0.1), "result": Color(0.01, 0.02, 0.06, 0.45), "pause": Color(0.01, 0.02, 0.06, 0.55)}.get(p, Color(0.01, 0.02, 0.06, 0.5))
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE if p in ["", "title"] else Control.MOUSE_FILTER_STOP
	if p == "": return
	box = call("_p_" + p)
	root.add_child(box)
func refresh() -> void: if page != "": go(page)
func pop() -> void:
	if over: over.queue_free()
	over = null
func ask(s: String, opts: Array) -> void: # [[文字, 回调]...]
	pop()
	over = ColorRect.new()
	over.color = Color(0.01, 0.02, 0.05, 0.72)
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(over)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.add_child(c)
	var v := vb(22)
	v.custom_minimum_size.x = 560
	var l := lab(s, 26, C.PAPER, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var h := hb(16)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for o in opts:
		var f: Callable = o[1]
		h.add_child(btn(o[0], func():
			pop()
			f.call(), 170))
	v.add_child(h)
	c.add_child(pan(v))
func wait_box(s: String, cancel: Callable) -> void: ask(s, [["取消", cancel]])

func _p_title() -> Control:
	var h := hb(0)
	var v := vb(14)
	v.custom_minimum_size.x = 430
	v.add_child(gap())
	var t := lab("同心灯", 104, Color("ffe6b0"))
	t.add_theme_color_override("font_outline_color", Color(0.7, 0.25, 0.1, 0.55))
	t.add_theme_constant_override("outline_size", 14)
	v.add_child(t)
	v.add_child(lab("三个人，一盏灯。横版联机解谜冒险", 22, Color(0.92, 0.9, 1, 0.85)))
	v.add_child(gap(4))
	var n: int = mini(g.cfg.unlock, Levels.count() - 1)
	v.add_child(btn("继续  第 %d 关 · %s" % [n + 1, Levels.title(n)] if n > 0 else "开始冒险", func(): g.quick(), 430, 66, 28))
	var r := hb()
	r.add_child(btn("开房间", func(): g.open_room(), 209, 62))
	r.add_child(btn("加入朋友", func(): go("join"), 209, 62))
	v.add_child(r)
	r = hb()
	for q in [["技能", "skills"], ["玩法", "help"], ["设置", "settings"]]: r.add_child(btn(q[0], func(): go(q[1]), 135, 52, 23))
	v.add_child(r)
	v.add_child(gap())
	v.add_child(lab("%s · 版本 %s" % [g.cfg.name, C.VER], 17, Color(1, 1, 1, 0.45)))
	h.add_child(v)
	h.add_child(gap())
	return h

func _p_join() -> Control:
	g.disc.scan(g.cfg.ips)
	var v := vb(12)
	v.add_child(head("加入朋友的房间", func():
		g.disc.stop()
		go("title")))
	var h := hb(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var l := vb(10)
	l.add_child(lab("找到的房间", 24, C.GOLD))
	var li := vb(8)
	refs["rooms"] = li
	l.add_child(scroll(li))
	var mine: Array = Disc.ips()
	var vp: Array = mine.filter(func(x): return x[2])
	l.add_child(lab("我的地址：" + ("  ".join(mine.map(func(x): return "%s %s" % [x[1], x[0]])) if not mine.is_empty() else "没有网络") + ("" if not vp.is_empty() else "\n没发现蒲公英虚拟网：先打开贝锐蒲公英，确认显示已连接，再回来"), 18, Color(0.85, 0.88, 1, 0.75), true))
	var lp := pan(l)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_stretch_ratio = 1.35
	h.add_child(lp)
	var k := vb(8)
	k.add_child(lab("或者输入房主的 IP", 24, C.GOLD))
	var e := lab(ipin if ipin != "" else "172.16.", 38, C.PAPER)
	e.add_theme_stylebox_override("normal", sb(Color(0.02, 0.03, 0.08, 0.9), 10, Color(1, 0.82, 0.5, 0.4)))
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ipin == "": ipin = "172.16."
	refs["ip"] = e
	k.add_child(e)
	var gr := GridContainer.new()
	gr.columns = 3
	gr.add_theme_constant_override("h_separation", 8)
	gr.add_theme_constant_override("v_separation", 8)
	for s in ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "删"]:
		var b := btn(s, func():
			if s == "删": ipin = ipin.left(-1)
			elif ipin.length() < 15: ipin += s
			refs.ip.text = ipin, 118, 60, 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gr.add_child(b)
	k.add_child(gr)
	k.add_child(gap())
	k.add_child(btn("连接", func():
		if ipin.is_valid_ip_address(): g.join(ipin)
		else: ask("这个 IP 不完整。应该像 172.16.1.23 这样，四段数字。", [["知道了", func(): pass]]), 0, 62, 28))
	var kp := pan(k)
	kp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(kp)
	v.add_child(h)
	_rooms.call_deferred()
	return v
func _rooms() -> void:
	if page != "join" or not refs.has("rooms"): return
	var li: VBoxContainer = refs.rooms
	for c in li.get_children(): c.queue_free()
	var fd: Dictionary = g.disc.found
	for ip in fd:
		var d: Dictionary = fd[ip]
		var ok: bool = int(d.get("p", 0)) == C.PROTO
		var b := btn("%s 的房间（%d/3）  %s\n%s" % [d.get("n", "?"), int(d.get("c", 1)), ip, d.get("l", "") if ok else "版本不同，两边要装同一个版本"], func(): g.join(ip), 0, 84, 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not ok or int(d.get("c", 1)) >= 3
		li.add_child(b)
	if fd.is_empty(): li.add_child(lab("正在虚拟局域网里找房间……找不到就在右边直接输入房主的 IP", 20, Color(0.85, 0.88, 1, 0.7), true))
	var rest: Array = g.cfg.ips.filter(func(x): return not fd.has(x))
	if not rest.is_empty():
		li.add_child(lab("以前连过", 20, Color(1, 0.85, 0.5, 0.7)))
		var r := hb(8)
		for ip in rest.slice(0, 3): r.add_child(btn(ip, func(): g.join(ip), 0, 50, 20))
		li.add_child(r)

func _p_lobby() -> Control:
	var hs: bool = g.host
	var v := vb(12)
	var top := head("%s 的房间" % g.players[0].name if g.players.has(0) else "房间", func(): g.leave_ask())
	top.add_child(btn("技能", func(): go("skills"), 110, 52, 24))
	v.add_child(top)
	var h := hb(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# 左：地址和队员
	var l := vb(9)
	l.custom_minimum_size.x = 360
	if hs:
		var a: Array = Disc.ips()
		var vp: Array = a.filter(func(x): return x[2])
		if vp.is_empty():
			l.add_child(lab("没发现蒲公英虚拟网", 22, Color("ffb090")))
			l.add_child(lab("要和远处的朋友玩：两边都打开贝锐蒲公英，登进同一个组网。一个人玩可以直接开始。" + ("\n同一个 WiFi 下可以用：" + a[0][0] if not a.is_empty() else ""), 18, Color(0.85, 0.88, 1, 0.75), true))
		else:
			l.add_child(lab("让朋友输入这个 IP", 20, Color(0.85, 0.88, 1, 0.8)))
			for x in vp.slice(0, 2): l.add_child(lab(x[0], 40, C.GOLD))
	else: l.add_child(lab("已加入，等房主开始", 24, C.GOLD))
	for i in 3:
		var p = g.players.get(i)
		var row := hb(10)
		if p:
			var c: Color = C.HCOL[int(p.hero)]
			row.add_child(lab("●", 26, c))
			var nm := lab(p.name + ("（房主）" if i == 0 else "") + ("（我）" if i == g.slot else ""), 23)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.clip_text = true
			row.add_child(nm)
			var ms := lab("", 17, Color("9ff0a0"))
			row.add_child(ms)
			refs["ms%d" % i] = ms
		else: row.add_child(lab("○  空位", 23, Color(1, 1, 1, 0.35)))
		row.custom_minimum_size.y = 38
		l.add_child(row)
	l.add_child(gap())
	l.add_child(lab("我先用", 20, Color(0.85, 0.88, 1, 0.8)))
	var hr := hb(8)
	for i in 3:
		var b := sel(btn(C.HERO[i], func(): g.set_hero(i), 0, 54, 23), int(g.cfg.hero) == i, C.HCOL[i])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(b)
	l.add_child(hr)
	h.add_child(pan(l))
	# 右：选关
	var r := vb(10)
	var ct := hb(6)
	for i in 8:
		var nm: String = Levels.CH[i][0] if i < 7 else "无尽"
		var b := sel(btn(nm, func():
			chap = i
			refresh(), 0, 50, 21), chap == i)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ct.add_child(b)
	r.add_child(ct)
	if chap < 7:
		r.add_child(lab("第%s章  %s —— %s" % ["一二三四五六七"[chap], Levels.CH[chap][0], Levels.CH[chap][1]], 21, Color(1, 0.88, 0.65, 0.9)))
		var row := hb(8)
		for k in 5: row.add_child(_cell(chap * 5 + k))
		r.add_child(row)
	else:
		var n: int = int(g.cfg.endless)
		r.add_child(lab("无尽试炼：每次随机拼出来的关卡，越往后越难。最远到过第 %d 关" % (n + 1), 21, Color(1, 0.88, 0.65, 0.9), true))
		var row := hb(8)
		for k in 5:
			var i: int = [0, maxi(0, n - 10), maxi(0, n - 5), maxi(0, n - 1), n][k]
			if k > 0 and i <= [0, maxi(0, n - 10), maxi(0, n - 5), maxi(0, n - 1)][k - 1]: continue
			row.add_child(_cell(1000 + i))
		r.add_child(row)
	var o := hb(8)
	for q in [["自由", 0, "mode"], ["经典", 1, "mode"], null, ["轻松", 0, "diff"], ["普通", 1, "diff"], ["困难", 2, "diff"]]:
		if q == null:
			o.add_child(gap(14))
			continue
		var b := sel(btn(q[0], func(): g.set_room(q[2], q[1]), 0, 50, 22), int(g.room[q[2]]) == q[1])
		b.disabled = not hs
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		o.add_child(b)
	r.add_child(o)
	r.add_child(lab(["自由：每个人都能随时换三位英雄", "经典：每人一位，不能和队友重复（人不够时可以换）"][int(g.room.mode)] + "  ·  " + ["伤害低，适合第一次玩", "正常难度", "更疼，影子更结实"][int(g.room.diff)], 18, Color(0.85, 0.88, 1, 0.7)))
	r.add_child(gap())
	if hs: r.add_child(sel(btn("开始  %s" % _tl(int(g.room.level)), func(): g.start(int(g.room.level)), 0, 76, 32), true))
	else: r.add_child(lab("房主选的是：%s" % _tl(int(g.room.level)), 26, C.GOLD))
	var rp := pan(r)
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rp)
	v.add_child(h)
	return v
func _tl(i: int) -> String: return "第 %d 关 · %s" % [i + 1, Levels.title(i)] if i < 1000 else Levels.title(i)
func _cell(i: int) -> Control:
	var ok: bool = g.open_lv(i)
	var b: Dictionary = g.cfg.best.get(str(i), {})
	var s := "%s\n%s" % [str(i + 1) if i < 1000 else "∞", Levels.title(i)]
	if ok and not b.is_empty(): s += "\n%s%s" % [tm(b.t), "  ★" if b.get("s", 0) else ""]
	elif not ok: s += "\n未解锁"
	else: s += "\n "
	var e := sel(btn(s, func(): g.set_room("level", i), 0, 168, 23), int(g.room.level) == i)
	e.disabled = not ok or not g.host
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	return e
static func tm(s: float) -> String: return "%d:%02d" % [int(s) / 60, int(s) % 60]

func _p_skills() -> Control:
	var v := vb(10)
	var pt: int = g.points()
	var top := head("技能   剩余 %d 点" % pt, func(): go(g.back_page()))
	top.add_child(btn("全部退点", func():
		g.cfg.skills = []
		g.prof_changed()
		refresh(), 150, 52, 22))
	v.add_child(top)
	v.add_child(lab("灯花攒够 %d 朵得 1 点，每找到 3 张画卷残页再得 1 点。现在有灯花 %d、残页 %d。技能随时能退，换着玩。" % [g.XPP, int(g.cfg.xp), g.cfg.scr.size()], 19, Color(0.85, 0.88, 1, 0.8), true))
	var h := hb(12)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in 4:
		var l := vb(8)
		l.add_child(lab(C.HERO[k] + " " + C.NICK[k] if k < 3 else "通用", 24, C.HCOL[k] if k < 3 else C.GOLD))
		var li := vb(7)
		for id in C.SKILL:
			var s: Array = C.SKILL[id]
			if s[0] != k: continue
			var has: bool = g.cfg.skills.has(id)
			var pre: bool = s[4] == "" or g.cfg.skills.has(s[4])
			var b := sel(btn("", func(): _buy(id), 0, 96, 20), has, C.HCOL[k] if k < 3 else C.GOLD)
			b.disabled = not has and (not pre or pt < s[3])
			var c := vb(0)
			c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			c.offset_left = 12
			c.offset_right = -8
			c.offset_top = 6
			c.offset_bottom = -4
			var a := Color(1, 1, 1, 1.0 if has or not b.disabled else 0.45)
			var n1 := lab("%s%s" % [s[1], "  已学" if has else "  %d点" % s[3]], 22, C.PAPER)
			var n2 := lab(s[2] if pre else "先学「%s」" % C.SKILL[s[4]][1], 18, Color(0.85, 0.88, 1, 0.85), true)
			n1.modulate = a
			n2.modulate = a
			c.add_child(n1)
			c.add_child(n2)
			b.add_child(c)
			for q in [c, n1, n2]: q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			li.add_child(b)
		l.add_child(scroll(li))
		var p := pan(l)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(p)
	v.add_child(h)
	return v
func _buy(id: String) -> void:
	var l: Array = g.cfg.skills
	if l.has(id):
		l.erase(id) # 退点，连带后续技能
		var again := true
		while again:
			again = false
			for q in l.duplicate():
				if C.SKILL[q][4] != "" and not l.has(C.SKILL[q][4]): l.erase(q); again = true
	else:
		l.append(id)
		g.snd.play("heal")
	g.prof_changed()
	refresh()

func _p_settings() -> Control:
	var v := vb(12)
	v.add_child(head("设置", func():
		g.save()
		go(g.back_page())))
	var gr := vb(16)
	var row := func(n: String, c: Control):
		var h := hb(18)
		var l := lab(n, 24)
		l.custom_minimum_size = Vector2(190, 50)
		h.add_child(l)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(c)
		gr.add_child(h)
	var e := LineEdit.new()
	e.text = g.cfg.name
	e.max_length = 8
	e.custom_minimum_size.y = 54
	e.text_changed.connect(func(s: String):
		g.cfg.name = s.strip_edges() if s.strip_edges() != "" else "提灯人"
		g.prof_changed())
	e.text_submitted.connect(func(_s): e.release_focus())
	row.call("名字", e)
	for q in [["音乐", "vm"], ["音效", "vs"], ["按键大小", "ks"]]:
		var s := HSlider.new()
		s.min_value = 0.0 if q[1] != "ks" else 0.75
		s.max_value = 1.0 if q[1] != "ks" else 1.3
		s.step = 0.05
		s.value = g.cfg[q[1]]
		s.custom_minimum_size.y = 50
		s.value_changed.connect(func(x):
			g.cfg[q[1]] = x
			g.apply_cfg())
		row.call(q[0], s)
	var qh := hb(10)
	for i in 3:
		var b := sel(btn(["流畅", "均衡", "高清"][i], func():
			g.cfg.q = i
			g.apply_cfg()
			refresh(), 0, 52, 22), int(g.cfg.q) == i)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qh.add_child(b)
	row.call("画质", qh)
	for q in [["按键振动", "vib"], ["解锁全部关卡", "all"], ["显示帧率", "fps"]]:
		var b := sel(btn("开" if g.cfg[q[1]] else "关", func():
			g.cfg[q[1]] = not g.cfg[q[1]]
			g.apply_cfg()
			refresh(), 0, 52, 22), g.cfg[q[1]])
		row.call(q[0], b)
	v.add_child(pan(scroll(gr)))
	v.get_child(1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	return v

func _p_help() -> Control:
	var v := vb(12)
	v.add_child(head("玩法", func(): go(g.back_page())))
	var h := hb(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var T := [["画师 阿墨", "在空处画圈：变出箱子\n画一条线：变出木板，斜着也行\n按住箱子、木板拖动：隔空搬运\n按“箱”“板”：直接放在面前；从按键往外拖，放到手指那里\n画作最多 3 件，再画会顶掉最旧的\n没有武器，但箱子砸下去很疼"],
		["飞燕 小燕", "“弓”：按住拉弓，拖动瞄准，松手放箭；也可以直接按住想射的地方\n箭穿过火把会点着\n“钩”：勾住灯环、木平台、画师的木板。勾住后左右荡、上下收绳，跳跃松手\n头顶出现圆圈就是能勾"],
		["铁卫 大石", "“剑”：三连击\n“盾”：按住格挡，拖动改方向；摇杆推上把盾举过头顶，能挡落石、慢慢滑翔，队友还能站上去\n盾能弹回箭，也能反射光\n“冲”：撞碎裂墙，撞晕敌人"],
		["一起玩", "右上角头像换人，三位各有各的血\n一位倒下会自动换下一位，全倒了要等复燃或队友碰灯台\n1 到 3 人都能过所有关\n走散了：暂停里点“归队”\n联机：两边开着贝锐蒲公英、在同一组网。一人开房间，其他人加入。房主别锁屏"]]
	for i in 4:
		var l := vb(8)
		l.add_child(lab(T[i][0], 26, C.HCOL[i] if i < 3 else C.GOLD))
		l.add_child(scroll(lab(T[i][1], 22, C.PAPER, true)))
		var p := pan(l)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(p)
	v.add_child(h)
	return v

func _p_pause() -> Control:
	var c := CenterContainer.new()
	var v := vb(12)
	v.custom_minimum_size.x = 460
	var t := lab(_tl(int(g.room.level)), 28, C.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(btn("继续", func(): g.resume(), 0, 62, 28))
	v.add_child(btn("归队（回到最近的灯台）", func():
		g.resume()
		g.regroup()))
	var h := hb(10)
	for q in [["技能", "skills"], ["设置", "settings"], ["玩法", "help"]]:
		var b := btn(q[0], func(): go(q[1]), 0, 56, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	v.add_child(h)
	if g.host:
		h = hb(10)
		for q in [["重来本关", func(): g.start(int(g.room.level))], ["回房间选关", func(): g.end_game()]]:
			var b := btn(q[0], q[1], 0, 56, 24)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(b)
		v.add_child(h)
	v.add_child(btn("离开房间" if not g.solo() else "回标题", func(): g.leave_ask()))
	if g.host and not Disc.ips().is_empty(): v.add_child(lab("朋友随时可以加入：" + Disc.ips()[0][0], 19, Color(0.85, 0.88, 1, 0.75)))
	c.add_child(pan(v))
	return c

func _p_result() -> Control:
	var d: Dictionary = g.res
	var c := CenterContainer.new()
	var v := vb(12)
	v.custom_minimum_size.x = 640
	var i: int = d.idx
	var t := lab("过关", 54, C.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := lab(_tl(i), 26)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	var gr := GridContainer.new()
	gr.columns = 4
	gr.add_theme_constant_override("h_separation", 26)
	gr.add_theme_constant_override("v_separation", 8)
	for q in [["用时", tm(d.time) + (" 新纪录" if d.get("rec", false) else "")], ["灯花", "%d/%d" % [d.coin, d.coins]], ["画卷残页", "%d/%d" % [d.scroll, d.scrolls]], ["击倒影子", str(d.kills)], ["跌落", str(d.falls)], ["获得", "+%d 灯花" % d.xp]]:
		gr.add_child(lab(q[0], 21, Color(0.85, 0.88, 1, 0.75)))
		var b := lab(q[1], 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gr.add_child(b)
	v.add_child(gr)
	if g.points() > 0: v.add_child(lab("有 %d 点技能可以加" % g.points(), 21, Color("9ff0a0")))
	if i < 1000 and i % 5 == 4 and Levels.OUT[i / 5] != "": v.add_child(lab(Levels.OUT[i / 5], 22, Color("ffe0b0"), true))
	if g.host:
		var h := hb(10)
		var qs := [["重玩", func(): g.start(i)], ["技能", func(): go("skills")], ["回房间", func(): g.end_game()]]
		if i != Levels.count() - 1: qs.append(["下一关", func(): g.start(i + 1)])
		for q in qs:
			var b := btn(q[0], q[1], 0, 64, 26)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if q[0] == "下一关": sel(b, true)
			h.add_child(b)
		v.add_child(h)
	else:
		var h := hb(10)
		h.add_child(lab("等房主选下一关……", 23, C.GOLD))
		h.add_child(gap())
		h.add_child(btn("技能", func(): go("skills"), 120, 56, 24))
		v.add_child(h)
	c.add_child(pan(v))
	return c
func _p_loading() -> Control:
	var c := CenterContainer.new()
	c.add_child(lab("点灯中……", 40, C.GOLD))
	return c
func _process(_dt: float) -> void:
	if page == "lobby":
		for i in 3:
			if refs.has("ms%d" % i):
				var ms: int = g.rtt(i)
				refs["ms%d" % i].text = "%dms" % ms if ms > 0 else ""
