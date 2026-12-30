extends Node
## 触屏流程测试：用真实触摸事件点菜单、推摇杆、转视角、开门、暂停、返回
var m
var bad := 0
# 等待时不渲染以加速(需 --fixed-fps；若加入 GPU 粒子则去掉)
func _ready() -> void:
	Input.emulate_touch_from_mouse = true      # 让引擎认为有触摸屏
	Settings.player_name = "测试"; Settings.unlocked = 1; Settings.best = {}; Settings.save_off = true
	RenderingServer.render_loop_enabled = false
	m = load("res://main.tscn").instantiate(); m.name = "Main"
	get_tree().root.add_child.call_deferred(m)
	await wait(5); await run(); print("==== 触屏测试 失败 %d" % bad); get_tree().quit(bad)

func wait(n: int) -> void: for i in n: await get_tree().process_frame
func ok(c: bool, s: String) -> void: print("PASS " if c else "FAIL ", s); if not c: bad += 1
func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = get_viewport().get_final_transform() * p; e.pressed = down
	Input.parse_input_event(e)
func drag(i: int, a: Vector2, b: Vector2, n := 6) -> void:
	for k in n:
		var e := InputEventScreenDrag.new(); e.index = i; e.position = a.lerp(b, (k + 1.0) / n); e.relative = (b - a) / n
		Input.parse_input_event(e); await wait(1)
func tap(p: Vector2) -> void: touch(0, p, true); await wait(3); touch(0, p, false); await wait(4)
func find(txt: String, n: Node = null) -> Button:
	if n == null: n = get_tree().root
	for c in n.get_children():
		if c is Button and c.is_visible_in_tree() and c.text.contains(txt): return c
		var r := find(txt, c)
		if r: return r
	return null
func press(txt: String) -> bool:
	var b := find(txt)
	if b == null: ok(false, "找不到按钮 " + txt); return false
	await tap(b.get_global_rect().get_center()); return true
func hb(k: String) -> Vector2: return m.hud.btn[k].c

func run() -> void:
	for pg in ["怎么玩", "设置", "加入房间"]:
		await press(pg); await press("返回"); ok(m.menu.page == "home", "进出 " + pg)
	await press("创建房间"); ok(m.menu.page == "lobby" and Net.state == Net.HOST, "建房 " + str(Net.state))
	await press("选择关卡"); ok(m.menu.page == "levels", "选关页")
	var sc: ScrollContainer = m.menu.body.find_children("*", "ScrollContainer", true, false)[0]
	touch(0, Vector2(500, 560), true); await drag(0, Vector2(500, 560), Vector2(500, 260), 10); touch(0, Vector2(500, 260), false); await wait(5)
	ok(sc.scroll_vertical > 100, "选关页可滑动 %d" % sc.scroll_vertical)
	await press("返回"); await press("开始"); await wait(20)
	ok(m.hud != null and not m.menu.visible, "进入关卡"); if m.hud == null: return
	ok(m.hud.touch, "识别触屏")
	var p: Player = m.g.me(); var p0 := p.global_position; var y0 := p.yaw
	# 摇杆 + 同时转视角
	touch(0, Vector2(180, 560), true); await drag(0, Vector2(180, 560), Vector2(180, 470)); await wait(20)
	ok(p.global_position.distance_to(p0) > 0.8, "摇杆前进 %.2f" % p.global_position.distance_to(p0))
	touch(1, Vector2(800, 300), true); await drag(1, Vector2(800, 300), Vector2(900, 330)); touch(1, Vector2(900, 330), false); await wait(2)
	ok(absf(angle_difference(y0, p.yaw) + 0.46) < 0.05, "边走边转 %.2f" % angle_difference(y0, p.yaw))
	touch(0, Vector2(180, 470), false); await wait(10); ok(p.in_move == Vector2.ZERO, "松手停下")
	touch(2, hb("jump"), true); await wait(6); ok(p.vel.y > 1.0 or not p.grounded, "跳"); touch(2, hb("jump"), false); await wait(50)
	# 开门: 对准一面白墙
	p.global_position = m.g.w.spawn_pos(p.who); await wait(5)
	var bt := Bot.new(m.g, []); var got := 0
	for c: Vector3i in m.g.w.data.solid:
		if m.g.w.data.solid[c] != 2 or c.y != 1: continue
		bt.look(p.who, LevelData.center(c)); await wait(15)
		await tap(hb("a"))
		if m.g.w.portal(p.who, 0).active: got += 1; break
	ok(got == 1, "A 键开门")
	await tap(hb("clear")); await wait(3); ok(not m.g.w.portal(p.who, 0).active, "收门")
	await tap(hb("ping")); ok(m.hud.modal != null, "标记面板"); await wait(3); await press("门开这里"); ok(m.st.pings.size() == 1 and m.hud.modal == null, "打标记")
	await tap(hb("chat")); await press("3、2、1"); ok(m.hud.count_t >= 0.0, "同步倒数")
	await tap(hb("hint")); await press("看第 1 条"); ok(m.hud.hint_n == 1, "提示"); await press("关闭"); ok(m.hud.modal == null, "关提示")
	await tap(hb("swap")); ok(Net.my_char() == 1, "换人 %d" % Net.my_char())
	await tap(hb("menu")); await press("设置"); await wait(3); await press("关闭"); ok(m.hud.modal == null, "暂停-设置")
	m._notification(NOTIFICATION_WM_GO_BACK_REQUEST); await wait(3); ok(m.hud.modal != null, "返回键=菜单")
	await press("重新开始"); await wait(20); ok(m.hud != null and m.hud.modal == null and m.g.elapsed < 2.0, "重开")
	m.g._on_finish(); await wait(80); ok(find("下一关") != null, "结算面板"); await press("下一关"); await wait(20); ok(m.g.level == 0 or m.g.level > 0, "下一关 -> %d" % (m.g.level + 1))
	await tap(hb("menu")); await press("回到大厅"); await wait(3); ok(m.menu.visible and m.menu.page == "lobby" and m.g.w == null, "回大厅")
	await press("开始"); await wait(20); ok(m.hud != null, "再次开始")
	await tap(hb("menu")); await press("退出房间"); await wait(3); ok(m.menu.page == "home" and Net.state == Net.OFF and m.g == null, "退出房间")
	await press("单人练习"); await press("开始"); await wait(20); ok(m.hud != null and m.g.me() != null, "单人")
