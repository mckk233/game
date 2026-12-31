extends Node
## 入口：菜单 <-> 关卡。也解析自动测试 / 截图用的命令行参数

var menu := Menu.new()
var game: Game
var backdrop: Node3D
var args := {}
var _queue := []
var _bad := 0
var _t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else ""
	if args.has("port"):
		Net.port = int(args.port)
	if args.has("uid"):
		Prefs.uid = args.uid
	add_child(menu)
	menu.play.connect(_play)
	Net.request_level.connect(_play)
	Net.start_level.connect(_start)
	Net.to_lobby.connect(_lobby)
	Net.disconnected.connect(func(r):
		if r != "":
			_close_game()
			menu.title(r)
		elif game:
			game.hud.toast("连接中断，正在重连……"))
	Net.connect_failed.connect(func(r):
		if game:
			_close_game()
			menu.title(r))
	if args.has("speed"):
		Engine.time_scale = float(args.speed)
		Engine.max_fps = 120
	if args.has("host"):
		var r := Net.host()
		if r != "":
			print("主机启动失败 ", r)
			get_tree().quit(1)
			return
		Net.roster_changed.connect(_auto_host)
	elif args.has("join"):
		Net.join(args.join)
	elif args.has("solo"):
		Net.start_solo()
		_auto_host.call_deferred()
	else:
		_backdrop()
		menu.title()
	if args.has("tour"):
		_tour()
	elif args.has("shot"):
		_shot()

func _auto_host() -> void:
	if game or (not Net.solo and Net.names.size() < int(args.get("wait", "3"))):
		return
	if args.has("levels"):
		_queue = Array(args.levels.split(","))
		if args.levels == "all":
			_queue = Levels.all.map(func(l): return l.id)
	elif args.has("level"):
		_queue = [args.level]
	_next()

func _next() -> void:
	if _queue.is_empty():
		print("完成：失败 %d 关" % _bad)
		_quit_all.rpc()
		await get_tree().create_timer(0.3).timeout
		get_tree().quit(1 if _bad else 0)
		return
	_play(_queue.pop_front())

@rpc("authority", "reliable")
func _quit_all() -> void:
	get_tree().quit()

func _process(dt: float) -> void:
	if backdrop:
		_t += dt
		var c: Vector3 = backdrop.get_meta("c")
		var cam: Camera3D = backdrop.get_node("cam")
		var a := _t * 0.03 + 0.7
		cam.position = c + Vector3(cos(a) * 26, 11, sin(a) * 26)
		cam.look_at(c + Vector3(0, 2, 0))
	if game and game.bot and Net.is_host() and not game.has_meta("over"):
		if game.won or game.bot.ended:
			game.set_meta("over", true)
			if game.won and game.bot.fails.is_empty():
				print("%s %s 通关  步数 %d  界面缺口 %d" % [game.lv.id, game.lv.title, game.bot.ops.size(), game.bot.ui_miss])
			else:
				_bad += 1
				print("%s %s 失败  %s" % [game.lv.id, game.lv.title, game.bot.fails])
			await get_tree().create_timer(0.6).timeout
			_next()

func _backdrop() -> void:
	if backdrop or DisplayServer.get_name() == "headless":
		return
	backdrop = Node3D.new()
	add_child(backdrop)
	var id := "8-6" if Prefs.done.size() > 25 else "3-4"
	var core := PuzzleCore.new(Levels.by_id[id])
	var w := World.new()
	backdrop.add_child(w)
	w.build(core)
	var s := Scenery.new()
	backdrop.add_child(s)
	s.build(w, 3 if id == "3-4" else 8)
	var cam := Camera3D.new()
	cam.name = "cam"
	cam.fov = 50
	cam.far = 900
	backdrop.add_child(cam)
	cam.current = true
	backdrop.set_meta("c", w.center())

func _play(id: String) -> void:
	if not Net.is_host():
		return
	Net.broadcast_start(id, [], [])

func _start(id: String, snap: Array, poses: Array, gen: int) -> void:
	if not Levels.by_id.has(id):
		return
	if backdrop:
		backdrop.queue_free()
		backdrop = null
	_close_game()
	menu.visible = false
	game = Game.new()
	add_child(game)
	game.setup(Levels.by_id[id], snap, poses, gen)
	if args.has("bot"):
		game.bot = Bot.new(game)
	game.leave_requested.connect(func():
		if Net.is_host():
			Net.broadcast_lobby()
		else:
			Net.leave()
			_close_game()
			_backdrop()
			menu.title())

func _close_game() -> void:
	if game:
		remove_child(game)
		game.queue_free()
		game = null
	menu.visible = true

func _lobby() -> void:
	_close_game()
	_backdrop()
	menu.lobby()

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST:
		if game:
			game.hud.back()
		elif menu.at_title:
			get_tree().quit()
		else:
			Net.leave()
			menu.title()

# ———————————————————————— 截图（开发用） ————————————————————————

func _shot() -> void:
	# --shot=目录 --view=0|1|2 --at=x,y --yaw=度 --pitch=度 --run=执行到解法第几步 --page=lobby|join --panel=menu|hint|cards|win
	var dir: String = args.shot
	DirAccess.make_dir_recursive_absolute(dir)
	if args.has("page"):
		if args.page == "lobby":
			Net.start_solo()
			Prefs.unlock_all = true
			menu._world = int(args.get("w", "1"))
			menu.lobby()
		elif args.page == "join":
			menu.join_page()
	await get_tree().process_frame
	if game:
		game.hud._intro_t = 0.0
		if args.has("run"):
			var b := Bot.new(game)
			for i in mini(int(args.run), b.ops.size()):
				ReplayOps.apply(game.core, b.ops[i][0])
			for b2 in 3:
				var c := game.core.body_cell[b2]
				if c >= 0:
					game._tgt[b2].p = game.world.pos(c, game.world.surf_y(c))
					game._idle[b2].warp(game.world, c)
			if game.core.body_cell[game.me] >= 0:
				game.mover.warp(game.world, game.core.body_cell[game.me])
			game.world.sync(true)
		if args.has("me"):
			Net.take_body(int(args.me))
		if args.has("pick"):
			game.sel_nodes = int(args.pick)
		if args.has("at"):
			var p: PackedStringArray = args.at.split(",")
			var c := game.lv.idx(int(p[0]), int(p[1]))
			game.core.body_cell[game.me] = c
			game.mover.warp(game.world, c)
		if args.has("yaw"):
			game.yaw = deg_to_rad(float(args.yaw))
		game.pitch = deg_to_rad(float(args.get("pitch", "-12")))
		game.view = int(args.get("view", "0"))
		match args.get("panel", ""):
			"menu": game.hud._menu()
			"hint": game.hud._hint()
			"cards": game.hud._cards(Codex.for_level(game.lv), "本关的法则", game.hud._close)
			"win": game.hud.win()
	var sc: Scenery = game.scenery if game else (backdrop.get_child(1) if backdrop else null)
	if sc and args.has("off"):
		_cheap(sc)
	RenderingServer.render_loop_enabled = false # 软件渲染很慢：先让逻辑跑到位，只画最后几帧
	for i in 90:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in int(args.get("frames", "2")):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [dir, args.get("name", "shot")])
	get_tree().quit()

## --tour=关卡前缀 --shot=目录：一个进程里给多关各拍俯瞰与实景
func _tour() -> void:
	DirAccess.make_dir_recursive_absolute(args.shot)
	Net.start_solo()
	for lv in Levels.all:
		if not lv.id.begins_with(args.tour):
			continue
		_play(lv.id)
		game.hud._intro_t = 0.0
		_cheap(game.scenery)
		for v in [2, 0]:
			game.view = v
			game.pitch = -0.2
			RenderingServer.render_loop_enabled = false
			for i in 60:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for i in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [args.shot, lv.id, v])
	get_tree().quit()

## 软件渲染时关掉昂贵选项
func _cheap(sc: Scenery) -> void:
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	sc.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sc.sun.directional_shadow_max_distance = 45.0
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0
