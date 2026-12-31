extends Node
## 自动测试机器人。参数: --bot --host|--join=IP|--solo --n=3 --name=X --shots=目录 --god --levels=N --lv=起始夜 --time=秒
var main
var g: Game
var a := {}
var t := 0.0
var log_t := 0.0
var st_ := "menu"
var tgt = null
var pt := 0.0
var path := PackedVector2Array()
var pi := 0
var act_t := 0.0
var shot_t := 3.0
var shots := 0
var done := 0
var stuck := 0.0
var lastp := Vector3.ZERO
var lv0 := 1
var bad := {}
var cash := 0
var desync := 0.0
var maxdt := 0.0
var gt := 0.0
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv: PackedStringArray = s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	g = main.game
	main.hud.bot = true
	process_mode = PROCESS_MODE_ALWAYS
	await get_tree().create_timer(.5).timeout
	if a.has("join"):
		await get_tree().create_timer(1.5).timeout
		print("join ", Net.join(a.join, int(a.get("port", Data.PORT))))
		Net.left.connect(func(r): print("LEFT ", r))
	else:
		if a.has("host"):
			print("host ", Net.create(int(a.get("port", Data.PORT))))
		else:
			Net.close()
		Store.del_run(0)
		g.host_new(0, false)
		if a.has("lv"):
			g.run.level = int(a.lv)
			g.run.money = 9000
			g.go_hub()
	lv0 = int(a.get("lv", 1))
func p() -> Player:
	return g.meP
func _process(dt: float) -> void:
	t += dt
	act_t -= dt
	log_t -= dt
	if a.has("shots") and t > shot_t:
		shot_t = t + float(a.get("every", 4))
		_shot()
	if a.has("rejoin") and t > float(a.rejoin):
		a.erase("rejoin")
		print("DROP and rejoin")
		Net.close()
		g.leave()
		await get_tree().create_timer(2.0).timeout
		Net.join(a.join, int(a.get("port", Data.PORT)))
	if a.has("killall") and g.phase == "level" and not g.building and gt > float(a.killall):
		a.erase("killall")
		for q in g.players.values():
			g.hurt(q, 999, Vector3.ZERO, "测试")
	if t > float(a.get("time", 50)):
		_end("time")
	if log_t < 0 and p() and g.phase == "level" and a.has("trace"):
		print("TR ", p().position, " mv ", p().move, " yaw ", p().yaw, " path ", path.slice(pi, pi + 4), " pi ", pi, " cs ", g.cur_scale, " sc ", g.gen.scales, " vel ", p().velocity, " roll ", p().roll, " doors ", g.lv.door_nodes.filter(func(d): return d.p.distance_to(p().position) < 3).map(func(d): return [d.p, d.open]))
	if log_t < 0 and p():
		log_t = 5
		print("[%s %4.0f] %s lv%d pos=%s hp=%d alive=%s st=%s money=%d objs=%d mons=%d scales=%s rtt=%d fps=%d" % [Store.s.name, t, g.phase, g.run.level, p().position.snapped(Vector3.ONE * .1), p().hp, p().alive, st_, g.run.money, g.objs.size(), g.mons.size(), g.scales.map(func(s): return "%d:%d/%d" % [s.st, s.v, s.q]), Net.rtt(), Engine.get_frames_per_second()])
	if g.phase == "menu" or g.building or p() == null or g.starting:
		return
	var sec := int(Time.get_unix_time_from_system() * 4)
	if sec != sec_ and Net.active:
		sec_ = sec
		if Net.host():
			for q in g.players.values():
				if not q.local and g.objs.has(q.grab):
					var o = g.objs[q.grab]
					print("CARRY 槽%d %s y=%.2f v=%.1f 距玩家%.1f" % [q.slot, o.disp, o.position.y, o.linear_velocity.length(), o.position.distance_to(q.position)])
		print("SYNC %s %d %s" % [Store.s.name, sec, g.players.values().map(func(q): return "%d:%.1f,%.1f:%d:%d" % [q.slot, q.position.x, q.position.z, q.grab, int(q.alive)])])
	if Net.host():
		_hostlogic()
	if p() == null or g.building:
		return
	if g.phase == "level":
		gt += dt
		if a.has("gift") and g.cur_scale >= 0 and g.scales[g.cur_scale].st == 2 and not gifted.has(g.cur_scale):
			gifted[g.cur_scale] = 1
			for i in 4:
				g._spawn("vase", g.gen.scales[g.cur_scale] + Vector3(cos(i * 1.57) * 1.2, .5, sin(i * 1.57) * 1.2), int(g.scales[g.cur_scale].q * .4))
		if a.has("idle"):
			p().move = Vector2.ZERO
			return
		_level(dt)
	elif g.phase == "ring":
		st_ = "ring"
		if a.has("trace") and Engine.get_process_frames() % 60 == 0:
			print("RG ", Store.s.name, " pos ", p().position, " vel ", p().velocity, " mv ", p().move, " wall ", p().is_on_wall(), " alive ", g.players.values().map(func(q): return [q.slot, q.position.snapped(Vector3.ONE * .1), q.alive]))
		_ring()
	else:
		st_ = g.phase
		p().move = Vector2.ZERO
var phs := ""
var sec_ := 0
var gifted := {}
func _physics_process(_d: float) -> void:
	if g and g.phase != phs:
		phs = g.phase
		print("PHASE ", Store.s.name, " ", phs, " t=", int(t))
	if g and p() and Net.active and not Net.host() and g.last_snap > 0:
		maxdt = maxf(maxdt, Time.get_ticks_msec() - g.last_snap)
func _end(w: String) -> void:
	print("END ", w, " ", Store.s.name, " level=", g.run.level, " money=", g.run.money, " phase=", g.phase, " 最大快照间隔ms=", int(maxdt))
	get_tree().quit()
var hub_t := 0.0
func _hostlogic() -> void:
	if a.has("god"):
		for s in g.st.values():
			if s.alive:
				s.hp = s.maxhp
	if g.phase == "hub":
		if g.run.level >= lv0 + int(a.get("levels", 1)):
			_end("levels-done")
			return
		if Net.players.size() < int(a.get("n", 1)) and Net.active:
			return
		if a.has("ring"):
			a.erase("ring")
			g.go_ring()
			return
		hub_t += get_process_delta_time()
		if hub_t > float(a.get("hub", 2)):
			hub_t = 0
			if g.run.money > 1500:
				g.c_buy.rpc_id(1, "soup_s", false)
				g.c_buy.rpc_id(1, "str", true)
				g.c_buy.rpc_id(1, "popgun", false)

			if a.has("theme"):
				g.run.choices[0] = [a.theme, a.get("mod", "none")]
			seed(int(a.get("seed", randi())))
			g.start_level(0)
			print("START lv", g.run.level, " theme=", g.theme.id, " cells=", g.plan.get("cells"))
func go(dst: Vector3, near := .8) -> bool:
	pt -= get_process_delta_time()
	var me := p()
	if pt < 0:
		pt = .5
		path = g.lv.path(me.position, dst)
		pi = 1 if path.size() > 1 else 0
		if Vector2(me.position.x - lastp.x, me.position.z - lastp.z).length() < .25:
			stuck += .5
		else:
			stuck = 0
		lastp = me.position
	if Vector2(dst.x - me.position.x, dst.z - me.position.z).length() < near:
		me.move = Vector2.ZERO
		return true
	if pi >= path.size():
		_face(dst)
		me.move = Vector2(0, -1)
		return false
	var w := path[pi]
	if Vector2(w.x - me.position.x, w.y - me.position.z).length() < .35:
		pi += 1
	var yaw := atan2(me.position.x - w.x, me.position.z - w.y)
	me.yaw = lerp_angle(me.yaw, yaw, .35)
	me.pitch = lerpf(me.pitch, -.1, .2)
	me.move = Vector2(0, -1) if absf(wrapf(yaw - me.yaw, -PI, PI)) < .7 else Vector2.ZERO
	for i in g.lv.door_nodes.size():
		if not g.lv.door_nodes[i].open and g.lv.door_nodes[i].p.distance_to(me.position) < 1.9 and act_t < 0:
			act_t = .8
			g.c_act.rpc_id(1, "door", i)
	if stuck > 3 and not a.has("dumped"):
		a.dumped = "1"
		print("STUCK at ", me.position, " dst ", dst, " theme ", g.theme.id, " seed ", g.seed_, " path ", path.slice(pi, pi + 4), " wall ", me.is_on_wall(), " crouch ", me.crouch)
		for z in range(int(me.position.z) - 5, int(me.position.z) + 6):
			var ln := ""
			for x in range(int(me.position.x) - 8, int(me.position.x) + 9):
				ln += "@" if x == int(me.position.x) and z == int(me.position.z) else char(g.gen.at(x, z))
			print("   ", ln)
		var qp := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = .5
		qp.shape = sph
		qp.collision_mask = me.collision_mask
		qp.transform.origin = Vector3(me.position.x, .9, me.position.z) + (Vector3(path[pi].x, 0, path[pi].y) - Vector3(me.position.x, 0, me.position.z)).limit_length(.6)
		for r in me.get_world_3d().direct_space_state.intersect_shape(qp):
			var ow: Node3D = r.collider.shape_owner_get_owner(r.collider.shape_find_owner(r.shape))
			print("   shape ", r.collider, " pos ", ow.global_position, " size ", ow.shape.size if ow.shape is BoxShape3D else ow.shape, " parent ", r.collider.get_parent())
		for i in me.get_slide_collision_count():
			print("   hit ", me.get_slide_collision(i).get_collider(), " n ", me.get_slide_collision(i).get_normal(), " at ", me.get_slide_collision(i).get_position())
	if stuck > 1.0:
		me.want_jump = true
		if stuck > 2.5:
			me.move = Vector2(1 if int(t) % 2 else -1, .3)
			if stuck > 4:
				stuck = 0
				pi += 1
	return false
func _face(q: Vector3) -> void:
	var d := q - p().eye()
	p().yaw = atan2(-d.x, -d.z)
	p().pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.4, 1.4)
func _level(dt: float) -> void:
	var me := p()
	if not me.alive:
		st_ = "dead"
		if act_t < 0:
			act_t = 2
			g.c_hop.rpc_id(1, Vector3.FORWARD)
		return
	if a.has("idle"):
		return
	var cs := g.cur_scale
	if cs < 0:
		if g.scales.is_empty():
			return
		st_ = "home"
		if me.grab:
			me.release()
		if go(g.gen.ferry + Vector3(randf() * .2 + me.slot * .8 - .8, 0, -2), .9) and (Net.host() or a.has("lead")) and act_t < 0:
			act_t = 3
			g.c_act.rpc_id(1, "horn", 0)
		return
	var s: Dictionary = g.scales[cs]
	var sc: Vector3 = g.gen.scales[cs]
	if s.st == 1 or (s.st == 2 and s.v >= s.q and (Net.host() or a.has("lead"))):
		st_ = "bell"
		if me.grab:
			me.release()
		if go(g.bell_pos(cs) + Vector3(.6, 0, 0), 1.6) and act_t < 0:
			act_t = 2.5
			g.c_act.rpc_id(1, "bell", cs)
		return
	if s.st == 3:
		st_ = "wait"
		go(g.bell_pos(cs) + Vector3(.7, 0, 1), .8)
		return
	if me.grab and g.objs.has(me.grab):
		st_ = "carry"
		var o: Loot = g.objs[me.grab]
		me.gd = 1.5
		if go(sc, 1.5):
			_face(sc + Vector3(0, .5, 0))
			if act_t < 0:
				act_t = .5
				me.release()
				bad[o.id] = 1
		return
	if tgt and not is_instance_valid(tgt):
		tgt = null
	if tgt == null or not g.objs.has(tgt.id):
		tgt = null
		var bs := -1e9
		for o in g.objs.values():
			if o.worth() and not g.on_scale(o.position) and o.base_mass < 13 and not bad.has(o.id) and o.position.y > -1:
				var sco: float = o.value - o.position.distance_to(me.position) * 25 - (3000 if o.grab_n else 0) + fmod(o.id * 37.0 * (me.slot + 1), 300)
				if sco > bs:
					bs = sco
					tgt = o
		if tgt == null:
			st_ = "noloot"
			go(sc + Vector3(2.5, 0, 1))
			return
		tgt.set_meta("tt", t)
	st_ = "seek " + tgt.key
	if t - tgt.get_meta("tt", t) > 25:
		bad[tgt.id] = 1
		tgt = null
		return
	var d: float = me.eye().distance_to(tgt.position)
	if d < me.reach() - .2 and me._vis(me.eye(), tgt.position):
		me.move = Vector2.ZERO
		_face(tgt.position)
		if act_t < 0:
			act_t = .4
			me.toggle_grab()
			if me.grab == 0:
				tgt.set_meta("n", tgt.get_meta("n", 0) + 1)
				if tgt.get_meta("n") > 5:
					bad[tgt.id] = 1
					tgt = null
	else:
		go(tgt.position, .5)
func _ring() -> void:
	var q = null
	for o in g.players.values():
		if o != p() and o.alive:
			q = o
	if q and p().alive:
		_face(q.eye())
		p().move = Vector2(0, -1) if q.position.distance_to(p().position) > 1.5 else Vector2.ZERO
		if act_t < 0:
			act_t = .9
			g.c_use.rpc_id(1, p().eye(), p().look(), 0)
func _shot() -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_jpg("%s/%s_%02d.jpg" % [a.shots, a.get("tag", "s"), shots], .85)
	shots += 1
