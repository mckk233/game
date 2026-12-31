class_name Menu
extends CanvasLayer
## 标题、房间、选关

signal play(id: String)
var root := MarginContainer.new()
var _body: Control
var _found := {}
var _world := 1
var at_title := true

func _ready() -> void:
	layer = 4
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = Ui.theme()
	for k in ["left", "right"]:
		root.add_theme_constant_override("margin_" + k, 72)
	root.add_theme_constant_override("margin_top", 40)
	root.add_theme_constant_override("margin_bottom", 32)
	var sh := TextureRect.new() # 左侧压暗，保证文字清楚
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.set_color(0, Color(0.02, 0.03, 0.05, 0.82))
	gt.gradient.set_color(1, Color(0.02, 0.03, 0.05, 0.0))
	gt.fill_to = Vector2(0.62, 0)
	sh.texture = gt
	sh.set_anchors_preset(Control.PRESET_FULL_RECT)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sh)
	add_child(root)
	Net.roster_changed.connect(func():
		if Net.active and visible:
			lobby())
	Net.connect_failed.connect(func(r):
		if visible:
			title(r))
	Net.discovery.found.connect(func(ip, info):
		_found[ip] = info
		if _body and _body.has_meta("join"):
			join_page())
	for w in range(1, 9):
		if Levels.unlocked(w) and Levels.in_world(w).any(func(l): return not Prefs.done.has(l.id)):
			_world = w
			break

func _swap(n: Control) -> void:
	at_title = n.has_meta("title")
	Ui.clear(root)
	_body = n
	root.add_child(n)

func title(msg := "") -> void:
	var v := Ui.vbox(14)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var t := Ui.label("同行法则", 76, Color(1.0, 0.94, 0.82), true)
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	v.add_child(t)
	v.add_child(Ui.label("S Y N O D I A　　三个人，一座神殿，没有人能独自走出去", 19, Color(0.95, 0.92, 0.85, 0.85)))
	v.add_child(_gap(18))
	var h := Ui.hbox()
	h.add_child(Ui.label("名字", 20, Ui.SUB))
	var e := LineEdit.new()
	e.text = Prefs.player_name
	e.max_length = 10
	e.custom_minimum_size = Vector2(280, 52)
	e.text_changed.connect(func(x):
		if x.strip_edges() != "":
			Prefs.player_name = x.strip_edges()
			Prefs.save())
	h.add_child(e)
	v.add_child(h)
	v.add_child(Ui.button("创建房间（当主机）", func():
		var r := Net.host()
		if r != "":
			title(r)
		else:
			lobby(), 360))
	v.add_child(Ui.button("加入房间", func():
		_found = {}
		Net.discovery.scan()
		join_page(), 360))
	v.add_child(Ui.button("单人推演（一人轮流操控三个身体）", func():
		Net.start_solo()
		lobby(), 360, 19))
	if msg != "":
		v.add_child(Ui.para(msg, 18, Color(1.0, 0.7, 0.5), 620))
	v.set_meta("title", true)
	_swap(v)

func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c

func join_page(msg := "") -> void:
	var ip_txt := ""
	if _body and _body.has_meta("join"):
		ip_txt = (_body.get_meta("join") as LineEdit).text
	elif not Prefs.last_ips.is_empty():
		ip_txt = Prefs.last_ips[0]
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := Ui.vbox(12)
	v.custom_minimum_size.x = 640
	pc.add_child(v)
	v.add_child(Ui.label("加入房间", 30, Ui.GOLD, true))
	v.add_child(Ui.para("三台手机都打开蒲公英并显示在线，填主机在蒲公英里的虚拟 IP（一般是 172.16.x.x 或 10.x.x.x）。", 17, Ui.SUB, 630))
	var h := Ui.hbox()
	var e := LineEdit.new()
	e.text = ip_txt
	e.placeholder_text = "例如 172.16.0.12"
	e.custom_minimum_size = Vector2(380, 56)
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL if false else LineEdit.KEYBOARD_TYPE_DEFAULT
	h.add_child(e)
	h.add_child(Ui.button("连接", func(): _join(e.text), 150))
	v.add_child(h)
	for ip in _found:
		v.add_child(Ui.button("发现房间：%s 的房间（%d/3）　%s" % [_found[ip].get("name", "?"), int(_found[ip].get("n", 1)), ip], func(): _join(ip)))
	if _found.is_empty():
		v.add_child(Ui.label("正在搜索同一网络里的房间……", 17, Ui.SUB))
	for ip in Prefs.last_ips:
		if not _found.has(ip):
			v.add_child(Ui.button("上次连接　" + ip, func(): _join(ip), 0, 19))
	var h2 := Ui.hbox()
	h2.add_child(Ui.button("重新搜索", func():
		_found = {}
		Net.discovery.scan()
		join_page(), 160, 19))
	h2.add_child(Ui.button("返回", func():
		Net.leave()
		title(), 160, 19))
	v.add_child(h2)
	if msg != "":
		v.add_child(Ui.para(msg, 18, Color(1.0, 0.7, 0.5), 630))
	pc.set_meta("join", e)
	_swap(pc)

func _join(ip: String) -> void:
	ip = ip.strip_edges().replace("。", ".").replace("，", ".")
	if not ip.is_valid_ip_address():
		join_page("“%s”不是有效的 IP 地址" % ip)
		return
	var r := Net.join(ip)
	join_page(r if r != "" else "正在连接 %s ……" % ip)

func lobby() -> void:
	var h := Ui.hbox(28)
	var lp := PanelContainer.new()
	lp.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var l := Ui.vbox(12)
	l.custom_minimum_size.x = 300
	lp.add_child(l)
	h.add_child(lp)
	l.add_child(Ui.label("单人推演" if Net.solo else ("你的房间" if Net.is_host() else "同伴的房间"), 26, Ui.GOLD, true))
	for b in 3:
		var o: int = Net.owner_of[b]
		var r := Ui.hbox(10)
		var c := ColorRect.new()
		c.color = Color(Mats.BODY[b], 1.0 if o != 0 else 0.3)
		c.custom_minimum_size = Vector2(12, 30)
		r.add_child(c)
		var nm: String = Net.names.get(o, "") if o != 0 else ("可切换" if Net.solo else "等待加入……")
		r.add_child(Ui.label(nm + ("（你）" if o == Net.me() and o != 0 else ""), 21, Ui.TXT if o != 0 else Ui.SUB))
		l.add_child(r)
	if Net.is_host() and not Net.solo:
		l.add_child(Ui.label("告诉同伴你的 IP：", 17, Ui.SUB))
		var ips := Discovery.local_ips()
		for ip in ips:
			l.add_child(Ui.label(ip, 24, Color(0.75, 1.0, 0.92)))
		if ips.is_empty():
			l.add_child(Ui.label("没有找到局域网地址", 17, Color(1, 0.7, 0.5)))
		elif ips.size() > 1:
			l.add_child(Ui.para("有多个地址时，用蒲公英里显示的那个。", 15, Ui.SUB, 290))
		l.add_child(Ui.para("人没到齐也能开始，空着的身体可以在局内“换人”接管。", 15, Ui.SUB, 290))
	var cb := CheckButton.new()
	cb.text = "解锁全部关卡"
	cb.button_pressed = Prefs.unlock_all
	cb.focus_mode = Control.FOCUS_NONE
	cb.toggled.connect(func(x):
		Prefs.unlock_all = x
		Prefs.save()
		lobby())
	if Net.is_host():
		l.add_child(cb)
	l.add_child(Ui.button("离开", func():
		Net.leave()
		title(), 0, 19))
	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rp)
	var rv := Ui.vbox(14)
	rp.add_child(rv)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	for w in range(1, 9):
		var bt := Ui.button("%s　%s" % ["ⅠⅡⅢⅣⅤⅥⅦⅧ"[w - 1], Levels.WORLDS[w]], func():
			_world = w
			lobby(), 168, 18)
		bt.disabled = not Levels.unlocked(w)
		if w == _world:
			bt.add_theme_stylebox_override("normal", Ui.box(Color(0.36, 0.27, 0.15, 0.95), Ui.GOLD, 6, 1, 12))
		tabs.add_child(bt)
	rv.add_child(tabs)
	rv.add_child(Ui.label(Levels.WORLD_NOTES[_world], 17, Ui.SUB))
	for lv in Levels.in_world(_world):
		var dn := Prefs.done.has(lv.id)
		var bt := Ui.button("%s　%s　%s" % [lv.id, lv.title, "✓" if dn else ""], func(): play.emit(lv.id), 0, 21)
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.disabled = not Net.is_host()
		rv.add_child(bt)
	if not Net.is_host():
		rv.add_child(Ui.label("由主机选择关卡", 18, Ui.SUB))
	elif not Prefs.unlock_all and _world < 8 and not Levels.unlocked(_world + 1):
		rv.add_child(Ui.label("领会本世界的 3 关，即可进入下一个世界", 16, Ui.SUB))
	_swap(h)
