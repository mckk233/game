class_name Hud
extends CanvasLayer
## 触屏操作层：左摇杆、右侧转头、情境按钮、连线标记

var game: Game
var pad := Control.new()
var _stick_id := -1
var _stick_o := Vector2.ZERO
var _stick_v := Vector2.ZERO
var _look_id := -1
var _look_moved := 0.0
var _touches := {}
var _pinch := 0.0
var _btns := {}
var _press := {} ## 触点 -> 按钮
var _toast := ""
var _toast_t := 0.0
var _flash := Color(0, 0, 0, 0)
var _flash_t := 0.0
var _froze := false
var _marks := []
var _panel: Control
var _key_wish := Vector2.ZERO
var _won := false
var _inl := 0.0 ## 左右安全边距
var _inr := 0.0
var _intro_t := 0.0
var _plate := Ui.box(Color(0.03, 0.04, 0.06, 0.5), Color(1, 0.9, 0.7, 0.12), 8, 1, 0)

func _ready() -> void:
	layer = 5
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.theme = Ui.theme()
	pad.draw.connect(_draw_pad)
	add_child(pad)

# ———————————————————————— 布局 ————————————————————————

func _safe() -> void:
	var w := Vector2(DisplayServer.window_get_size())
	if w.x < 1 or OS.get_name() != "Android":
		return
	var r := DisplayServer.get_display_safe_area()
	var k := pad.size.x / w.x
	_inl = maxf(0.0, r.position.x * k)
	_inr = maxf(0.0, (w.x - r.end.x) * k)

func _layout() -> void:
	_safe()
	var s := pad.size - Vector2(_inr, 0)
	var a := game.acts
	var h := game.hold()
	_btns = {}
	var main := ""
	if h != PuzzleCore.NO:
		main = "place"
	elif a.has("pick"):
		main = "pick"
	if main != "":
		_btns[main] = {"p": s - Vector2(120, 118), "r": 66.0, "t": "放下" if main == "place" else "拿起", "on": a.has(main)}
	var slots := [s - Vector2(275, 90), s - Vector2(232, 218)]
	for n in [["mount", "站上去"], ["dismount", "跳下"], ["swap", "交换"]]:
		if a.has(n[0]) and slots.size() > 0:
			_btns[n[0]] = {"p": slots.pop_front(), "r": 52.0, "t": n[1], "on": true}
	if not game.links.is_empty():
		_btns["link"] = {"p": s - Vector2(92, 262), "r": 46.0, "t": "连线", "on": _near_link() != null}
	_btns["ping"] = {"p": Vector2(s.x - 54, 210), "r": 32.0, "t": "标记", "on": true, "small": true}
	_btns["view"] = {"p": Vector2(s.x - 54, 128), "r": 32.0, "t": ["近身", "俯瞰", "身后"][[1, 2, 0].find(game.view)], "on": true, "small": true}
	_btns["menu"] = {"p": Vector2(s.x - 54, 46), "r": 32.0, "t": "菜单", "on": true, "small": true}
	_btns["hint"] = {"p": Vector2(s.x - 134, 46), "r": 32.0, "t": "启示", "on": true, "small": true}
	if Net.owner_of.has(0):
		_btns["body"] = {"p": Vector2(s.x - 214, 46), "r": 32.0, "t": "换人", "on": true, "small": true}

func _hit(p: Vector2) -> String:
	for k in _btns:
		if _btns[k].p.distance_to(p) < _btns[k].r + 10:
			return k
	return ""

func _near_link():
	var c := pad.size * 0.5
	var best = null
	var bd := 260.0
	for l in game.links:
		var s = _screen(l.p)
		if s != null and s.distance_to(c) < bd:
			bd = s.distance_to(c)
			best = l
	return best

func _screen(p: Vector3):
	if game.cam.is_position_behind(p):
		return null
	return game.cam.unproject_position(p)

# ———————————————————————— 输入 ————————————————————————

func _input(e: InputEvent) -> void:
	if _panel != null or game == null:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index, e.position)
	elif e is InputEventScreenDrag:
		_touches[e.index] = e.position
		if e.index == _stick_id:
			_stick_v = ((e.position - _stick_o) / 82.0).limit_length(1.0)
		elif e.index == _look_id:
			_look_moved += e.relative.length()
			if game.view == 2 and _touches.size() - (1 if _stick_id >= 0 else 0) >= 2:
				_do_pinch()
			else:
				game.look(e.relative)
	elif e is InputEventMouseButton and e.pressed and game.view == 2:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			game.over_zoom = maxf(0.35, game.over_zoom * 0.92)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			game.over_zoom = minf(1.4, game.over_zoom * 1.08)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		game.look(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E, KEY_SPACE: _tap("place" if game.hold() != PuzzleCore.NO else "pick")
			KEY_Q:
				for k in ["mount", "dismount", "swap"]:
					if game.acts.has(k):
						_tap(k)
						break
			KEY_F: _tap("link")
			KEY_V: _tap("view")
			KEY_G: _tap("ping")
			KEY_H: _tap("hint")
			KEY_C: _tap("body")
			KEY_ESCAPE: _tap("menu")
	if e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventScreenDrag:
		get_viewport().set_input_as_handled()

func _do_pinch() -> void:
	var p := []
	for k in _touches:
		if k != _stick_id:
			p.append(_touches[k])
	var d: float = p[0].distance_to(p[1])
	if _pinch > 0.0:
		game.over_zoom = clampf(game.over_zoom * _pinch / maxf(d, 1.0), 0.35, 1.4)
	_pinch = d

func _down(i: int, p: Vector2) -> void:
	_touches[i] = p
	_pinch = 0.0
	var b := _hit(p)
	if b != "":
		_press[i] = b
		return
	for l in game.links:
		var s = _screen(l.p)
		if s != null and s.distance_to(p) < 46:
			game.toggle_link(l)
			_press[i] = "-"
			return
	if p.x < pad.size.x * 0.42 and p.y > pad.size.y * 0.3 and _stick_id < 0:
		_stick_id = i
		_stick_o = p
		_stick_v = Vector2.ZERO
	elif _look_id < 0:
		_look_id = i
		_look_moved = 0.0

func _up(i: int, p: Vector2) -> void:
	_touches.erase(i)
	_pinch = 0.0
	if _press.has(i):
		if _press[i] != "-" and _hit(p) == _press[i]:
			_tap(_press[i])
		_press.erase(i)
	if i == _stick_id:
		_stick_id = -1
		_stick_v = Vector2.ZERO
	if i == _look_id:
		_look_id = -1

func read_input(_dt: float) -> void:
	if game.bot:
		return
	var k := Vector2(Input.get_axis(&"ui_left", &"ui_right") if false else float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	game.wish = Vector2(_stick_v.x, -_stick_v.y)
	if k != Vector2.ZERO:
		game.wish = k.normalized()
	if _panel != null and not _won:
		game.wish = Vector2.ZERO

func _tap(b: String) -> void:
	match b:
		"pick", "place", "mount", "dismount", "swap": game.do_act(b)
		"link":
			var l = _near_link()
			if l != null:
				game.toggle_link(l)
			elif not game.links.is_empty():
				toast("把画面中心对准光源、接收器或目标")
		"ping": game.ping()
		"view":
			game.view = {0: 2, 2: 1, 1: 0}[game.view]
			game.over_pan = Vector2.ZERO
			game.over_zoom = 1.0
			if game.view != 2:
				Prefs.third_person = game.view == 0
				Prefs.save()
		"menu": _menu()
		"hint": _hint()
		"body":
			var n := game.me
			for _i in 3:
				n = (n + 1) % 3
				if Net.owner_of[n] == 0:
					Net.take_body(n)
					break

# ———————————————————————— 绘制 ————————————————————————

func refresh() -> void:
	var dt := get_process_delta_time()
	_toast_t = maxf(0.0, _toast_t - dt)
	_flash_t = maxf(0.0, _flash_t - dt)
	_intro_t = maxf(0.0, _intro_t - dt)
	for m in _marks:
		m.t -= dt
	_marks = _marks.filter(func(m): return m.t > 0.0)
	_layout()
	pad.queue_redraw()

func _text(p: Vector2, t: String, sz: int, col: Color, serif := false, center := true) -> void:
	var f := Mats.serif() if serif else Mats.sans()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := p - Vector2(w * 0.5 if center else 0.0, -sz * 0.36)
	pad.draw_string_outline(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0, 0, 0, 0.6 * col.a))
	pad.draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw_pad() -> void:
	if game == null or game.world == null:
		return
	var s := pad.size
	if _froze:
		pad.draw_rect(Rect2(Vector2.ZERO, s), Color(0.35, 0.75, 0.8, 0.07))
		for i in 3:
			pad.draw_rect(Rect2(Vector2.ONE * i * 3, s - Vector2.ONE * i * 6), Color(0.5, 1.0, 0.95, 0.35 - i * 0.1), false, 3)
		_text(Vector2(s.x * 0.5, 84), "时 间 已 停", 24, Color(0.6, 1.0, 0.95), true)
	if _flash_t > 0.0:
		var k := _flash_t / 0.9
		pad.draw_rect(Rect2(Vector2.ZERO, s), Color(_flash, 0.55 * k * k))
	# 标题
	pad.draw_style_box(_plate, Rect2(14 + _inl, 12, 236, 134))
	_text(Vector2(28 + _inl, 34), "%s　%s" % [game.lv.id, game.lv.title], 24, Color(1, 0.95, 0.85, 0.9), true, false)
	for b in 3:
		var o: int = Net.owner_of[b]
		var nm: String = "你" if b == game.me else (Net.names.get(o, "") if o != 0 else "无人")
		var y := 70 + b * 27
		pad.draw_circle(Vector2(38 + _inl, y), 8, Color(Mats.BODY[b], 1.0 if o != 0 else 0.35), true, -1, true)
		var st := ""
		var h := game.core.body_hold[b]
		if h != PuzzleCore.NO:
			st = " · " + ["石匣", "干扰器", "连接器", "火种"][game.core.kind(h)]
		if game.core.body_ride[b] != PuzzleCore.NO:
			st += " · 被托起"
		_text(Vector2(56 + _inl, y), nm + st, 17, Color(0.95, 0.95, 0.95, 0.85 if o != 0 else 0.45), false, false)
	if _panel != null and not _won:
		return
	# 连线标记
	for l in game.links:
		var p = _screen(l.p)
		if p == null:
			continue
		var col: Color = l.col
		col.a = 1.0 if l.ok else 0.4
		var r := 19.0
		var dm := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
		pad.draw_colored_polygon(dm, Color(0, 0, 0, 0.35))
		if l.on:
			pad.draw_colored_polygon(dm, Color(col, 0.75 * col.a))
			if game.aim_cell != PuzzleCore.NO:
				var g = _screen(game._ghost.position + Vector3.UP * 1.5)
				if g != null:
					pad.draw_dashed_line(g, p, col, 3.0, 9.0, true, true)
		dm.append(dm[0])
		pad.draw_polyline(dm, Color.WHITE if l.on else col.lerp(Color.WHITE, 0.3), 3.0, true)
		if not l.ok:
			pad.draw_line(p + Vector2(-9, 9), p + Vector2(9, -9), Color(1, 1, 1, 0.6), 2.5, true)
	if game.view == 1 or not game.links.is_empty() and game.view != 2:
		pad.draw_circle(s * 0.5, 3.5, Color(1, 1, 1, 0.7), true, -1, true)
	if game.view == 2:
		for b in 3:
			var p = _screen(game.avatars[b].position + Vector3.UP * 0.9)
			if p != null:
				pad.draw_arc(p, 17, 0, TAU, 32, Color(0, 0, 0, 0.6), 7, true)
				pad.draw_arc(p, 17, 0, TAU, 32, Mats.BODY[b], 3.5, true)
				if b == game.me:
					pad.draw_line(p, p + Vector2(-sin(game.yaw), -cos(game.yaw)) * 27, Mats.BODY[b], 4, true)
	for m in _marks:
		var p = _screen(m.p)
		var col: Color = Mats.BODY[m.b]
		var q: Vector2
		if p == null or not Rect2(Vector2.ZERO, s).grow(-40).has_point(p):
			var v := game.cam.global_transform.affine_inverse() * (m.p as Vector3)
			var d := Vector2(v.x, -v.y).normalized() if absf(v.x) + absf(v.y) > 0.01 else Vector2.DOWN
			q = (s * 0.5 + d * 2000.0).clamp(Vector2(60, 60), s - Vector2(60, 60))
		else:
			q = p
		pad.draw_arc(q, 20 + 6 * sin(m.t * 6), 0, TAU, 32, col, 4, true)
		pad.draw_circle(q, 5, col, true, -1, true)
	# 按钮
	for k in _btns:
		var b: Dictionary = _btns[k]
		var dn := _press.values().has(k)
		var al := 1.0 if b.on else 0.4
		pad.draw_circle(b.p, b.r, Color(0.05, 0.06, 0.08, 0.55 if not dn else 0.8), true, -1, true)
		pad.draw_arc(b.p, b.r, 0, TAU, 64, Color(Ui.GOLD if b.on and not b.has("small") else Color(0.9, 0.86, 0.78), (0.9 if not b.has("small") else 0.45) * al), 2.5, true)
		_text(b.p, b.t, 16 if b.has("small") else (25 if b.r > 60 else 20), Color(1, 0.97, 0.9, al))
	# 摇杆
	var o := _stick_o if _stick_id >= 0 else Vector2(150 + _inl, s.y - 150)
	pad.draw_circle(o, 82, Color(0.05, 0.06, 0.08, 0.25), true, -1, true)
	pad.draw_arc(o, 82, 0, TAU, 64, Color(1, 1, 1, 0.25), 2, true)
	pad.draw_circle(o + _stick_v * 60, 32, Color(1, 0.95, 0.85, 0.45 if _stick_id >= 0 else 0.22), true, -1, true)
	if _toast_t > 0.0:
		_text(Vector2(s.x * 0.5, s.y * 0.74), _toast, 22, Color(1, 0.95, 0.85, minf(1.0, _toast_t * 2)))
	if game.riding():
		_text(Vector2(s.x * 0.5, s.y - 40), "你站在同伴的石匣上 · 朝任一方向推摇杆跳下", 18, Color(1, 1, 1, 0.8))
	if _intro_t > 0.0:
		var a := minf(1.0, minf(_intro_t, 6.0 - _intro_t) * 1.2)
		_text(Vector2(s.x * 0.5, s.y * 0.2), game.lv.title, 46, Color(1, 0.93, 0.78, a), true)
		_text(Vector2(s.x * 0.5, s.y * 0.2 + 46), "%s · %s" % [Levels.WORLDS[game.lv.world], game.lv.id], 18, Color(1, 1, 1, a * 0.7))

func toast(t: String) -> void:
	_toast = t
	_toast_t = 2.6

func flash(c: Color, t: String) -> void:
	_flash = c
	_flash_t = 0.9
	if t != "":
		toast(t)

func freeze(v: bool) -> void:
	_froze = v

func add_mark(b: int, p: Vector3) -> void:
	_marks.append({"b": b, "p": p, "t": 5.0})

func roster() -> void:
	pass

# ———————————————————————— 面板 ————————————————————————

func _open(w := 620.0) -> VBoxContainer:
	_close()
	_stick_id = -1
	_stick_v = Vector2.ZERO
	_look_id = -1
	_press = {}
	_touches = {}
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.theme = Ui.theme()
	add_child(cc)
	_panel = cc
	var pc := PanelContainer.new()
	cc.add_child(pc)
	var v := Ui.vbox(14)
	v.custom_minimum_size.x = w
	pc.add_child(v)
	return v

func _close() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null

func intro() -> void:
	_intro_t = 6.0
	if game.bot or OS.get_cmdline_user_args().has("--nocards"):
		return
	var fresh := []
	for k in Codex.for_level(game.lv):
		if not Prefs.seen.has(k):
			fresh.append(k)
	if fresh.is_empty():
		return
	_cards(fresh, "新的法则", func():
		for k in fresh:
			Prefs.seen[k] = true
		Prefs.save()
		_close())

func _cards(keys: Array, title: String, ok: Callable) -> void:
	var v := _open(760)
	v.add_child(Ui.label(title, 26, Ui.GOLD, true))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(760, minf(430.0, keys.size() * 118.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var l := Ui.vbox(16)
	sc.add_child(l)
	for k in keys:
		l.add_child(Ui.label(Codex.ENTRIES[k][0], 21, Ui.GOLD))
		l.add_child(Ui.para(Codex.ENTRIES[k][1], 19, Ui.TXT, 740))
	v.add_child(Ui.button("明白了", ok))

func back() -> void:
	if _panel == null:
		_menu()
	elif not _won:
		_close()

func _menu() -> void:
	var v := _open(420)
	v.add_child(Ui.label("%s　%s" % [game.lv.id, game.lv.title], 26, Ui.GOLD, true))
	v.add_child(Ui.button("继续", _close))
	v.add_child(Ui.button("重置本关（三人一起）", func():
		_close()
		Net.send_reset()))
	v.add_child(Ui.button("法则图鉴", func(): _cards(Codex.for_level(game.lv), "本关的法则", _close)))
	var h := Ui.hbox()
	h.add_child(Ui.label("转头灵敏度", 19, Ui.SUB))
	var sl := HSlider.new()
	sl.min_value = 0.3
	sl.max_value = 2.5
	sl.step = 0.05
	sl.value = Prefs.look_sens
	sl.custom_minimum_size = Vector2(240, 40)
	sl.value_changed.connect(func(x):
		Prefs.look_sens = x
		Prefs.save())
	h.add_child(sl)
	v.add_child(h)
	var hq := Ui.hbox()
	hq.add_child(Ui.label("画质", 19, Ui.SUB))
	for q in 3:
		var b := Ui.button(["流畅", "均衡", "精细"][q], func():
			Prefs.quality = q
			Prefs.save()
			game.scenery.apply_quality()
			_menu(), 104, 18)
		b.disabled = Prefs.quality == q
		hq.add_child(b)
	v.add_child(hq)
	v.add_child(Ui.button("回到选关" if Net.is_host() else "离开房间", func():
		_close()
		game.leave_requested.emit()))

func _hint() -> void:
	var v := _open(640)
	v.add_child(Ui.label("石碑", 24, Ui.GOLD, true))
	v.add_child(Ui.para(game.lv.stele, 23, Ui.TXT, 600, true))
	var b := Ui.button("我们卡住了，给一点启示", func(): pass)
	b.pressed.connect(func():
		var i := b.get_index()
		b.queue_free()
		var p := Ui.para("“%s”" % game.lv.insight, 23, Color(0.7, 1.0, 0.9), 600, true)
		v.add_child(p)
		v.move_child(p, i))
	v.add_child(b)
	v.add_child(Ui.button("继续", _close))

func win() -> void:
	_won = true
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree() or game.bot:
		return
	var v := _open(640)
	v.add_child(Ui.label("%s　已领会" % game.lv.title, 32, Ui.GOLD, true))
	v.add_child(Ui.para(game.lv.insight, 23, Ui.TXT, 600, true))
	if Net.is_host():
		var nx := Levels.next_after(game.lv.id)
		if nx != "":
			v.add_child(Ui.button("下一关 · %s" % Levels.by_id[nx].title, func(): Net.request_level.emit(nx)))
		v.add_child(Ui.button("回到选关", func(): game.leave_requested.emit()))
	else:
		v.add_child(Ui.label("等待主机选择下一关……", 19, Ui.SUB))
