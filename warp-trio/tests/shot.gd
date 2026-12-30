extends Node
## 截图: xvfb-run godot --rendering-driver opengl3 res://tests/shot.tscn -- lv=3|mech=laser out=/tmp/a steps=5 cam=x,y,z,tx,ty,tz who=0
var g: Game
var st: Stage
var bot: Bot
var o := {}
var n := 0
var t := 0.0
var stopat := 999

func _ready() -> void:
	# 无 GPU 时只画最后几帧(依赖 --fixed-fps；若改用 GPU 粒子需去掉)
	RenderingServer.render_loop_enabled = false
	for a in OS.get_cmdline_user_args():
		if a.contains("="): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Net.solo(); Net.ctrl = [1, 1, 1]
	g = Game.new(); add_child(g)
	var steps := []
	if o.has("mech"):
		var m := Mech.make(o.mech); Levels.override = m[0]; steps = m[1]; g.start(0)
	else:
		g.start(int(o.lv) - 1); steps = Solutions.get_steps(int(o.lv) - 1)
	Net.ctrl = [0, 0, 0]; Net.ctrl[int(o.get("who", "0"))] = 1
	st = Stage.new(); g.add_child(st); st.setup(g)
	bot = Bot.new(g, steps)
	stopat = int(o.get("steps", "0"))
	if o.has("gfx"): Settings.gfx = int(o.gfx)

func _physics_process(dt: float) -> void:
	if bot.i < stopat and not bot.done() and bot.fail == "": bot.tick(dt)
	else: t += dt

func _process(dt: float) -> void:
	if o.has("cam"):
		var c: PackedFloat64Array = o.cam.split_floats(",")
		st.cam_override = Transform3D(Basis.IDENTITY, Vector3(c[0], c[1], c[2])).looking_at(Vector3(c[3], c[4], c[5]), Vector3(0.001, 1, 0))
	st.frame(dt)
	if t > float(o.get("wait", "0.5")):
		n += 1
		RenderingServer.render_loop_enabled = true
		if n == 5:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(o.get("out", "/tmp/shot") + ".png")
			if bot.fail: print("FAIL ", bot.fail)
			print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			get_tree().quit()
