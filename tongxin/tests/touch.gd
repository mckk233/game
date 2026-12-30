extends SceneTree
const C := preload("res://src/c.gd")
# 触屏端到端测试：用真实触摸事件操作（headless 也能跑）。godot --headless --fixed-fps 60 --path . -s tests/touch.gd
var m
var bad := 0
func _init() -> void: run.call_deferred()
func ok(c: bool, s: String) -> void:
	print("  ", "对" if c else "错", " ", s)
	if not c: bad += 1
func fr(n: int) -> void: for i in n: await physics_frame
func tch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)
func drg(i: int, p: Vector2, rel := Vector2.ZERO) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * p
	e.relative = rel
	Input.parse_input_event(e)
func path(i: int, pts: Array) -> void:
	tch(i, pts[0], true)
	await fr(2)
	for k in range(1, pts.size()):
		for q in 8:
			drg(i, (pts[k - 1] as Vector2).lerp(pts[k], (q + 1) / 8.0))
			await fr(1)
	tch(i, pts[-1], false)
	await fr(3)
func scr(p: Vector2) -> Vector2: return m.world.view.screen_at(p) # 世界坐标 -> 屏幕
func btn(id: String) -> Vector2: return m.hud.bp(id)
func run() -> void:
	root.size = Vector2i(2400, 1080)
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await fr(20)
	m.cfg.all = true
	m.host_room()
	m.start(0)
	await fr(20)
	while m.loading: await process_frame
	m.world.god = true
	await fr(120)
	var h = m.world.me
	var vs: Vector2 = root.get_visible_rect().size
	print("视口 ", vs)
	var x0: float = h.pos().x
	tch(0, Vector2(150, vs.y - 140), true)
	drg(0, Vector2(150 + 90, vs.y - 140))
	await fr(20)
	ok(h.pos().x > x0 + 1.0, "摇杆右推：走了 %.2f 米" % (h.pos().x - x0))
	tch(1, btn("jump"), true)
	await fr(10)
	ok(h.v.y > 4, "第二根手指按跳：v.y=%.1f" % h.v.y)
	tch(1, btn("jump"), false)
	tch(0, Vector2(240, vs.y - 140), false)
	await fr(90)
	ok(absf(h.v.x) < 0.1, "松开摇杆停下")
	m.world.act(["sw", 0])
	await fr(5)
	var p: Vector2 = h.pos() + Vector2(2.2, 2.6)
	var s := 0.8
	await path(2, [scr(p + Vector2(-s, -s)), scr(p + Vector2(-s, s)), scr(p + Vector2(s, s)), scr(p + Vector2(s, -s)), scr(p + Vector2(-s + .1, -s))])
	var box = null
	for e in m.world.ents.values(): if e.t == "box": box = e
	ok(box != null, "画圈变箱子")
	await fr(60)
	if box:
		var a: Vector2 = box.pos
		await path(3, [scr(a), scr(a + Vector2(0.2, 1.5)), scr(a + Vector2(-0.6, 2.5))])
		ok(box.pos.distance_to(a) > 1.2, "拖动箱子：移动了 %.1f 米" % box.pos.distance_to(a))
	var q: Vector2 = h.pos() + Vector2(-1.0, 3.4)
	await path(2, [scr(q), scr(q + Vector2(4, 0))])
	ok(m.world.ents.values().any(func(e): return e.t == "plank"), "画线变木板")
	# 按钮直接放
	var n0 := 0
	for e in m.world.ents.values(): if e.id >= 5000: n0 = maxi(n0, e.id)
	tch(4, btn("a"), true)
	await fr(4)
	tch(4, btn("a"), false)
	await fr(20)
	ok(m.world.ents.values().any(func(e): return e.t == "box" and e.id > n0), "点“箱”按钮放在面前")
	# 头像换人
	for k in [1, 2]:
		tch(5, m.hud.hp_(k), true)
		await fr(3)
		tch(5, m.hud.hp_(k), false)
		await fr(12)
		ok(h.hero == k, "点头像换成 %d" % k)
	tch(6, btn("b"), true)
	await fr(12)
	ok(h.shield, "按住“盾”举盾")
	tch(6, btn("b"), false)
	await fr(6)
	ok(not h.shield, "松手放下")
	m.world.act(["sw", 1])
	await fr(5)
	tch(7, scr(h.mid() + Vector2(6, 2)), true)
	await fr(30)
	ok(h.draw_ > 0.3, "按住空处拉弓 %.1f" % h.draw_)
	tch(7, scr(h.mid() + Vector2(6, 2)), false)
	await fr(4)
	ok(m.world.pj.size() > 0, "松手放箭")
	m.world.spawn({"t": "box", "x": h.pos().x + 3.0, "y": h.pos().y + 9.0, "s": 1.4, "own": 0, "r": 0.0, "m": 1.0})
	var bx = m.world.ents[m.world.nid]
	tch(8, Vector2(38, 40), true)
	await fr(3)
	tch(8, Vector2(38, 40), false)
	await fr(6)
	ok(m.ui.page == "pause" and paused, "暂停按钮")
	var by: float = C.mt(bx.body.position).y
	await fr(40)
	ok(absf(C.mt(bx.body.position).y - by) < 0.01, "暂停时东西不会掉")
	m._back()
	await fr(3)
	ok(m.ui.page == "" and not paused, "返回键继续")
	await fr(20)
	ok(C.mt(bx.body.position).y < by - 0.3, "继续后接着掉")
	print("TOUCH ", "OK" if bad == 0 else "BAD %d" % bad)
	quit(bad)
