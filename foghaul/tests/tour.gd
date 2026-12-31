extends Node
## 截图巡览: --tour=menu|hub|mon|theme  渲染只在截图前几帧打开(需配合 --fixed-fps 60)
var main
var g: Game
var a := {}
var n := 0
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv: PackedStringArray = s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	g = main.game
	main.hud.bot = true
	RenderingServer.render_loop_enabled = false
	call("t_" + a.tour)
func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
func shot() -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [a.shots, a.tag, n], .88)
	n += 1
	RenderingServer.render_loop_enabled = false
func t_menu() -> void:
	await wait(.6)
	await shot()
	main.menu.joinp()
	await wait(.2)
	await shot()
	main.menu.saves(true)
	await wait(.2)
	await shot()
	get_tree().quit()
func t_hub() -> void:
	Store.del_run(2)
	g.host_new(2, false)
	await wait(1.0)
	g.run.money = 6200
	g.run.level = 4
	g._roll_choices()
	g.mark()
	await wait(.5)
	await shot()
	for k in ["shop", "route", "room", "set", "book"]:
		main.hud.open(k)
		await wait(.3)
		await shot()
	main.hud.tab = "up"
	main.hud.open("shop")
	await wait(.3)
	await shot()
	get_tree().quit()
func lvl(th: String, lv: int, md := "none") -> void:
	Store.del_run(2)
	g.host_new(2, false)
	await wait(.8)
	g.run.level = lv
	g.run.choices[0] = [th, md]
	seed(int(a.get("seed", 5)))
	g.start_level(0)
	await wait(.6)
	while g.building or g.starting:
		await wait(.1)
	await wait(1.2)
func god() -> void:
	for s in g.st.values():
		s.hp = s.maxhp
func t_theme() -> void:
	for th in a.themes.split(","):
		await lvl(th, 4)
		g.spawnq = []
		main.hud.toasts = []
		for k in 2:
			var ci := 1 + (k * 3) % (g.gen.cells.size() - 1)
			if k == 1:
				ci = g.gen.cell_index(g.gen.scales[0])
			var c := g.gen.center(ci)
			var o := g.lv.near_open(c + Vector3(-4.5, 0, -4.5))
			g.meP.position = Vector3(o.x + .5, g.gen.height_at(o.x + .5, o.y + .5) + .1, o.y + .5)
			g.meP.velocity = Vector3.ZERO
			var d := c - g.meP.position
			g.meP.yaw = atan2(-d.x, -d.z)
			g.meP.pitch = -.08
			await wait(.7)
			await shot()
	get_tree().quit()
func t_mon() -> void:
	await lvl(a.get("theme", "temple"), 6)
	g.spawnq = []
	var c: Vector3 = g.gen.scales[0]
	g.meP.position = c + Vector3(0, .1, 4.6)
	g.meP.yaw = 0
	g.meP.pitch = -.05
	g.set_physics_process(false)
	var ks := Data.MON.keys()
	for grp in 3:
		for m in g.mons.values():
			m.queue_free()
		g.mons = {}
		for i in 4:
			g._mkmon(10 + grp * 4 + i, ks[grp * 4 + i], c + Vector3(-2.7 + i * 1.8, 0, -.4))
			g.mons[10 + grp * 4 + i].yaw = PI
		await wait(.5)
		for m in g.mons.values():
			m.yaw = PI
			m.st = {"umbra": 5, "mimic": 2, "flute": 5}.get(m.key, 0)
		await wait(.5)
		await shot()
	get_tree().quit()

func _touch(i: int, q: Vector2, dn: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = q
	e.pressed = dn
	main.hud._input(e)
func _drag(i: int, q: Vector2, r: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = q
	e.relative = r
	main.hud._input(e)
func ck(c: bool, s: String) -> void:
	print("  OK   " if c else "  FAIL ", s)
func tap(id: String) -> void:
	var b: Dictionary = main.hud.btns[id]
	_touch(3, b.p, true)
	await wait(.1)
	_touch(3, b.p, false)
	await wait(.2)
func t_touch() -> void:
	await lvl("pawn", 2)
	RenderingServer.render_loop_enabled = true
	main.hud.bot = false
	g.spawnq = []
	var p := g.meP
	var c: Vector3 = g.gen.scales[0]
	p.position = c + Vector3(0, .15, 3.8)
	p.yaw = 0
	await wait(.4)
	var z0 := p.position.z
	_touch(0, Vector2(200, 500), true)
	_drag(0, Vector2(200, 430), Vector2(0, -70))
	await wait(.5)
	ck(p.position.z < z0 - .5, "左摇杆前进")
	_drag(0, Vector2(200, 370), Vector2(0, -60))
	await wait(.15)
	ck(p.sprint, "推到底奔跑")
	var y0 := p.yaw
	_touch(1, Vector2(800, 300), true)
	_drag(1, Vector2(700, 300), Vector2(-100, 0))
	ck(p.yaw > y0 + .2, "边走边右手转视角")
	_touch(0, Vector2(200, 370), false)
	_touch(1, Vector2(700, 300), false)
	await wait(.3)
	ck(p.speed_now < .3, "松手停下")
	p.position = c + Vector3(0, .15, 2.2)
	p.velocity = Vector3.ZERO
	p.yaw = 0
	var o := g._spawn("vase", c + Vector3(0, .5, 0), 900)
	await wait(.6)
	var d := o.global_position - p.eye()
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await wait(.3)
	await tap("grab")
	ck(p.grab == o.id, "点抓取")
	ck(main.hud.btns.has("throw") and main.hud.btns.has("rot"), "抓取后出现投掷/旋转/推拉")
	var g0 := p.gd
	_touch(4, main.hud.btns.far.p, true)
	await wait(.4)
	_touch(4, main.hud.btns.far.p, false)
	ck(p.gd > g0 + .3, "推远")
	await tap("rot")
	var q0 := p.grot
	_touch(1, Vector2(700, 300), true)
	_drag(1, Vector2(760, 300), Vector2(60, 0))
	_touch(1, Vector2(760, 300), false)
	ck(p.grot != q0, "旋转模式转动古物")
	await shot()
	RenderingServer.render_loop_enabled = true
	_touch(5, main.hud.btns.throw.p, true)
	await wait(.5)
	_touch(5, main.hud.btns.throw.p, false)
	await wait(.2)
	ck(p.grab == 0, "蓄力投掷")
	await tap("crouch")
	ck(p.crouch, "蹲")
	await tap("crouch")
	await tap("lamp")
	ck(not p.lamp, "关灯")
	await tap("lamp")
	g._spawn("i:oar", p.position + Vector3(0, .5, -1.2), 0, {n=5})
	p.yaw = 0
	p.pitch = -.7
	await wait(.7)
	ck(main.hud.inter.get("k", "") == "pick", "看向道具出现拾取")
	if main.hud.btns.has("act"):
		await tap("act")
	await wait(.2)
	ck(p.inv[0] != null and p.sel == 0, "拾取进道具栏")
	var n0: int = p.inv[0].n if p.inv[0] else 0
	await tap("s0")
	ck(p.sel == -1, "点格子收起")
	await tap("s0")
	ck(p.sel == 0, "点格子拿出")
	p.position = g.bell_pos(0) + Vector3(.9, .1, 0)
	await wait(.3)
	ck(main.hud.inter.get("k", "") == "bell", "靠近钟出现敲钟")
	await tap("act")
	ck(g.scales[0].st == 2, "敲钟开秤")
	await tap("map")
	await shot()
	RenderingServer.render_loop_enabled = true
	await tap("map")
	await tap("menu")
	ck(main.hud.panel != null, "菜单打开")
	main.hud.close()
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
func t_beam() -> void:
	await lvl("pawn", 2)
	g.spawnq = []
	var p := g.meP
	var c: Vector3 = g.gen.scales[0]
	p.position = c + Vector3(0, .15, 2.2)
	p.yaw = 0
	var o := g._spawn("vase", c + Vector3(0, .5, 0), 900)
	await wait(.8)
	var d := o.global_position - p.eye()
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await wait(.2)
	p.toggle_grab()
	p.pitch = -.1
	await wait(1.0)
	var bb := (p.beam.mesh as ImmediateMesh).get_aabb()
	print("beam aabb ", bb, " end ", bb.end, " obj ", o.global_position, " cam ", p.cam.global_position, " beam xf ", p.beam.global_transform)
	await shot()
	p.yaw = .5
	await wait(.15)
	await shot()
	get_tree().quit()
