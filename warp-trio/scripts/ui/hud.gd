class_name Hud
extends Control
## 游戏内界面：多点触控(浮动摇杆+滑屏视角+按键)、准星、队友状态、提示、快捷沟通
signal open_pause
const PHRASES := ["3、2、1，走！", "等我一下", "我来踩按钮", "帮我开个门", "到我这边来", "你先过去", "好的", "再试一次"]
const PINGS := ["看这里", "门开这里", "站这里", "放这里"]

var g: Game
var st: Stage
var ptr := {}                 # index -> {k,o,p,t,mv}
var btn := {}                 # id -> {c,r}
var modal: Control
var joy := Vector2.ZERO
var margins := Vector4.ZERO
var touch := true
var f: Font
var t := 0.0
var aim_t := 0.0
var aim_ok := false
var ctx := ""                 # 抓取/使用/放下
var feed: Array = []          # [text,color,ttl]
var toast := ""
var toast_t := 0.0
var card_t := 0.0
var card: VBoxContainer
var count_t := -1.0
var count_n := 0
var vign: TextureRect
var hint_n := 0
var pressed := {}
var cap := false
var idle_t := 0.0

func setup(game: Game, stage: Stage) -> void:
	g = game; st = stage; f = Tags.font()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	theme = UI.theme()
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	vign = TextureRect.new(); vign.set_anchors_and_offsets_preset(PRESET_FULL_RECT); vign.mouse_filter = MOUSE_FILTER_IGNORE
	var gt := GradientTexture2D.new(); gt.width = 128; gt.height = 128; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 1.0)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 0.1, 0.05, 0)); gr.set_color(1, Color(0.9, 0.06, 0.03, 0.85)); gr.add_point(0.55, Color(1, 0.1, 0.05, 0.05))
	gt.gradient = gr; vign.texture = gt; vign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; vign.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(vign); vign.modulate.a = 0.0
	_card()
	resized.connect(_layout); _layout()
	Net.chat.connect(_chat); g.fx.connect(_fx)
	if not touch and DisplayServer.get_name() != "headless": _capture(true)

func _exit_tree() -> void:
	if Net.chat.is_connected(_chat): Net.chat.disconnect(_chat)
	if cap: _capture(false)

func _capture(v: bool) -> void:
	cap = v
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if v else Input.MOUSE_MODE_VISIBLE

func _layout() -> void:
	margins = UI.safe_margins(get_viewport())
	var s := size; var k := Settings.btn_scale
	var R := s.x - margins.z; var B := s.y - margins.w
	btn = {
		"jump": {"c": Vector2(R - 92 * k, B - 92 * k), "r": 58.0 * k},
		"a": {"c": Vector2(R - 232 * k, B - 98 * k), "r": 62.0 * k},
		"b": {"c": Vector2(R - 190 * k, B - 234 * k), "r": 62.0 * k},
		"use": {"c": Vector2(R - 72 * k, B - 218 * k), "r": 46.0 * k},
		"clear": {"c": Vector2(R - 350 * k, B - 62 * k), "r": 33.0 * k},
	}
	if Settings.left_hand:
		for b in btn: btn[b].c.x = s.x - btn[b].c.x
	var T := margins.y + 38.0
	btn["menu"] = {"c": Vector2(R - 42, T), "r": 28.0}
	btn["hint"] = {"c": Vector2(R - 110, T), "r": 28.0}
	btn["chat"] = {"c": Vector2(R - 178, T), "r": 28.0}
	btn["ping"] = {"c": Vector2(R - 246, T), "r": 28.0}
	btn["swap"] = {"c": Vector2(R - 314, T), "r": 28.0}

func _shown(b: String) -> bool:
	if b == "swap": return Net.next_free() >= 0
	return touch or b in []

# ==================== 输入 ====================
func _hit(p: Vector2) -> String:
	var best := ""; var bd := 1.0
	for b in btn:
		if not _shown(b): continue
		var d: float = p.distance_to(btn[b].c) / (btn[b].r + 12.0)
		if d < bd: bd = d; best = b
	return best

func _input(e: InputEvent) -> void:
	if modal or g.w == null: return
	if e is InputEventScreenTouch:
		if e.pressed: _down(e.index, e.position)
		else: _up(e.index, e.canceled)
	elif e is InputEventScreenDrag: _drag(e.index, e.position, e.relative)
	elif cap: _desktop(e)
	elif not touch and e is InputEventMouseButton and e.pressed: _capture(true)

func _down(i: int, p: Vector2) -> void:
	idle_t = 0.0
	var b := _hit(p)
	var left := p.x < size.x * 0.42
	if Settings.left_hand: left = p.x > size.x * 0.58
	var k := b if b != "" else ("joy" if left and p.y > size.y * 0.2 and not ptr.values().any(func(x): return x.k == "joy") else "look")
	ptr[i] = {"k": k, "o": p, "p": p, "t": t, "mv": 0.0, "long": false}
	pressed[k] = t
	match k:
		"a": _fire(0)
		"b": _fire(1)
		"jump":
			var m := g.me()
			if m: m.jump_edge = true
		"use": _use()

func _up(i: int, cancel := false) -> void:
	if not ptr.has(i): return
	var q: Dictionary = ptr[i]; ptr.erase(i)
	pressed.erase(q.k)
	if q.k == "joy": joy = Vector2.ZERO
	if cancel or q.long: return
	if q.k in ["menu", "hint", "chat", "ping", "swap", "clear"] and _hit(q.p) == q.k: _tap(q.k)

func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	if not ptr.has(i): return
	var q: Dictionary = ptr[i]
	q.p = p; q.mv += rel.length()
	if q.k == "joy":
		var d: Vector2 = p - q.o
		var R := 78.0 * Settings.btn_scale
		if d.length() > R * 1.35: q.o = p - d.normalized() * R * 1.35      # 摇杆跟手
		joy = (d / R).limit_length(1.0)
	elif q.k in ["look", "a", "b", "jump", "use"]: _look(rel * 0.0046)

func _look(d: Vector2) -> void:
	var m := g.me()
	if m == null: return
	d *= Settings.sens
	m.yaw = wrapf(m.yaw - d.x, -PI, PI)
	m.pitch = clampf(m.pitch + (d.y if Settings.invert else -d.y), -1.54, 1.54)

func _desktop(e: InputEvent) -> void:
	var m := g.me()
	if m == null: return
	if e is InputEventMouseMotion: _look(e.relative * 0.0024)
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: _fire(0)
			MOUSE_BUTTON_RIGHT: _fire(1)
			MOUSE_BUTTON_MIDDLE: g.ping(m.who, 0)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_SPACE: m.jump_edge = true
			KEY_E, KEY_F: _use()
			KEY_R: g.clear(m.who)
			KEY_T: _tap("chat")
			KEY_Z: _tap("ping")
			KEY_H: _tap("hint")
			KEY_X, KEY_TAB: _tap("swap")
			KEY_ESCAPE: _tap("menu")

func _fire(s: int) -> void:
	var m := g.me()
	if m == null or not m.alive: return
	if m.holding:
		m.hold_rot = wrapf(m.hold_rot + (PI / 4 if s == 0 else -PI / 4), -PI, PI)
		Sfx.at("tick", null)
		return
	if not g.shoot(m.who, s) and g.shot_cd[m.who] > 0.2: _toast("这面墙开不了门，要找白墙")

func _use() -> void:
	var m := g.me()
	if m and g.interact(m.who) == "" and m.alive: Sfx.at("tick", null, 0.6)

func _tap(k: String) -> void:
	Sfx.ui()
	match k:
		"menu": open_pause.emit()
		"hint": _open_hint()
		"chat": _open_chat()
		"ping": _open_ping()
		"clear":
			var m := g.me()
			if m: g.clear(m.who); _toast("已收回自己的两扇门")
		"swap":
			var n := Net.next_free()
			if n >= 0: Net.switch_to(n); _toast("切换到%s色角色" % Pal.NAMES[n])

func release_all() -> void:
	ptr = {}; pressed = {}; joy = Vector2.ZERO
	var m := g.me()
	if m: m.in_move = Vector2.ZERO; m.in_jump = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and g: release_all()

# ==================== 每帧 ====================
func _process(dt: float) -> void:
	if g == null or g.w == null or g.w.players.size() < 3: return
	t += dt; aim_t -= dt; toast_t -= dt; idle_t += dt
	var m := g.me()
	if m:
		var mv := joy
		mv.y = -mv.y
		if mv.length() > 0.88: mv = mv.normalized()
		elif mv.length() < 0.12: mv = Vector2.ZERO
		var jump := pressed.has("jump")
		if cap and modal == null:
			var kv := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
			if kv != Vector2.ZERO: mv = kv.normalized()
			jump = jump or Input.is_physical_key_pressed(KEY_SPACE)
		m.in_move = mv if modal == null else Vector2.ZERO
		m.in_jump = jump
		vign.modulate.a = lerpf(vign.modulate.a, clampf((100.0 - m.hp) / 90.0, 0.0, 1.0) if m.alive else 1.0, minf(1.0, dt * 10.0))
		if aim_t <= 0.0: aim_t = 0.1; _aim(m)
	for i in ptr:
		var q: Dictionary = ptr[i]
		if q.k == "ping" and not q.long and t - q.t > 0.45: q.long = true
	for x in feed.duplicate():
		x[2] -= dt
		if x[2] <= 0.0: feed.erase(x)
	if count_t >= 0.0:
		var n := int(count_t)
		count_t += dt
		if int(count_t) != n and int(count_t) <= 3: Sfx.at("count" if int(count_t) < 3 else "go", null)
		if count_t > 4.0: count_t = -1.0
	card_t -= dt
	card.modulate.a = clampf(card_t, 0.0, 1.0); card.visible = card_t > 0.0
	queue_redraw()

func _aim(m: Player) -> void:
	ctx = ""
	if m.holding: ctx = "放下"
	else:
		var o := m.find_grab(); var e := m.find_use()
		if e: ctx = "按下"
		elif o: ctx = "抓取"
	aim_ok = false
	if m.holding == null and m.alive:
		var tr := g.w.trace(m.eye(), m.view_dir(), 150.0, World.SOLID | World.GLASS | World.DOOR | World.FIELD, [], false)
		if tr.hit:
			var c = tr.hit.get("collider")
			if not (c and c.has_meta("field")): aim_ok = not g.w.find_spot(m.who, 0, tr.hit, m.view_dir()).is_empty()

# ==================== 绘制 ====================
func _text(p: Vector2, s: String, sz: int, c: Color, al := HORIZONTAL_ALIGNMENT_CENTER, w := 400.0) -> void:
	var o := p
	if al == HORIZONTAL_ALIGNMENT_CENTER: o.x -= w / 2.0
	elif al == HORIZONTAL_ALIGNMENT_RIGHT: o.x -= w
	draw_string_outline(f, o, s, al, w, sz, 5, Color(0, 0, 0, 0.55 * c.a))
	draw_string(f, o, s, al, w, sz, c)

func _draw() -> void:
	if g == null or g.w == null: return
	var m := g.me()
	_team()
	if m == null: return
	var c := size / 2.0
	var ga: Array = Pal.GATE[m.who]
	# 准星：左右两弧=两扇门，实心=已开
	if m.alive and card_t < 1.2:
		var r := 17.0
		for s in 2:
			var on: bool = g.w.portal(m.who, s).active
			var a0 := PI * 0.5 + 0.28 if s == 0 else -PI * 0.5 + 0.28
			draw_arc(c, r, a0, a0 + PI - 0.56, 18, Color(0, 0, 0, 0.5), 7.0 if on else 5.0, true)
			draw_arc(c, r, a0, a0 + PI - 0.56, 18, Color(ga[s], 1.0 if on else 0.6), 4.5 if on else 2.0, true)
		draw_circle(c, 3.4, Color(0, 0, 0, 0.5))
		draw_circle(c, 2.4, Color.WHITE if aim_ok or m.holding else Color(1, 1, 1, 0.35))
	if not m.alive: _text(c + Vector2(0, 60), "正在重生…", 28, Color(1, 0.85, 0.82))
	# 摇杆
	if touch:
		var jc := Vector2(margins.x + 150, size.y - margins.w - 150)
		if Settings.left_hand: jc.x = size.x - margins.z - 150
		var R := 78.0 * Settings.btn_scale
		var act := false
		for i in ptr:
			if ptr[i].k == "joy": jc = ptr[i].o; act = true
		draw_circle(jc, R, Color(0, 0, 0, 0.16 if not act else 0.22))
		draw_arc(jc, R, 0, TAU, 48, Color(1, 1, 1, 0.22 if not act else 0.42), 2.5, true)
		draw_circle(jc + joy * R, 32.0 * Settings.btn_scale, Color(1, 1, 1, 0.28 if not act else 0.5))
	for b in btn:
		if _shown(b): _btn(b, m, ga)
	if not touch:
		_text(Vector2(size.x - 20, 34), "左/右键开门  E 抓取  R 收门  T 沟通  Z 标记  H 提示  Esc 菜单", 16, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, 800)
	if ctx != "" and not touch: _text(c + Vector2(0, 52), "E  " + ctx, 20, Color(1, 1, 1, 0.9))
	if m.holding and (m.holding.kind == "prism" or m.holding.kind == "turret"):
		_text(Vector2(c.x, size.y * 0.90), "开门键可以旋转它，每次 45 度", 20, Color(1, 1, 1, 0.8))
	# 提示条
	if toast_t > 0.0: _text(Vector2(c.x, size.y * 0.30), toast, 24, Color(1, 1, 1, clampf(toast_t, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, 900)
	var y := margins.y + 118.0
	for x in feed:
		_text(Vector2(margins.x + 22, y), x[0], 21, Color(x[1].lerp(Color.WHITE, 0.45), clampf(x[2], 0, 1)), HORIZONTAL_ALIGNMENT_LEFT, 560); y += 30
	if count_t >= 0.0:
		var n := int(count_t); var fr := count_t - n
		var s: String = ["3", "2", "1", "走！"][mini(n, 3)]
		var sz := int(130 - 30 * fr)
		_text(c + Vector2(0, -90), s, sz, Color(Color(1, 0.85, 0.3) if n < 3 else UI.OK, clampf((1.0 - fr) * 2.0, 0, 1)))

func _btn(b: String, m: Player, ga: Array) -> void:
	var p: Vector2 = btn[b].c; var r: float = btn[b].r
	var dn := pressed.has(b)
	var k := 0.86 if dn else 1.0
	var hold := m.holding != null
	var col := Color(1, 1, 1)
	match b:
		"a", "b":
			var s := 0 if b == "a" else 1
			col = ga[s] if not hold else Color(0.8, 0.85, 0.9)
			draw_circle(p, r * k, Color(col.darkened(0.55), 0.42 if not dn else 0.7))
			draw_arc(p, r * k, 0, TAU, 48, Color(col, 0.95), 3.5, true)
			if hold:
				_rot_icon(p, r * 0.42, s == 0)
			else:
				var on: bool = g.w.portal(m.who, s).active
				draw_set_transform(p, 0.0, Vector2(0.62, 1.0))
				draw_arc(Vector2.ZERO, r * 0.52 * k, 0, TAU, 36, Color(col.lightened(0.25), 1.0), 6.0, true)
				if on: draw_circle(Vector2.ZERO, r * 0.40 * k, Color(col.lightened(0.35), 0.75))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"jump":
			_disc(p, r * k, dn)
			for i in 2:
				var o := Vector2(0, i * 13.0 - 8.0)
				draw_polyline([p + o + Vector2(-17, 9), p + o + Vector2(0, -8), p + o + Vector2(17, 9)], Color(1, 1, 1, 0.95 - i * 0.35), 5.0, true)
		"use":
			var hot := ctx != ""
			_disc(p, r * k, dn, Color(1.0, 0.86, 0.35) if hot else Color.WHITE, 1.0 if hot else 0.45)
			_text(p + Vector2(0, 8), ctx if hot else "互动", 21, Color(1, 1, 1, 1.0 if hot else 0.5), HORIZONTAL_ALIGNMENT_CENTER, 120)
		"clear":
			_disc(p, r * k, dn, Color.WHITE, 0.6)
			_text(p + Vector2(0, 7), "收门", 17, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 100)
		_:
			_disc(p, r * k, dn, Color.WHITE, 0.55)
			_top_icon(b, p)

func _disc(p: Vector2, r: float, dn: bool, col := Color.WHITE, a := 0.7) -> void:
	draw_circle(p, r, Color(0.05, 0.07, 0.10, 0.38) if not dn else Color(col, 0.35))
	draw_arc(p, r, 0, TAU, 40, Color(col, a), 2.5, true)

func _rot_icon(p: Vector2, r: float, ccw: bool) -> void:
	var a0 := -PI * 0.5 + (0.5 if ccw else -0.5); var sg := 1.0 if ccw else -1.0
	draw_arc(p, r, a0, a0 + sg * PI * 1.45, 28, Color.WHITE, 5.0, true)
	var e := p + Vector2(cos(a0), sin(a0)) * r
	var tn := Vector2(sin(a0), -cos(a0)) * sg
	var nn := Vector2(cos(a0), sin(a0))
	draw_colored_polygon([e + tn * 14, e + nn * 10 - tn * 3, e - nn * 10 - tn * 3], Color.WHITE)

func _top_icon(b: String, p: Vector2) -> void:
	var w := Color(1, 1, 1, 0.92)
	match b:
		"menu": for i in 3: draw_line(p + Vector2(-11, -8 + i * 8), p + Vector2(11, -8 + i * 8), w, 3.0, true)
		"hint": _text(p + Vector2(0, 9), "?", 26, w)
		"chat":
			draw_arc(p + Vector2(0, -2), 11, PI * 0.72, PI * 2.55, 24, w, 3.0, true)
			draw_polyline([p + Vector2(-8, 6), p + Vector2(-11, 14), p + Vector2(0, 9)], w, 3.0, true)
		"ping":
			draw_arc(p, 11, 0, TAU, 28, w, 2.6, true); draw_circle(p, 3.5, w)
			for i in 4:
				var d := Vector2.from_angle(i * PI / 2)
				draw_line(p + d * 8, p + d * 15, w, 2.6, true)
		"swap":
			for s in [-1.0, 1.0]:
				var o := p + Vector2(0, s * 5)
				draw_line(o + Vector2(-11, 0), o + Vector2(11, 0), w, 2.8, true)
				draw_polyline([o + Vector2(s * 5, -5), o + Vector2(s * 11, 0), o + Vector2(s * 5, 5)], w, 2.8, true)

func _team() -> void:
	var x := margins.x + 18.0; var y := margins.y + 16.0
	var ex: EExit = null
	for e in g.w.ents:
		if e is EExit: ex = e
	var mine := Net.my_char()
	for i in 3:
		var p: Player = g.w.players[i]
		var nm := Net.name_of(i)
		var wd := 58.0 + f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_style_box(UI.box(Color(0.04, 0.055, 0.075, 0.62), 17, 2 if i == mine else 0, Pal.BODY[i]), Rect2(x, y, wd, 34))
		var c := Vector2(x + 19, y + 17)
		if p.alive: draw_circle(c, 8, Pal.BODY[i])
		else:
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), UI.BAD, 3.0, true); draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), UI.BAD, 3.0, true)
		draw_string(f, Vector2(x + 34, y + 24), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 1, 1, 0.95 if Net.ctrl[i] != 0 else 0.45))
		if ex and ex.inside[i]:
			draw_polyline([Vector2(x + wd - 19, y + 17), Vector2(x + wd - 14, y + 23), Vector2(x + wd - 6, y + 11)], UI.OK, 3.5, true)
		x += wd + 8
	var info := "第 %d 关  %s" % [g.level + 1, UI.mmss(g.elapsed)]
	if g.online() and Net.humans() > 1: info += "   延迟 %d ms" % Net.ping_ms
	draw_string(f, Vector2(margins.x + 24, y + 58), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.62))

# ==================== 弹窗 ====================
func open(c: Control) -> void:
	close()
	release_all()
	modal = c; add_child(c)
	if cap: _capture(false)

func close() -> void:
	if modal: modal.queue_free(); modal = null
	if not touch and not cap and DisplayServer.get_name() != "headless": _capture(true)

func _sheet(title: String, body: Control, w := 640.0) -> void:
	var d := UI.dim_layer()
	d.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close())
	var p := PanelContainer.new(); var v := UI.col(14)
	var h := UI.row()
	h.add_child(UI.grow(UI.label(title, 26)))
	var x := UI.button("关闭", close, "", 44, 19); x.custom_minimum_size.x = 84; h.add_child(x)
	v.add_child(h); v.add_child(body); p.add_child(v)
	d.add_child(UI.center(p, w))
	open(d)

func _grid(items: Array, cb: Callable) -> GridContainer:
	var gr := GridContainer.new(); gr.columns = 2
	gr.add_theme_constant_override("h_separation", 12); gr.add_theme_constant_override("v_separation", 12)
	for i in items.size(): gr.add_child(UI.grow(UI.button(items[i], func(): close(); cb.call(i), "main" if i == 0 else "", 60)))
	return gr

func _open_chat() -> void: _sheet("说点什么", _grid(PHRASES, func(i): Net.say("@321" if i == 0 else PHRASES[i])))
func _open_ping() -> void:
	_sheet("在准星位置做标记", _grid(PINGS, func(i):
		var m := g.me()
		if m: g.ping(m.who, i)))

func _open_hint() -> void:
	var d := g.w.data
	var v := UI.col(12)
	v.add_child(UI.label(d.intro, 22, UI.TXT, true))
	for i in mini(hint_n, d.hints.size()):
		var r := UI.row(12)
		var n := UI.label("%d" % (i + 1), 22, UI.ORG); n.size_flags_vertical = SIZE_SHRINK_BEGIN; r.add_child(n)
		r.add_child(UI.grow(UI.label(d.hints[i], 21, Color(0.86, 0.9, 0.95), true))); v.add_child(r)
	if hint_n < d.hints.size():
		v.add_child(UI.button("看第 %d 条提示（共 %d 条，越往后越直白）" % [hint_n + 1, d.hints.size()], func(): hint_n += 1; _open_hint(), "main" if hint_n == 0 else ""))
	_sheet("第 %d 关  %s" % [g.level + 1, d.title], v, 760)

func _card() -> void:
	card = UI.col(6); card.set_anchors_and_offsets_preset(PRESET_CENTER); card.mouse_filter = MOUSE_FILTER_IGNORE
	card.grow_horizontal = GROW_DIRECTION_BOTH; card.grow_vertical = GROW_DIRECTION_BOTH
	var d := g.w.data
	for q in [["第 %d 关" % (g.level + 1), 24, UI.DIM], [d.title, 58, Color.WHITE], [d.intro, 24, Color(0.9, 0.93, 0.97)]]:
		var l := UI.label(q[0], q[1], q[2]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6)); l.add_theme_constant_override("outline_size", 8)
		card.add_child(l)
	add_child(card)
	card_t = 5.0

func _toast(s: String) -> void: toast = s; toast_t = 2.0

func _chat(who: int, s: String) -> void:
	if s == "@321":
		count_t = 0.0; Sfx.at("count", null)
		feed.append(["%s：3、2、1，走！" % Net.name_of(who), Pal.BODY[who], 5.0]); return
	feed.append(["%s：%s" % [Net.name_of(who), s], Pal.BODY[who], 6.0])
	if feed.size() > 5: feed.pop_front()
	Sfx.at("ping", null, 1.3, -8)

func _fx(k: String, a: Array) -> void:
	var m := g.me()
	match k:
		"checkpoint": if m and a[0] == m.who: _toast("已到达检查点")
		"die":
			var why: String = {"goo": "掉进了酸液", "laser": "被激光烧到了", "turret": "被炮塔击倒了", "orb": "碰到了光球", "crush": "被压扁了", "field": "穿过了激光栅", "void": "掉出了世界", "reset": "重新来过"}.get(a[2], "出了点意外")
			feed.append(["%s%s" % [Net.name_of(a[0]), why], Pal.BODY[a[0]], 4.0])
			if feed.size() > 5: feed.pop_front()
			if m and a[0] == m.who and touch and OS.has_feature("mobile"): Input.vibrate_handheld(120)
		"fizz_self": if m and a[0] == m.who: _toast("净化场清掉了你的门")
