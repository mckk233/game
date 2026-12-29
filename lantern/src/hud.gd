extends Control
const Icons := preload("res://src/icons.gd")
# 触屏界面：左摇杆、右侧滑动看、按钮；全部自绘，支持多指
signal pressed(id: String)
var btns := [] # {id, c, r, t, hot}
var held := {}
var fingers := {}
var stick := Vector2.ZERO
var look := Vector2.ZERO
var stick_o := Vector2.ZERO
var stick_id := -1
var info := {}
var msgs := []
var tint := Color(0, 0, 0, 0)
var flash := 0.0
var locked := false
var ink := 0.0
var ban := ["", "", 0.0]
const AMB := Color("ffc46b")
const SEA := Color("6fe3cf")
const BAD := Color("ff6b5a")
const INK := Color(0.03, 0.06, 0.12, 0.62)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func reset() -> void:
	fingers.clear()
	held.clear()
	stick = Vector2.ZERO
	stick_id = -1

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or locked: return
	if e is InputEventScreenTouch:
		if e.pressed:
			for i in 5:
				if absf(e.position.x - (size.x * 0.5 - 132 + i * 66)) < 31 and e.position.y > size.y - 66:
					pressed.emit("sel%d" % i)
					fingers[e.index] = ""
					return
			for b in btns:
				if e.position.distance_to(b.c) < b.r * 1.15:
					fingers[e.index] = b.id
					held[b.id] = true
					pressed.emit(b.id)
					return
			if e.position.x < size.x * 0.42 and stick_id < 0:
				stick_id = e.index
				stick_o = e.position
				fingers[e.index] = "#stick"
			else: fingers[e.index] = "#look"
		else:
			var f: String = fingers.get(e.index, "")
			if f == "#stick":
				stick_id = -1
				stick = Vector2.ZERO
			fingers.erase(e.index)
			if not fingers.values().has(f): held.erase(f)
	elif e is InputEventScreenDrag:
		var f: String = fingers.get(e.index, "")
		if f == "#stick": stick = ((e.position - stick_o) / 85.0).limit_length(1.0)
		elif f == "#look": look += e.relative

func say(s: String, bad := false) -> void:
	msgs.append([s, 4.0, bad])
	if msgs.size() > 4: msgs.pop_front()

func banner(a: String, b: String) -> void: ban = [a, b, 5.0]
func _process(dt: float) -> void:
	ban[2] = maxf(0.0, ban[2] - dt)
	ink = maxf(0.0, ink - dt)
	for m in msgs: m[1] -= dt
	msgs = msgs.filter(func(m): return m[1] > 0.0)
	flash = maxf(0.0, flash - dt)
	queue_redraw()

func txt(p: Vector2, s: String, sz := 20, c := Color.WHITE, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := get_theme_default_font()
	draw_string_outline(f, p, s, al, w, sz, 5, Color(0, 0, 0, 0.6 * c.a))
	draw_string(f, p, s, al, w, sz, c)

func bar(p: Vector2, w: float, name_: String, v: float, c: Color, val := "") -> void:
	txt(p + Vector2(0, 13), name_, 16, Color(1, 1, 1, 0.9))
	var o := p + Vector2(54, 2)
	draw_rect(Rect2(o, Vector2(w, 12)), INK)
	draw_rect(Rect2(o, Vector2(w * clampf(v, 0, 1), 12)), c)
	if val != "": txt(o + Vector2(w + 8, 11), val, 15, Color(1, 1, 1, 0.85))

func _draw() -> void:
	if info.is_empty(): return
	var W := size.x
	var H := size.y
	draw_rect(Rect2(Vector2.ZERO, size), tint)
	if ink > 0.0:
		# 只有在水里被喷到才有，而且中间留出视野
		for i in 9: draw_circle(size * 0.5 + Vector2(cos(i * 0.7) * W * 0.5, sin(i * 0.7) * H * 0.55), H * 0.24, Color(0.02, 0.01, 0.04, 0.5 * minf(1.0, ink)))
	if flash > 0: draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.25, 0.15, flash * 0.5))
	# 左上：全艇状态
	draw_rect(Rect2(44, 14, 232, 144), INK)
	var y := 22.0
	for b in info.bars:
		bar(Vector2(54, y), 104, b[0], b[1], b[2], b[3])
		y += 19
	# 舱室平面图
	var o := Vector2(290, 14)
	draw_rect(Rect2(o, Vector2(264, 74)), INK)
	for i in 4:
		var r := Rect2(o + Vector2(6 + i * 64, 6), Vector2(60, 40))
		draw_rect(r, Color(0.2, 0.3, 0.34, 0.8))
		var wl: float = info.water[i] / 2.8
		if info.oxy[i] < 60.0: draw_rect(r, Color(0.75, 0.15, 0.1, 0.5 * (1.0 - info.oxy[i] / 60.0))) # 缺氧发红
		draw_rect(Rect2(r.position + Vector2(0, 40 * (1 - wl)), Vector2(60, 40 * wl)), Color(0.25, 0.65, 0.85, 0.9))
		for n in mini(6, info.leak[i]): draw_circle(r.position + Vector2(53 - n * 9, 8), 3.5, BAD) # 每个红点是一处破口
		if info.fire[i] > 0.0:
			var fh: float = 12.0 + 18.0 * info.fire[i]
			var fb: Vector2 = r.position + Vector2(30, 38)
			draw_colored_polygon(PackedVector2Array([fb + Vector2(-9, 0), fb + Vector2(-6, -fh * 0.55), fb + Vector2(-2, -fh * 0.4), fb + Vector2(1, -fh), fb + Vector2(6, -fh * 0.5), fb + Vector2(9, 0)]), Color("ff8a2a"))
		txt(r.position + Vector2(3, 37), "氧%d" % int(info.oxy[i]), 11, BAD if info.oxy[i] < 30.0 else Color(1, 1, 1, 0.6))
		if info.cond[i] < 60: draw_rect(Rect2(r.position + Vector2(4, 4), Vector2(9, 9)), AMB)
		if i < 3: draw_rect(Rect2(r.position + Vector2(60, 8), Vector2(4, 28)), Color(0, 0, 0, 0) if info.doors[i] else BAD)
		txt(r.position + Vector2(0, 58), info.rooms[i], 14, Color.WHITE, 60, HORIZONTAL_ALIGNMENT_CENTER)
	for c in info.crew:
		if not c[2]: draw_circle(o + Vector2(6 + (c[0] + 11.0) / 21.0 * 252, 26 + c[1] * 6), 5, c[3])
	# 目标
	txt(Vector2(W * 0.5 - 60, 38), info.goal, 22, AMB, W * 0.5, HORIZONTAL_ALIGNMENT_RIGHT)
	txt(Vector2(W * 0.5 - 60, 62), info.sub, 16, Color(1, 1, 1, 0.85), W * 0.5, HORIZONTAL_ALIGNMENT_RIGHT)
	# 任务追踪
	var ty := 88.0
	for q in info.track:
		txt(Vector2(W * 0.5 - 60, ty), q[0], 16, q[1], W * 0.5, HORIZONTAL_ALIGNMENT_RIGHT)
		ty += 21
	# 世界标记
	for m in info.marks:
		draw_arc(m[0], m[3], 0, TAU, 16, m[2], 2.0, true)
		if m[1] != "": txt(m[0] + Vector2(-90, -m[3] - 6), m[1], 15, m[2], 180, HORIZONTAL_ALIGNMENT_CENTER)
	# 可操作物体只有文字提示，点它不会触发任何东西
	for g in info.icons:
		if g.card:
			txt(g.s + Vector2(-130, 0), g.n, 18, g.col, 260, HORIZONTAL_ALIGNMENT_CENTER)
			txt(g.s + Vector2(-130, 19), g.d, 14, Color(1, 1, 1, 0.85), 260, HORIZONTAL_ALIGNMENT_CENTER)
		elif g.lab: txt(g.s + Vector2(-80, 0), g.n, 14, Color(1, 1, 1, 0.6), 160, HORIZONTAL_ALIGNMENT_CENTER)
	if info.helm: info.son.draw(self, Vector2(W - 150, 300), 112, info.sim, info.pos, info.yaw, info.now, info.goals, get_theme_default_font(), false)
	# 自己的状态
	bar(Vector2(W * 0.5 - 130, H - 104), 170, "生命", info.hp / 100.0, BAD if info.hp < 35 else Color("8ee07a"), info.fx)
	bar(Vector2(W * 0.5 - 130, H - 84), 170, "氧气", info.air / 100.0, BAD if info.air < 25 else SEA)
	# 快捷栏
	for i in 5:
		var q: Dictionary = info.hot[i]
		var c := Vector2(W * 0.5 - 132 + i * 66, H - 34)
		var on: bool = info.sel == i
		draw_rect(Rect2(c - Vector2(29, 29), Vector2(58, 58)), Color(0.45, 0.3, 0.12, 0.8) if on else INK)
		draw_rect(Rect2(c - Vector2(29, 29), Vector2(58, 58)), AMB if on else Color(1, 1, 1, 0.3), false, 2.5 if on else 1.5)
		if q.ic != "":
			Icons.draw(self, q.ic, c + Vector2(0, -7), 14, Color(1, 1, 1, 1.0 if q.n != 0 else 0.3))
			txt(c + Vector2(-29, 24), q.t, 12, Color(1, 1, 1, 0.9), 58, HORIZONTAL_ALIGNMENT_CENTER)
			if q.n > 1: txt(c + Vector2(2, -14), str(q.n), 13, AMB, 25, HORIZONTAL_ALIGNMENT_RIGHT)
	if info.aim:
		var c := size / 2
		draw_arc(c, 16, 0, TAU, 24, Color(1, 0.85, 0.5, 0.9), 2, true)
		draw_circle(c, 2.5, AMB)
	else: draw_circle(size / 2, 2, Color(1, 1, 1, 0.5))
	if ban[2] > 0.0:
		var al := minf(1.0, ban[2])
		draw_rect(Rect2(0, H * 0.27, W, 86), Color(0.03, 0.06, 0.12, 0.72 * al))
		txt(Vector2(0, H * 0.27 + 38), ban[0], 30, Color(AMB, al), W, HORIZONTAL_ALIGNMENT_CENTER)
		txt(Vector2(0, H * 0.27 + 68), ban[1], 18, Color(1, 1, 1, al), W, HORIZONTAL_ALIGNMENT_CENTER)
	if info.big != "":
		txt(Vector2(0, H * 0.4), info.big, 46, AMB, W, HORIZONTAL_ALIGNMENT_CENTER)
		txt(Vector2(0, H * 0.4 + 44), info.big2, 22, Color.WHITE, W, HORIZONTAL_ALIGNMENT_CENTER)
	y = 172
	for m in msgs:
		txt(Vector2(0, y), m[0], 20, Color(BAD if m[2] else Color.WHITE, clampf(m[1], 0, 1)), W, HORIZONTAL_ALIGNMENT_CENTER)
		y += 26
	# 摇杆
	var so := stick_o if stick_id >= 0 else Vector2(170, H - 150)
	draw_circle(so, 85, Color(1, 1, 1, 0.07))
	draw_arc(so, 85, 0, TAU, 40, Color(1, 1, 1, 0.3), 2, true)
	draw_circle(so + stick * 85, 34, Color(AMB, 0.55))
	for b in btns:
		var on: bool = held.has(b.id)
		var col: Color = AMB if b.get("hot", false) else Color(0.75, 0.9, 0.95)
		draw_circle(b.c, b.r, Color(col, 0.55) if on else INK)
		draw_arc(b.c, b.r, 0, TAU, 36, Color(col, 0.9), 2.5, true)
		if b.has("ic"):
			Icons.draw(self, b.ic, b.c + Vector2(0, -7), b.r * 0.42, Color.WHITE)
			txt(b.c + Vector2(-b.r, b.r - 5), b.t, 12, Color.WHITE, b.r * 2, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var ls: PackedStringArray = b.t.split("\n")
		var fs := 19 if b.r > 40 else 15
		for i in ls.size():
			txt(b.c + Vector2(-b.r, 7 + (i - (ls.size() - 1) / 2.0) * (fs + 3)), ls[i], fs, Color.WHITE, b.r * 2, HORIZONTAL_ALIGNMENT_CENTER)
		if b.get("p", 0.0) > 0.0: draw_arc(b.c, b.r + 6, -PI / 2, -PI / 2 + TAU * b.p, 40, AMB, 5, true)
