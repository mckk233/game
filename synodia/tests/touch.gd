extends SceneTree
## 触屏操作测试：只发送触摸事件，在 1-3 里走路、转头、拿起石匣、放下、开菜单、重置
## godot --headless --path synodia -s tests/touch.gd

var main: Node
var bad := 0

func _initialize() -> void:
	main = load("res://src/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()

func ok(c: bool, what: String) -> void:
	print("  ", "通过" if c else "失败", "  ", what)
	if not c:
		bad += 1

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	root.push_input(e, true)

func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	root.push_input(e, true)

func wait(t: float) -> void:
	await create_timer(t).timeout

func tap(b: String) -> void:
	var h = main.game.hud
	h._layout()
	if not h._btns.has(b):
		ok(false, "按钮不存在 " + b)
		return
	var p: Vector2 = h._btns[b].p
	touch(5, p, true)
	await wait(0.06)
	touch(5, p, false)
	await wait(0.15)

func _run() -> void:
	await wait(0.2)
	var net = root.get_node("Net")
	root.get_node("Prefs").seen = {}
	net.start_solo()
	main._play("1-3")
	await wait(0.3)
	var g = main.game
	ok(g.hud._panel != null, "首次遇到的机关弹出说明卡")
	g.hud._close()
	print("  画布 ", g.hud.pad.size)
	var p0: Vector3 = g.mover.p
	touch(0, Vector2(200, 550), true)
	await wait(0.05)
	drag(0, Vector2(200, 470), Vector2(0, -80))
	await wait(0.6)
	ok(g.mover.p.distance_to(p0) > 1.0, "左侧摇杆行走 %.2f 米" % g.mover.p.distance_to(p0))
	# 走路的同时用另一根手指转头
	var y0: float = g.yaw
	touch(1, Vector2(800, 300), true)
	await wait(0.05)
	drag(1, Vector2(900, 300), Vector2(100, 0))
	await wait(0.1)
	ok(absf(g.yaw - y0) > 0.3, "双指同时操作：边走边转头")
	touch(1, Vector2(900, 300), false)
	touch(0, Vector2(200, 470), false)
	await wait(0.2)
	var p1: Vector3 = g.mover.p
	await wait(0.2)
	ok(g.mover.p.distance_to(p1) < 0.05, "松手即停")
	# 站到石匣旁边
	var box: int = g.core.item_cell[0]
	var side: int = box - 1
	for b in 3:
		g.core.body_cell[b] = side if b == g.me else g.core.body_cell[b]
	g._trail[g.me] = [side]
	g.mover.warp(g.world, side)
	g.yaw = -PI / 2
	await wait(0.2)
	await tap("pick")
	ok(g.hold() == 0, "点“拿起”")
	await tap("place")
	ok(g.hold() == -1 and g.core.item_cell[0] == box, "点“放下”，回到原处")
	await tap("view")
	ok(g.view == 2, "点“视角”进入俯瞰")
	await tap("view")
	await tap("view")
	await tap("body")
	ok(g.me == 1, "点“换人”")
	await tap("menu")
	ok(g.hud._panel != null, "点“菜单”")
	var z: float = 0.0
	main.game.hud.back()
	ok(g.hud._panel == null, "返回键关闭面板")
	net.send_reset()
	await wait(0.2)
	ok(Array(g.core.body_cell) == Array(g.lv.spawns), "重置后三人回到起点")
	print("触屏测试：%d 项失败" % bad)
	quit(bad)
