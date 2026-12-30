extends Control
# 局内界面：多点触控按键、血量、头目血条、字幕、队友标记。电脑上可用键盘鼠标或手柄
const C := preload("res://src/c.gd")
const Levels := preload("res://src/levels.gd")
const EMO := ["来这里！", "等等我", "你先上", "拉我一把", "漂亮！", "哈哈哈"]
const KEYS := {"a": [["箱", "弓", "剑"]], "b": [["板", "钩", "盾"]], "c": [["灯", "", "冲"]]}
var g
var w = null
var on := false
var S := 1.0
var ml := 0.0
var mr := 0.0
var tt := {}
var qd := {"jp": 0, "ap": 0, "bp": 0, "cp": 0, "up": 0}
var sw := -1
var wq := []           # 世界触点的开始、结束，逐拍送给角色
var wpos := Vector2.ZERO
var stick := Vector2.ZERO
var sbase := Vector2.ZERO
var talks := []
var toasts := []
var nums := []
var bub := {}          # slot -> [文字, 剩余]
var emo := false
var boss := ""
var bossk := 1.0
var red := 0.0
var card := []         # [大字, 小字, 旁白, 时间]
var coin_t := 0.0
var coin_n := 0
var deadt := 0.0
var fnt: Font
var t := 0.0
var joyb := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fnt = load("res://assets/font.ttf")
	process_mode = Node.PROCESS_MODE_PAUSABLE
func begin(world) -> void:
	w = world
	on = true
	visible = true
	talks.clear()
	toasts.clear()
	nums.clear()
	bub.clear()
	boss = ""
	red = 0
	coin_n = 0
	emo = false
	clear()
func end() -> void:
	on = false
	visible = false
	w = null
	clear()
func clear() -> void:
	tt.clear()
	wq.clear()
	stick = Vector2.ZERO
	sw = -1
	for k in qd: qd[k] = 0
func toast(s: String) -> void:
	toasts.append([s, 3.2])
	if toasts.size() > 3: toasts.pop_front()

# ---------- 布局 ----------
func bp(k: String) -> Vector2:
	var o := Vector2(size.x - mr, size.y)
	match k:
		"jump": return o - Vector2(108, 104) * S
		"a": return o - Vector2(262, 88) * S
		"b": return o - Vector2(232, 226) * S
		"c": return o - Vector2(84, 250) * S
		"use": return o - Vector2(385, 178) * S
	return Vector2.ZERO
func br(k: String) -> float: return {"jump": 68.0, "a": 58.0, "b": 52.0, "c": 47.0, "use": 48.0}[k] * S
func hp_(i: int) -> Vector2: return Vector2(size.x - mr - 52 - (2 - i) * 90, 58)
func lab(k: String) -> String:
	var h = w.me
	if k == "jump": return "跳"
	if k == "use":
		if h.use_e == null: return ""
		return "转" if h.use_e.t == "mirror" else "拉"
	if k == "c" and h.hero == 0 and not h.sk("lamp"): return ""
	return KEYS[k][0][h.hero]
func hit(p: Vector2) -> String:
	for k in ["jump", "a", "b", "c", "use"]:
		if lab(k) != "" and p.distance_to(bp(k)) < br(k) * 1.18: return k
	return ""

# ---------- 触控 ----------
func _input(ev: InputEvent) -> void:
	if not on or w == null or w.me == null or g.modal(): return
	if ev is InputEventScreenTouch:
		if ev.pressed: _down(ev.index, ev.position)
		else: _up(ev.index, ev.position)
	elif ev is InputEventScreenDrag: _drag(ev.index, ev.position)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_SPACE, KEY_W, KEY_UP: qd.jp = 1
			KEY_J: qd.ap = 1
			KEY_K: qd.bp = 1
			KEY_L: qd.cp = 1
			KEY_E, KEY_F: qd.up = 1
			KEY_1, KEY_2, KEY_3: sw = ev.physical_keycode - KEY_1
			KEY_ESCAPE: g.pause()
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_A: qd.jp = 1
			JOY_BUTTON_X: qd.ap = 1
			JOY_BUTTON_B: qd.bp = 1
			JOY_BUTTON_Y: qd.cp = 1
			JOY_BUTTON_DPAD_UP: qd.up = 1
			JOY_BUTTON_LEFT_SHOULDER: sw = _next(-1)
			JOY_BUTTON_RIGHT_SHOULDER: sw = _next(1)
			JOY_BUTTON_START: g.pause()
func _next(d: int) -> int:
	var h = w.me
	for i in [1, 2]:
		var k := posmod(h.hero + d * i, 3)
		if h.hps[k] > 0: return k
	return -1
func _down(i: int, p: Vector2) -> void:
	if p.distance_to(Vector2(ml + 38, 40)) < 40:
		g.pause()
		return
	if emo:
		for k in EMO.size():
			if _er(k).has_point(p): g.emote(k)
		emo = false
		tt[i] = {"r": "ui", "p": p}
		return
	if multi() and p.distance_to(_ep()) < 40:
		emo = true
		tt[i] = {"r": "ui", "p": p}
		return
	for k in 3:
		if p.distance_to(hp_(k)) < 44:
			sw = k
			tt[i] = {"r": "ui", "p": p}
			return
	var k := hit(p)
	if k != "":
		tt[i] = {"r": k, "p": p, "p0": p, "t": t}
		if k == "jump": qd.jp = 1
		elif k == "use": qd.up = 1
		elif k == "c": qd.cp = 1
		elif w.me.hero != 0: qd[k + "p"] = 1
		if g.cfg.vib: Input.vibrate_handheld(8)
		return
	var has := tt.values().any(func(x): return x.r == "stick")
	if p.x < size.x * 0.36 and p.y > size.y * 0.28 and not has:
		tt[i] = {"r": "stick", "p": p}
		sbase = Vector2(maxf(p.x, ml + 70 * S), minf(p.y, size.y - 70 * S))
		_drag(i, p)
		return
	if tt.values().any(func(x): return x.r == "world"): return
	tt[i] = {"r": "world", "p": p}
	wpos = p
	wq.append([1, p])
func _drag(i: int, p: Vector2) -> void:
	if not tt.has(i): return
	tt[i].p = p
	match tt[i].r:
		"stick":
			var d: Vector2 = p - sbase
			var R := 78.0 * S
			if d.length() > R * 1.5: sbase = p - d.normalized() * R * 1.5
			var v := (d / R).limit_length(1.0)
			var l := v.length()
			stick = Vector2.ZERO if l < 0.16 else v.normalized() * clampf((l - 0.16) / 0.6, 0, 1)
			stick.y = -stick.y
		"world": wpos = p
func _up(i: int, p: Vector2) -> void:
	if not tt.has(i): return
	var d: Dictionary = tt[i]
	tt.erase(i)
	match d.r:
		"stick": stick = Vector2.ZERO
		"world": wq.append([3, p])
		"a", "b":
			if w.me.hero == 0:
				if p.distance_to(bp(d.r)) > br(d.r) * 1.6: # 从按钮拖出来，放到手指处
					var q: Vector2 = w.view.world_at(p)
					if d.r == "a": w.act(["box", q.x, q.y, 1.4])
					else:
						var L := 4.5 if w.me.sk("long") else 3.5
						w.act(["plank", q.x - L, q.y, q.x + L, q.y])
					w.me.cast = 0.4
				else: qd[d.r + "p"] = 1
func _held(k: String): return tt.values().filter(func(x): return x.r == k)
func _key(a: Array) -> bool: return a.any(func(k): return Input.is_physical_key_pressed(k))
func feed(h) -> void: # 每个物理拍调用一次，把输入写进角色
	var p: Dictionary = h.pad
	var mv := stick
	var kx := float(_key([KEY_D, KEY_RIGHT])) - float(_key([KEY_A, KEY_LEFT]))
	var ky := float(_key([KEY_W, KEY_UP])) - float(_key([KEY_S, KEY_DOWN]))
	if kx != 0 or ky != 0: mv = Vector2(kx, ky)
	var jl := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	var jr := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if jl.length() > 0.22: mv = jl
	var off: bool = g.modal()
	p.mx = 0.0 if off else mv.x
	p.my = 0.0 if off else mv.y
	p.j = not off and (not _held("jump").is_empty() or _key([KEY_SPACE, KEY_W, KEY_UP]) or Input.is_joy_button_pressed(0, JOY_BUTTON_A))
	p.a = not off and h.hero != 0 and (not _held("a").is_empty() or _key([KEY_J]) or Input.is_joy_button_pressed(0, JOY_BUTTON_X))
	p.b = not off and h.hero != 0 and (not _held("b").is_empty() or _key([KEY_K]) or Input.is_joy_button_pressed(0, JOY_BUTTON_B))
	p.aa = Vector2.ZERO
	p.ba = Vector2.ZERO
	for k in ["a", "b"]:
		for x in _held(k):
			var v: Vector2 = x.p - bp(k)
			if v.length() > 34 * S: p[k + "a"] = Vector2(v.x, -v.y).normalized()
		if jr.length() > 0.4 and p[k]: p[k + "a"] = jr.normalized()
	for k in qd:
		p[k] = qd[k] == 1 and not off
		qd[k] = 0
	p.sw = -1 if off else sw
	sw = -1
	if off: wq.clear()
	if not wq.is_empty():
		var e: Array = wq.pop_front()
		p.wt = e[0]
		p.wp = w.view.world_at(e[1])
	elif not _held("world").is_empty():
		p.wt = 2
		p.wp = w.view.world_at(wpos)
	else: p.wt = 3 if int(p.get("wt", 0)) == 2 else 0
static func pad0() -> Dictionary: return {"mx": 0.0, "my": 0.0, "j": false, "jp": false, "a": false, "ap": false, "aa": Vector2.ZERO, "b": false, "bp": false, "ba": Vector2.ZERO, "cp": false, "up": false, "sw": -1, "wt": 0, "wp": Vector2.ZERO}

# ---------- 画 ----------
func multi() -> bool: return w != null and w.heroes.size() > 1
func _ep() -> Vector2: return Vector2(size.x - mr - 40, 142)
func _er(k: int) -> Rect2: return Rect2(size.x - mr - 330 + (k % 2) * 160, 176 + (k / 2) * 58, 150, 48)
func _process(dt: float) -> void:
	if not on: return
	t += dt
	for a in toasts: a[1] -= dt
	toasts = toasts.filter(func(a): return a[1] > 0)
	for a in nums: a[2] -= dt
	nums = nums.filter(func(a): return a[2] > 0)
	for k in bub.keys():
		bub[k][1] -= dt
		if bub[k][1] <= 0: bub.erase(k)
	if not talks.is_empty():
		talks[0].t -= dt
		if talks[0].t <= 0: talks.pop_front()
	if not card.is_empty():
		card[3] -= dt
		if card[3] <= 0: card = []
	red = move_toward(red, 0, dt * 2.2)
	coin_t = move_toward(coin_t, 0, dt)
	if w and w.xp != coin_n:
		coin_n = w.xp
		coin_t = 2.5
	if w and w.me: deadt = deadt + dt if w.me.dead else 0.0
	queue_redraw()
func _txt(p: Vector2, s: String, sz: int, c: Color, al := HORIZONTAL_ALIGNMENT_CENTER, wd := 400.0, ol := 5) -> void:
	var o := p + Vector2(-wd / 2 if al == HORIZONTAL_ALIGNMENT_CENTER else (-wd if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0), sz * 0.36)
	draw_string_outline(fnt, o, s, al, wd, sz, ol, Color(0.02, 0.03, 0.08, 0.75 * c.a))
	draw_string(fnt, o, s, al, wd, sz, c)
func _btn(k: String, col: Color, held: bool, cd := 0.0) -> void:
	var p := bp(k)
	var r := br(k)
	draw_circle(p, r, Color(0.03, 0.05, 0.12, 0.5 if not held else 0.7), true, -1, true)
	draw_circle(p, r * 0.92, Color(col, 0.10 if not held else 0.38), true, -1, true)
	draw_arc(p, r - 2, 0, TAU, 48, Color(col, 0.75 if not held else 1.0), 3.0, true)
	draw_arc(p, r - 9 * S, -0.6, 1.2, 14, Color(col, 0.35), 2.0, true)
	if cd > 0: draw_arc(p, r - 6, -PI / 2, -PI / 2 + TAU * cd, 40, Color(1, 1, 1, 0.65), 6.0, true)
	_txt(p, lab(k), int(r * 0.82), Color(1, 0.97, 0.9, 0.95 if cd <= 0 else 0.45))
func _bar(p: Vector2, sz: Vector2, k: float, c: Color) -> void:
	draw_rect(Rect2(p, sz), Color(0.02, 0.03, 0.08, 0.6))
	if k > 0: draw_rect(Rect2(p + Vector2.ONE, Vector2((sz.x - 2) * clampf(k, 0, 1), sz.y - 2)), c)
func _draw() -> void:
	if not on or w == null or w.me == null: return
	var h = w.me
	var W := size.x
	var H := size.y
	var hc: Color = C.HCOL[h.hero]
	if red > 0:
		for i in 5: draw_rect(Rect2(i * 9, i * 9, W - i * 18, H - i * 18), Color(0.9, 0.15, 0.1, red * 0.16), false, 10)
	# 世界里的字
	for o in w.heroes.values():
		var p: Vector2 = w.view.screen_at(o.pos() + Vector2(0, 1.95))
		if o != h:
			if p.x < 30 + ml or p.x > W - 30 - mr or p.y < 30 or p.y > H - 30:
				var c := Vector2(clampf(p.x, 50 + ml, W - 50 - mr), clampf(p.y, 120, H - 60))
				var d := (p - c).normalized()
				draw_colored_polygon(PackedVector2Array([c + d * 24, c + d.orthogonal() * 13, c - d.orthogonal() * 13]), C.HCOL[o.hero])
				_txt(c - d * 22, o.nick, 18, Color(C.HCOL[o.hero], 0.95), HORIZONTAL_ALIGNMENT_CENTER, 200)
			else: _txt(p, o.nick + ("（灯灭了）" if o.dead else ""), 18, Color(C.HCOL[o.hero], 0.9), HORIZONTAL_ALIGNMENT_CENTER, 260)
		if bub.has(o.slot):
			var s: String = bub[o.slot][0]
			var q := Vector2(clampf(p.x, 100, W - 100), clampf(p.y, 90, H - 80)) - Vector2(0, 36)
			var ws := fnt.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 32
			draw_style_box(g.ui.sb(Color(1, 0.96, 0.86, 0.95), 14), Rect2(q - Vector2(ws / 2, 20), Vector2(ws, 40)))
			draw_string(fnt, q + Vector2(-ws / 2, 9), s, HORIZONTAL_ALIGNMENT_CENTER, ws, 24, Color("2a2030"))
	for a in nums:
		var k: float = a[2] / 0.8
		_txt(w.view.screen_at(a[0] + Vector2(0, (1 - k) * 1.2)), a[1], int(22 + 10 * k), Color(1, 0.9, 0.5, minf(1, k * 2)))
	# 摇杆
	var act := not _held("stick").is_empty()
	var sc := sbase if act else Vector2(ml + 150 * S, H - 140 * S)
	draw_circle(sc, 84 * S, Color(0.03, 0.05, 0.12, 0.36), true, -1, true)
	draw_arc(sc, 84 * S, 0, TAU, 48, Color(1, 0.95, 0.8, 0.45 if act else 0.25), 3, true)
	draw_circle(sc + Vector2(stick.x, -stick.y) * 58 * S, 36 * S, Color(1, 0.93, 0.78, 0.55 if act else 0.28), true, -1, true)
	# 按键
	if not h.dead:
		_btn("jump", Color("ffe9c0"), not _held("jump").is_empty())
		_btn("a", hc, not _held("a").is_empty())
		_btn("b", hc, not _held("b").is_empty() or h.hook)
		if lab("c") != "": _btn("c", hc, not _held("c").is_empty(), clampf(h.rush_cd / 1.3, 0, 1) if h.hero == 2 else 0.0)
		if h.use_e != null: _btn("use", C.GOLD, false)
		for k in ["a", "b"]:
			for x in _held(k):
				if h.hero == 0 and x.p.distance_to(bp(k)) > br(k) * 1.6: # 拖出来放置的预览
					var q: Vector2 = w.view.world_at(x.p)
					var e := Vector2(0.7, 0.7) if k == "a" else Vector2(4.5 if h.sk("long") else 3.5, 0.15)
					var a0: Vector2 = w.view.screen_at(q + Vector2(-e.x, e.y))
					var a1: Vector2 = w.view.screen_at(q + Vector2(e.x, -e.y))
					var ok: bool = q.distance_to(h.mid()) < 13
					draw_rect(Rect2(a0, a1 - a0), Color(0.45, 0.9, 1, 0.3) if ok else Color(1, 0.3, 0.2, 0.3))
					draw_rect(Rect2(a0, a1 - a0), Color(0.6, 0.95, 1, 0.9) if ok else Color(1, 0.4, 0.3, 0.9), false, 3)
				elif h.hero > 0 and x.p.distance_to(bp(k)) > 34 * S: draw_line(bp(k), x.p, Color(hc, 0.6), 4, true)
	# 三位英雄
	for i in 3:
		var p := hp_(i)
		var cur: bool = i == h.hero
		var r := 37.0 if cur else 31.0
		var al: float = h.hps[i] / h.mhp()
		var c: Color = C.HCOL[i] if al > 0 else Color(0.4, 0.4, 0.45)
		draw_circle(p, r, Color(0.03, 0.05, 0.12, 0.7), true, -1, true)
		draw_circle(p, r - 5, Color(c, 0.45 if cur else 0.2), true, -1, true)
		draw_arc(p, r - 2, 0, TAU, 40, Color(1, 1, 1, 0.16), 4, true)
		if al > 0: draw_arc(p, r - 2, -PI / 2, -PI / 2 + TAU * al, 40, c if al > 0.3 else Color("ff5040"), 5, true)
		_txt(p, C.NICK[i][1], 30 if cur else 25, Color(1, 0.97, 0.9, 1.0 if al > 0 else 0.35))
	# 左上：暂停、队伍
	var pc := Vector2(ml + 38, 40)
	draw_circle(pc, 26, Color(0.03, 0.05, 0.12, 0.6), true, -1, true)
	for k in [-1, 1]: draw_rect(Rect2(pc + Vector2(k * 7 - 3, -10), Vector2(6, 20)), Color(1, 0.95, 0.85, 0.85))
	var y := 14.0
	if multi():
		for o in w.heroes.values():
			_txt(Vector2(ml + 78, y + 9), o.nick, 19, Color(C.HCOL[o.hero], 1.0 if not o.dead else 0.5), HORIZONTAL_ALIGNMENT_LEFT, 110)
			for i in 3: _bar(Vector2(ml + 180 + i * 34, y + 3), Vector2(31, 11), o.hps[i] / o.mhp(), C.HCOL[i])
			var ms: int = g.rtt(o.slot)
			if ms > 0: _txt(Vector2(ml + 290, y + 9), "%dms" % ms, 15, Color("9ff0a0") if ms < 80 else (Color("ffe08a") if ms < 180 else Color("ff8a70")), HORIZONTAL_ALIGNMENT_LEFT, 80, 3)
			y += 26
		var ep := _ep()
		draw_circle(ep, 25, Color(0.03, 0.05, 0.12, 0.6), true, -1, true)
		draw_arc(ep, 24, 0, TAU, 32, Color(1, 0.95, 0.8, 0.4), 2, true)
		_txt(ep, "喊", 24, Color(1, 0.95, 0.85, 0.95))
		if emo:
			for k in EMO.size():
				draw_style_box(g.ui.sb(Color(0.04, 0.06, 0.14, 0.88), 12, C.GOLD), _er(k))
				_txt(_er(k).get_center(), EMO[k], 24, C.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 150)
	else: y = 40
	if coin_t > 0 or w.got.size() > 0: _txt(Vector2(ml + 78, y + 10), "灯花 %d%s" % [w.xp, "  残页 %d/%d" % [w.got.size(), w.L.secrets] if w.got.size() > 0 else ""], 20, Color(1, 0.85, 0.5, 0.95), HORIZONTAL_ALIGNMENT_LEFT, 300)
	# 头目
	var top := 28.0
	if boss != "":
		var e = w.ents.get(w.bossid)
		if e:
			bossk = lerpf(bossk, clampf(e.hp / e.mhp, 0, 1), 0.12)
			var bw := minf(560, W - 620)
			_txt(Vector2(W / 2, 24), Levels.BNAME.get(boss, ""), 26, Color("ffd0b0"))
			_bar(Vector2(W / 2 - bw / 2, 44), Vector2(bw, 14), bossk, Color("e2503a"))
			top = 78.0
	# 字幕
	if not talks.is_empty():
		var a: Dictionary = talks[0]
		var al := clampf(minf(a.t, a.t0 - a.t) * 5, 0, 1)
		var bw := minf(680, W - 600)
		var ts := fnt.get_multiline_string_size(a.s, HORIZONTAL_ALIGNMENT_LEFT, bw - 40 - (70 if a.who >= 0 else 0), 24)
		var bh := maxf(54, ts.y + 24)
		if a.who < 0: bw = ts.x + 44
		var x0 := (W - bw) / 2
		draw_style_box(g.ui.sb(Color(0.03, 0.05, 0.12, 0.78 * al), 14, Color(1, 0.85, 0.5, 0.5 * al) if a.who < 0 else Color(C.HCOL[a.who], 0.6 * al)), Rect2(x0, top, bw, bh))
		var tx := x0 + 22
		if a.who >= 0:
			var c := Vector2(x0 + 40, top + bh / 2)
			draw_circle(c, 23, Color(C.HCOL[a.who], 0.4 * al), true, -1, true)
			_txt(c, C.NICK[a.who][1], 26, Color(1, 0.97, 0.9, al))
			tx = x0 + 76
		draw_multiline_string(fnt, Vector2(tx, top + (bh - ts.y) / 2 + 20), a.s, HORIZONTAL_ALIGNMENT_LEFT, bw - 40 - (70 if a.who >= 0 else 0), 24, -1, Color(1, 0.96, 0.86, al))
		top += bh + 8
	for a in toasts:
		_txt(Vector2(W / 2, top + 16), a[0], 22, Color(1, 0.88, 0.6, clampf(a[1] * 2, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, 700)
		top += 30
	if h.dead:
		_txt(Vector2(W / 2, H * 0.42), "灯灭了", 54, Color(1, 0.8, 0.6, 0.95))
		var left := (9.0 / (2.0 if h.sk("soul") else 1.0)) - deadt
		_txt(Vector2(W / 2, H * 0.42 + 48), "%d 秒后在灯台复燃，队友碰到灯台也能立刻点亮你" % maxi(1, ceili(left)) if w.heroes.values().any(func(o): return not o.dead and not o.off) else "正在回到灯台……", 24, C.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 800)
	if not card.is_empty():
		var al := clampf(minf(card[3], 5.0 - card[3]) * 1.6, 0, 1)
		draw_rect(Rect2(0, H * 0.3, W, H * 0.36), Color(0.02, 0.03, 0.08, 0.55 * al))
		_txt(Vector2(W / 2, H * 0.36), card[1], 24, Color(1, 0.8, 0.5, al), HORIZONTAL_ALIGNMENT_CENTER, 900)
		_txt(Vector2(W / 2, H * 0.45), card[0], 58, Color(1, 0.95, 0.84, al), HORIZONTAL_ALIGNMENT_CENTER, 1100)
		_txt(Vector2(W / 2, H * 0.57), card[2], 24, Color(0.85, 0.86, 0.95, al), HORIZONTAL_ALIGNMENT_CENTER, W - 80)
