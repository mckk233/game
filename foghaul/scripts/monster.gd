class_name Monster
extends Node3D
## 怪物：AI 只在主机运行，客户端只播放状态。st: 0游荡 1搜寻 2追击 3攻击前摇 4定身 5/6特殊 7死亡
var game
var id := 0
var key := ""
var D := {}
var host := false
var hp := 100.0
var yaw := 0.0
var st := 0
var aux := 0
var t := 0.0
var buf := []
var target = null
var goal := Vector3.ZERO
var path := PackedVector2Array()
var pi := 0
var rep := 0.0
var cd := 0.0
var lost := 0.0
var stun := 0.0
var think := 0.0
var kb := Vector3.ZERO
var lastp := Vector3.ZERO
var tm := 0.0
var cnt := 0
var carry = null
var dmgd := 0.0
var stuck := 0.0
var hitset := {}
var spd_mul := 1.0
var hitfx := 0.0
var doort := 0.0
var known := {}
var root: Node3D
var N := {}
var mat: ShaderMaterial
var snd: AudioStreamPlayer3D
var at := 0.0
var vsp := 0.0
var pst := -1
var disguise = null
var lgt: OmniLight3D
var voice := 3.0

func setup(g, i: int, k: String, p: Vector3, h: bool) -> Monster:
	game = g
	id = i
	key = k
	D = Data.MON[k]
	host = h
	hp = D.hp
	position = p
	goal = p
	lastp = p
	yaw = randf() * TAU
	cd = 1.5
	tm = randf() * 4
	voice = randf_range(2, 9)
	mat = MK.mat().duplicate()
	root = Node3D.new()
	add_child(root)
	_build()
	return self
func _part(n: String, parent: Node3D, pos: Vector3, parts: Array) -> Node3D:
	var x := Node3D.new()
	x.position = pos
	parent.add_child(x)
	var m := MK.inst(parts, key + n)
	m.material_override = mat
	x.add_child(m)
	N[n] = x
	return x
func _build() -> void:
	var v := func(a, b, c): return Vector3(a, b, c)
	match key:
		"rat":
			_part("b", root, v.call(0, .16, 0), [["s", v.call(0, 0, 0), v.call(.14, .13, .24), "1a1c28"], ["s", v.call(0, .02, -.24), v.call(.09, .09, .12), "22243a"], ["s", v.call(-.05, .07, -.3), v.call(.02, .02, .02), "60ffd020"], ["s", v.call(.05, .07, -.3), v.call(.02, .02, .02), "60ffd020"], ["s", v.call(-.08, .1, -.2), v.call(.05, .05, .02), "343650"], ["s", v.call(.08, .1, -.2), v.call(.05, .05, .02), "343650"]])
			_part("tail", N.b, v.call(0, 0, .2), [["c", v.call(0, 0, .2), .015, .03, .42, "343650", v.call(90, 0, 0)]])
		"umbra":
			_part("pole", root, v.call(0, 0, 0), [["c", v.call(0, .7, 0), .03, .03, 1.4, "5a3820"], ["b", v.call(0, .05, 0), v.call(.16, .1, .26), "3a2418"], ["s", v.call(0, 1.62, 0), v.call(.05, .09, .05), "d0a040"]])
			for i in 8:
				var h := Node3D.new()
				h.rotation.y = TAU * i / 8
				h.position.y = 1.55
				N.pole.add_child(h)
				var q := _part("r%d" % i, h, Vector3.ZERO, [["b", v.call(0, -.5, 0), v.call(.4, 1.0, .02), "b83a30" if i % 2 else "e0d0b0"], ["b", v.call(0, -.5, .015), v.call(.02, 1.04, .02), "2a1a12"]])
				q.position = Vector3(0, 0, .03)
			_part("eye", N.pole, v.call(0, 1.15, 0), [["s", v.call(0, 0, 0), v.call(.13, .13, .13), "f8f0e0"], ["s", v.call(0, 0, -.1), v.call(.07, .07, .05), "ff302020"]])
		"conch":
			_part("b", root, v.call(0, .5, 0), [["s", v.call(0, 0, .1), v.call(.5, .5, .5), "c89878"], ["c", v.call(0, .3, .45), .36, .04, .7, "b07860", v.call(60, 0, 0)], ["t", v.call(0, .1, .1), .46, .06, "e0b898"], ["t", v.call(0, .3, .3), .34, .05, "e0b898", v.call(40, 0, 0)], ["s", v.call(0, -.38, -.25), v.call(.34, .14, .55), "6a7a90"]])
			for s in [-1, 1]:
				_part("e%d" % s, N.b, v.call(s * .16, -.15, -.6), [["c", v.call(0, .2, 0), .03, .04, .4, "6a7a90"], ["s", v.call(0, .44, 0), v.call(.08, .08, .08), "fff0a040"]])
		"moth":
			_part("b", root, v.call(0, 1.7, 0), [["s", v.call(0, 0, 0), v.call(.13, .13, .32), "8a7a68"], ["s", v.call(0, .06, -.32), v.call(.13, .12, .12), "b8a890"], ["s", v.call(-.08, .08, -.41), v.call(.05, .05, .04), "ff903020"], ["s", v.call(.08, .08, -.41), v.call(.05, .05, .04), "ff903020"]])
			for s in [-1, 1]:
				_part("w%d" % s, N.b, v.call(s * .1, .05, 0), [["b", v.call(s * .5, 0, -.12), v.call(.95, .015, .6), "a89878"], ["b", v.call(s * .36, 0, .32), v.call(.66, .015, .44), "887860"], ["s", v.call(s * .6, .01, -.12), v.call(.15, .015, .15), "ff803080"]])
		"watch":
			_part("b", root, v.call(0, 0, 0), [["l", v.call(0, .1, 0), [[.42, 0], [.3, .7], [.26, 1.3], [.12, 1.5], [0, 1.5]], "26323e"], ["b", v.call(0, 1.0, 0), v.call(.6, .08, .5), "7a2a24"]])
			_part("h", N.b, v.call(0, 1.75, 0), [["s", v.call(0, 0, 0), v.call(.2, .25, .2), "d8d0c4"], ["l", v.call(0, .12, 0), [[.42, 0], [.1, .24], [0, .28]], "1c2026"]])
			_part("a", N.b, v.call(.32, 1.4, 0), [["c", v.call(0, -.05, -.25), .06, .05, .6, "26323e", v.call(80, 0, 0)], ["c", v.call(0, -.1, -.55), .24, .24, .05, "d0a040", v.call(80, 0, 0)]])
			_part("c", N.b, v.call(-.32, 1.4, 0), [["c", v.call(0, -.05, -.25), .06, .05, .6, "26323e", v.call(80, 0, 0)], ["c", v.call(.1, .02, -.58), .03, .05, .34, "8a5a34", v.call(0, 0, 60)]])
		"clay":
			_part("b", root, v.call(0, 0, 0), [["c", v.call(0, .5, 0), .3, .24, 1.0, "9a6a4c"], ["b", v.call(0, 1.2, 0), v.call(.56, .6, .34), "a87858"], ["b", v.call(0, 1.05, .0), v.call(.6, .1, .4), "6a4430"], ["s", v.call(0, 1.72, 0), v.call(.17, .21, .18), "b08464"], ["s", v.call(0, 1.95, .03), v.call(.12, .09, .12), "6a4430"], ["b", v.call(-.07, 1.75, -.16), v.call(.05, .03, .03), "20100c"], ["b", v.call(.07, 1.75, -.16), v.call(.05, .03, .03), "20100c"], ["b", v.call(0, 1.62, -.16), v.call(.12, .02, .03), "20100c"]])
			for s in [-1, 1]:
				_part("a%d" % s, N.b, v.call(s * .34, 1.42, 0), [["c", v.call(0, -.3, 0), .07, .09, .64, "9a6a4c"], ["s", v.call(0, -.64, 0), v.call(.08, .09, .08), "b08464"]])
		"puppet":
			_part("b", root, v.call(0, 1.5, 0), [["c", v.call(0, 0, 0), .3, .16, .8, "8a2030"], ["b", v.call(0, .1, -.14), v.call(.1, .6, .06), "e0b040"], ["s", v.call(0, .6, 0), v.call(.18, .22, .17), "f8f4ec"], ["b", v.call(-.07, .64, -.16), v.call(.07, .025, .03), "201018"], ["b", v.call(.07, .64, -.16), v.call(.07, .025, .03), "201018"], ["s", v.call(0, .52, -.16), v.call(.035, .03, .02), "d02030"], ["s", v.call(0, .84, 0), v.call(.2, .1, .16), "18141c"]])
			for s in [-1, 1]:
				_part("a%d" % s, N.b, v.call(s * .22, .3, 0), [["b", v.call(s * .3, 0, 0), v.call(.6, .34, .04), "a83040"], ["s", v.call(s * .64, 0, 0), v.call(.06, .06, .06), "f8f4ec"], ["c", v.call(s * .6, 1.0, 0), .008, .008, 2.0, "c0e0ff80"]])
			_part("s", N.b, v.call(0, .9, 0), [["c", v.call(0, 1.0, 0), .008, .008, 2.0, "c0e0ff80"]])
		"drown":
			_part("b", root, v.call(0, 0, 0), [["l", v.call(0, 0, 0), [[.5, 0], [.3, .25], [.24, .9], [.3, 1.35], [.1, 1.5], [0, 1.5]], "2a4a4c"], ["s", v.call(0, 1.65, -.06), v.call(.2, .23, .2), "6a8a84"], ["s", v.call(0, 1.7, .04), v.call(.25, .28, .2), "10181c"], ["b", v.call(0, 1.3, -.2), v.call(.34, .7, .05), "10181c"], ["s", v.call(-.07, 1.68, -.24), v.call(.03, .03, .02), "a0ffff10"], ["s", v.call(.07, 1.68, -.24), v.call(.03, .03, .02), "a0ffff10"]])
			for s in [-1, 1]:
				_part("a%d" % s, N.b, v.call(s * .28, 1.3, 0), [["c", v.call(0, -.34, 0), .05, .07, .76, "5a7a76"], ["b", v.call(0, -.76, -.02), v.call(.09, .18, .05), "5a7a76"]])
		"mimic":
			_part("b", root, v.call(0, 0, 0), [["c", v.call(0, .7, 0), .2, .3, 1.3, "20181e"], ["s", v.call(0, 1.5, 0), v.call(.26, .3, .24), "3a2a34"], ["b", v.call(0, 1.42, -.2), v.call(.34, .12, .08), "ffe8d0"], ["b", v.call(0, 1.42, -.23), v.call(.36, .03, .06), "a01020"], ["s", v.call(0, 1.62, -.2), v.call(.09, .05, .06), "ff202020"]])
			for s in [-1, 1]:
				_part("a%d" % s, N.b, v.call(s * .26, 1.2, 0), [["c", v.call(0, -.4, 0), .03, .06, .9, "20181e"], ["c", v.call(0, -.95, -.08), .0, .05, .36, "e8d8c0", v.call(20, 0, 0)]])
			disguise = Player.lantern(Color("ff9a3c"))
			add_child(disguise.root)
			disguise.root.visible = false
		"anchor":
			_part("b", root, v.call(0, 0, 0), [["c", v.call(-.3, .5, 0), .17, .2, 1.0, "3a3c44"], ["c", v.call(.3, .5, 0), .17, .2, 1.0, "3a3c44"], ["s", v.call(0, 1.6, 0), v.call(.72, .8, .52), "4c5a5e"], ["t", v.call(0, 1.35, 0), .62, .06, "8a6a3a"], ["s", v.call(0, 2.45, -.12), v.call(.3, .3, .3), "5a6a6c"], ["b", v.call(0, 2.48, -.38), v.call(.4, .07, .08), "ff702010"], ["l", v.call(0, 2.6, -.1), [[.36, 0], [.3, .2], [0, .26]], "2a2c32"]])
			_part("a", N.b, v.call(.75, 2.0, 0), [["c", v.call(0, -.45, 0), .17, .2, 1.0, "4c5a5e"], ["c", v.call(0, -1.0, -.4), .05, .05, 1.6, "707880", v.call(90, 0, 0)], ["t", v.call(0, -1.0, -1.1), .36, .08, "707880"], ["b", v.call(0, -1.0, -1.45), v.call(.9, .14, .14), "707880"]])
			_part("a2", N.b, v.call(-.75, 2.0, 0), [["c", v.call(0, -.5, 0), .19, .2, 1.1, "4c5a5e"], ["s", v.call(0, -1.1, 0), v.call(.22, .22, .22), "5a6a6c"]])
		"debt":
			_part("b", root, v.call(0, 0, 0), [["l", v.call(0, .2, 0), [[.26, 0], [.22, 1.0], [.3, 1.6], [.08, 1.85], [0, 1.85]], "1c1a22"], ["b", v.call(0, 1.4, -.24), v.call(.3, .4, .04), "e8dcc0"], ["s", v.call(0, 2.25, 0), v.call(.17, .28, .17), "c8b8a8"], ["c", v.call(0, 2.55, 0), .34, .3, .06, "14121a"], ["c", v.call(0, 2.68, 0), .17, .17, .24, "14121a"], ["s", v.call(-.07, 2.28, -.15), v.call(.045, .045, .03), "ffd04010"], ["s", v.call(.07, 2.28, -.15), v.call(.045, .045, .03), "ffd04010"]])
			for s in [-1, 1]:
				_part("a%d" % s, N.b, v.call(s * .28, 1.75, 0), [["c", v.call(0, -.7, 0), .035, .06, 1.4, "1c1a22"], ["b", v.call(0, -1.45, 0), v.call(.14, .22, .05), "c8b8a8"]])
		"flute":
			_part("b", root, v.call(0, 0, 0), [["l", v.call(0, 0, 0), [[.5, 0], [.42, .3], [.3, 1.1], [.12, 1.5], [0, 1.5]], "6a6458"], ["s", v.call(0, 1.75, -.05), v.call(.2, .25, .2), "e8e0d0"], ["b", v.call(0, 1.5, -.18), v.call(.18, .5, .08), "f0f0f0"], ["s", v.call(-.07, 1.8, -.22), v.call(.05, .05, .03), "100c10"], ["s", v.call(.07, 1.8, -.22), v.call(.05, .05, .03), "100c10"], ["c", v.call(.24, 1.62, -.28), .035, .035, .9, "f8f4e0", v.call(0, 0, 90)]])
			for s in [-1, 1]:
				_part("a%d" % s, N.b, v.call(s * .28, 1.35, 0), [["c", v.call(0, 0, -.2), .06, .08, .5, "6a6458", v.call(70, 0, 0)]])
	if key in ["moth", "flute"]:
		snd = AudioStreamPlayer3D.new()
		snd.stream = Sfx.st("flutter" if key == "moth" else "flute")
		snd.unit_size = 4
		snd.max_distance = 26
		snd.volume_db = -4 if key == "moth" else 0
		add_child(snd)
		if key == "moth":
			snd.autoplay = true

# ======================= 主机 AI =======================
func dist(p) -> float:
	return Vector2(p.position.x - position.x, p.position.z - position.z).length()
func sees(p, rng_mul := 1.0) -> bool:
	if not p.alive or p.under_table() and not (st == 2 and target == p and lost < .5 and dist(p) < 1.6):
		return false
	var d := dist(p)
	var r: float = D.sight * rng_mul * (1.0 if p.lamp else .6) * (.7 if p.crouch else 1.0) * (.8 if game.mod == "fog" else 1.0)
	if d > r:
		return false
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var to: Vector3 = (p.position - position)
	to.y = 0
	if d > 2.5 and st != 2 and f.dot(to.normalized()) < .35:
		return false
	return game.los(position, p.position)
func best_seen(mul := 1.0) -> Variant:
	var b = null
	var bd := 999.0
	for p in game.players.values():
		if sees(p, mul) and dist(p) < bd:
			bd = dist(p)
			b = p
	return b
func hear(pos: Vector3, rad: float) -> void:
	if D.hear <= 0 and rad < 40 or st in [3, 4, 5, 7] or key == "conch":
		return
	var d := position.distance_to(pos)
	if d < rad * (D.hear / 10.0 if D.hear > 0 else 1.0) and st != 2:
		goal = pos
		st = 1
		tm = 7.0
		path.clear()
		rep = 0
func set_st(s: int) -> void:
	st = s
	t = 0.0
func hurt(d: float, k: Vector3, stn: float) -> void:
	if st == 7:
		return
	hp -= d
	dmgd += d
	kb += k * (.5 if D.tier < 3 else .2)
	game.rpc_monhit.rpc(id, int(hp))
	if stn > 0:
		stun = maxf(stun, stn * (1.0 if D.tier < 3 else .6))
		_drop()
		set_st(4)
	if hp <= 0:
		_drop()
		set_st(7)
		game.mon_dead(self)
		return
	if st in [0, 1]:
		var p = game.nearest_player(position, 12.0)
		if p:
			target = p
			lastp = p.position
			lost = 0
			set_st(2)
func _drop() -> void:
	if carry and is_instance_valid(carry):
		carry.gravity_scale = 1.0
		carry.held_by = -1
		carry = null
func move_to(g_: Vector3, sp: float, dt: float) -> bool:
	rep -= dt
	var pos := position
	if rep <= 0 or path.is_empty():
		rep = .45 + randf() * .2
		path = game.lv.path(pos, g_, key == "rat")
		pi = 1 if path.size() > 1 else 0
	if path.is_empty() or pi >= path.size():
		return true
	# 视线平滑
	var w := path[pi]
	var to := Vector2(w.x - pos.x, w.y - pos.z)
	if to.length() < .3:
		pi += 1
		if pi >= path.size():
			return true
		w = path[pi]
		to = Vector2(w.x - pos.x, w.y - pos.z)
	var di: int = game.closed_door_near(position + Vector3(to.x, 0, to.y).normalized() * .7, 1.1)
	if di >= 0:
		doort += dt
		if doort > .55:
			doort = 0
			game.toggle_door(di, position)
		return false
	sp *= spd_mul * (.75 if game.gen.at(int(pos.x), int(pos.z)) == 126 and key != "drown" else 1.0)
	var v := to.normalized() * sp * dt
	position.x += v.x
	position.z += v.y
	yaw = lerp_angle(yaw, atan2(-to.x, -to.y), minf(1, dt * 8))
	return false
func wander(dt: float, sp: float) -> void:
	tm -= dt
	if tm > 0 and goal.distance_to(position) > 1.0:
		move_to(goal, sp, dt)
		return
	if tm < -randf_range(1.5, 4.0) or tm > 0:
		if tm > 0:
			tm = 0
			return
		tm = 14.0
		path.clear()
		var g: LevelGen = game.gen
		var p = game.random_player()
		var c := g.center(randi_range(1, g.cells.size() - 1)) if g.cells.size() > 1 else g.ferry
		if p and randf() < .42:
			c = g.center(maxi(0, g.cell_index(p.position)))
		if g.cell_index(c) == 0:
			c = g.center(mini(1, g.cells.size() - 1))
		goal = c + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
func face(p: Vector3, dt: float, k := 8.0) -> void:
	yaw = lerp_angle(yaw, atan2(position.x - p.x, position.z - p.z), minf(1, dt * k))
func chase(dt: float, sp: float) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		target = null
		set_st(0)
		tm = 0
		return
	if sees(target, 1.25):
		lost = 0
		lastp = target.position
	else:
		lost += dt
	if lost > 5.0 or (lost > 1.0 and Vector2(lastp.x - position.x, lastp.z - position.z).length() < 1.0):
		goal = lastp + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		target = null
		set_st(1)
		tm = 5
		return
	if lost < .8 and dist(target) < D.reach * .85 and cd <= 0 and absf(target.position.y - position.y) < 2.2:
		set_st(3)
		return
	if dist(target) > D.reach * .6 or lost > .5:
		move_to(lastp, sp, dt)
	else:
		face(target.position, dt)
func strike(rng_: float, dmg: int, k: float, arc := .2) -> void:
	for p in game.players.values():
		if not p.alive or dist(p) > rng_ or absf(p.position.y - position.y) > 2.4:
			continue
		var to: Vector3 = p.position - position
		to.y = 0
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		if f.dot(to.normalized()) < arc and to.length() > .5 or not game.los(position, p.position):
			continue
		game.hurt(p, dmg, to.normalized() * k + Vector3(0, k * .35, 0), D.name)

func host_tick(dt: float) -> void:
	if st == 7:
		return
	t += dt
	cd -= dt
	think -= dt
	if kb.length() > .1:
		var np := position + kb * dt
		if game.gen.walkable(game.gen.at(int(np.x), int(np.z))):
			position.x = np.x
			position.z = np.z
		kb *= pow(.02, dt)
	var h: float = game.gen.height_at(position.x, position.z)
	if h < -1:
		h = 0
	position.y = move_toward(position.y, h, dt * 6)
	if st == 4:
		stun -= dt
		if stun <= 0:
			set_st(2 if target else 0)
		return
	var tick := think <= 0
	if tick:
		think = .12
	spd_mul = 1.18 if game.tide else 1.0
	match key:
		"rat":
			_rat(dt, tick)
		"umbra":
			_umbra(dt, tick)
		"conch":
			_conch(dt, tick)
		"moth":
			_moth(dt, tick)
		"watch":
			_watch(dt, tick)
		"clay":
			_clay(dt, tick)
		"puppet":
			_puppet(dt, tick)
		"mimic":
			_mimic(dt, tick)
		"debt":
			_debt(dt, tick)
		"flute":
			_flute(dt, tick)
		_:
			_basic(dt, tick, .5 if key == "drown" else 1.0)
func _spot(p) -> void:
	target = p
	lastp = p.position
	lost = 0
	set_st(2)
	if not known.has(p.slot) or t > 20:
		known[p.slot] = 1
		game.rpc_alert.rpc(id, p.slot)
func _basic(dt: float, tick: bool, wind: float) -> void:
	match st:
		0, 1:
			if tick:
				var p = best_seen()
				if p:
					_spot(p)
					return
			if st == 0:
				wander(dt, D.spd)
			elif move_to(goal, lerpf(D.spd, D.run, .5), dt):
				tm -= dt * 2.5
				yaw += dt * 1.5
			else:
				tm -= dt * .4
			if st == 1 and tm <= 0:
				set_st(0)
				tm = 0
		2:
			chase(dt, D.run)
		3:
			if target and t < wind * .7:
				face(target.position, dt, 5)
			if t >= wind and aux == 0:
				aux = 1
				if key == "anchor":
					strike(3.4, D.dmg, 11, -1.0)
					game.shock(position + Vector3(-sin(yaw), 0, -cos(yaw)) * 1.4, 3.4, 5.0)
				else:
					strike(D.reach * 1.25, D.dmg, 6)
				game.rpc_snd.rpc("swing", position, -2.0, .8)
			if t >= wind + .5:
				aux = 0
				cd = D.cd
				set_st(2)
func _rat(dt: float, tick: bool) -> void:
	if st == 5:  # 逃
		if move_to(goal, D.run * 1.2, dt) or t > 4:
			set_st(0)
			tm = 0
		return
	if tick:
		var p = game.nearest_player(position, 1.4)
		if p and cd <= 0:
			cd = D.cd
			game.hurt(p, D.dmg, Vector3.ZERO, D.name)
		if p and randf() < .05 or dmgd > 0:
			dmgd = 0
			goal = game.gen.center(randi() % game.gen.cells.size())
			path.clear()
			set_st(5)
			return
		if carry == null or not is_instance_valid(carry) or not game.objs.has(carry.id):
			carry = null
			var bd := 9.0
			for o in game.objs.values():
				if o.worth() and o.raft == null and o.grab_n == 0 and o.position.y < position.y + .9 and not game.on_scale(o.position):
					var d: float = o.position.distance_to(position)
					if d < bd:
						bd = d
						carry = o
	if carry:
		if position.distance_to(carry.position) > .7:
			st = 2
			move_to(carry.position, D.run, dt)
			if t > 9:
				t = 0
				carry = null
		else:
			st = 3
			face(carry.position, dt)
			if t > .9:
				t = 0
				game.set_value(carry, carry.value - maxi(8, int(carry.full * .035)), true)
				game.rpc_snd.rpc("rat", position, -8.0, 0.0)
	else:
		st = 0
		wander(dt, D.spd)
func _umbra(dt: float, tick: bool) -> void:
	match st:
		0:
			var p = game.nearest_player(position, 3.4)
			if p and cd <= 0 and game.los(position, p.position):
				target = p
				set_st(5)
				game.rpc_snd.rpc("rustle", position, 2.0, .8)
				return
			if game.watched(position):
				return
			wander(dt, D.spd)
		1:
			if game.watched(position) or move_to(goal, D.spd, dt):
				set_st(0)
		5:
			if t < .45:
				return
			if target and target.alive:
				move_to(target.position, D.run, dt)
			if tick:
				for p in game.players.values():
					if p.alive and dist(p) < D.reach and not hitset.has(p.slot):
						hitset[p.slot] = 1
						var to: Vector3 = (p.position - position)
						to.y = 0
						game.hurt(p, D.dmg, to.normalized() * 13 + Vector3(0, 5, 0), D.name)
			if t > 3.6:
				hitset.clear()
				cd = 6
				set_st(0)
				tm = 0
		_:
			set_st(0)
func _conch(dt: float, tick: bool) -> void:
	match st:
		0:
			wander(dt, D.spd)
			if tick and cd <= 0:
				for p in game.players.values():
					if p.lamp and p.alive and dist(p) < D.sight and not p.under_table() and game.los(position, p.position):
						target = p
						set_st(5)
						return
		5:
			if target:
				face(target.position, dt)
			if target and not target.lamp and t < 1.3:
				set_st(0)
				cd = 1.0
				return
			if t > 1.4:
				set_st(6)
				game.noise(position, 60.0, self)
				game.rpc_snd.rpc("shriek", position, 4.0, 1.0)
				game.rpc_shake.rpc(position, 14.0)
		6:
			if t > 1.6:
				cd = D.cd
				set_st(0)
		_:
			set_st(0)
func _moth(dt: float, tick: bool) -> void:
	if st in [0, 1]:
		if tick:
			var b = null
			var bd := 99.0
			for p in game.players.values():
				if p.alive and p.lamp and dist(p) < D.sight and dist(p) < bd and game.los(position, p.position):
					b = p
					bd = dist(p)
			if b:
				_spot(b)
				return
		if st == 0:
			wander(dt, D.spd)
		elif move_to(goal, D.spd, dt):
			set_st(0)
	elif st == 2:
		if target == null or not target.alive or not target.lamp:
			lost += dt
			if lost > .8:
				target = null
				set_st(0)
				tm = 0
				return
		elif not game.los(position, target.position):
			lost += dt * .3
			if lost > 3:
				target = null
				set_st(0)
				return
		else:
			lost = 0
		if target and dist(target) < D.reach:
			face(target.position, dt)
			if cd <= 0:
				cd = D.cd
				game.hurt(target, D.dmg, Vector3.ZERO, D.name)
				game.drain(target, 14)
		elif target:
			move_to(target.position, D.run, dt)
	else:
		set_st(0)
func _watch(dt: float, tick: bool) -> void:
	match st:
		0, 1:
			if st == 0:
				wander(dt, D.spd)
			elif move_to(goal, D.spd * 1.4, dt):
				set_st(0)
			if tick and cd <= 0:
				for p in game.players.values():
					if p.alive and dist(p) < D.sight and game.los(position, p.position):
						cnt = 0
						set_st(5)
						return
		5:  # 三声锣
			if t > cnt * .95:
				cnt += 1
				game.rpc_snd.rpc("gong", position, 3.0, .8 + cnt * .12)
				if cnt == 1:
					game.rpc_tip.rpc("敲更人敲锣了，三声之后别动！")
			if cnt >= 4:
				set_st(6)
		6:
			if tick and t > .3:
				for p in game.players.values():
					if p.alive and dist(p) < D.sight and p.speed_now > .7 and not p.under_table() and game.los(position, p.position):
						_spot(p)
						tm = 7
						return
			if t > 3.2:
				cd = 9
				set_st(0)
				game.rpc_snd.rpc("clack", position, 0.0, 1.0)
		2:
			tm -= dt
			if tm <= 0:
				cd = 8
				target = null
				set_st(0)
				return
			chase(dt, D.run)
		3:
			_basic(dt, tick, .45)
func _clay(dt: float, tick: bool) -> void:
	if tick:
		aux = 1 if game.watched(position) else 0
	if aux:
		if st == 3:
			set_st(2)
			return
	if st == 3:
		if t > .15:
			strike(D.reach * 1.3, D.dmg, 5, -1)
			game.rpc_snd.rpc("hit_hard", position, 0.0, .7)
			cd = D.cd
			set_st(2)
		return
	if st == 2 and target and cnt == 0 and lost < 1:
		cnt = 1
	_basic(dt, tick, .2)
	if st == 2 and tick and randf() < .16:
		game.rpc_snd.rpc("scrape", position, -4.0, 0.0)
func _puppet(dt: float, tick: bool) -> void:
	match st:
		5:
			if target == null or not target.alive:
				set_st(0)
				cd = 3
				return
			position.x = lerpf(position.x, target.position.x, dt * 6)
			position.z = lerpf(position.z, target.position.z, dt * 6)
			game.lift(target, .3)
			if cd <= 0:
				cd = D.cd
				game.hurt(target, D.dmg, Vector3.ZERO, D.name)
			var freed := false
			for p in game.players.values():
				if p != target and p.alive and p.grab == 60000 + target.slot:
					tm += dt
					if tm > 1.0:
						freed = true
			if freed or dmgd > 22 or t > (6.5 if game.players.size() > 1 else 3.2):
				target = null
				stun = 2.5
				set_st(4)
				cd = 5
		3:
			if t > .5:
				if target and target.alive and dist(target) < D.reach * 1.2 and target.roll <= 0:
					dmgd = 0
					tm = 0
					game.rpc_tip.rpc("%s 被吊起来了！打戏子或用潮线拽人！" % target.pname)
					set_st(5)
				else:
					cd = 1.5
					set_st(2)
		_:
			_basic(dt, tick, .5)
func _mimic(dt: float, tick: bool) -> void:
	if st in [0, 1, 6]:  # 伪装：像队友一样跟随
		aux = int(tm) % 3 if false else aux
		if tick:
			var p = game.nearest_player(position, 14.0)
			if p and game.los(position, p.position):
				if st != 6:
					set_st(6)
					target = p
					aux = randi() % maxi(1, game.players.size())
					if game.players.size() > 1:
						while aux == p.slot:
							aux = randi() % 3
				var alone := true
				for o in game.players.values():
					if o != p and o.alive and dist(o) < 7:
						alone = false
				if t > 6.0 and dist(p) < 2.4 and (alone or t > 16) or dmgd > 0:
					dmgd = 0
					_spot(p)
					lost = 0
					game.rpc_snd.rpc("growl", position, 4.0, 1.3)
		if st == 6 and target and target.alive:
			if dist(target) > (3.4 if t < 6 else 1.8):
				move_to(target.position, D.spd * (1.4 if dist(target) > 6 else 1.0), dt)
			else:
				face(target.position, dt)
			if dist(target) > 18:
				set_st(0)
		elif st == 6:
			set_st(0)
		else:
			wander(dt, D.spd)
	else:
		_basic(dt, tick, .4)
		if st == 2 and t > 14:
			target = null
			set_st(0)
func _debt(dt: float, tick: bool) -> void:
	if carry and (not is_instance_valid(carry) or not game.objs.has(carry.id)):
		carry = null
		set_st(0)
	if st == 5:  # 夹带逃走
		if carry == null:
			set_st(0)
			return
		carry.sleeping = false
		carry.gravity_scale = 0
		carry.held_by = 100 + id
		var f := position + Vector3(-sin(yaw), 0, -cos(yaw)) * .7 + Vector3(0, 1.2, 0)
		carry.linear_velocity = (f - carry.position) * 12
		carry.pv = carry.linear_velocity
		if move_to(goal, D.run * .8, dt) or t > 14 or carry.position.distance_to(position) > 4:
			_drop()
			set_st(0)
			cd = 8
			tm = 0
		return
	if tick and st in [0, 1, 2] and cd <= 0 and lost < 90:
		var b = null
		var bv := 400
		for o in game.objs.values():
			if o.worth() and o.value > bv and o.base_mass < 30 and o.position.distance_to(position) < D.sight and not game.on_scale(o.position) and game.los(position, o.position):
				b = o
				bv = o.value
		if b:
			st = 2
			target = null
			if position.distance_to(b.position) < D.reach:
				carry = b
				game.force_drop(b.id)
				goal = _far()
				path.clear()
				set_st(5)
				game.rpc_snd.rpc("jingle", position, 2.0, 1.0)
				game.rpc_tip.rpc("催账鬼抢走了 %s！打它就会松手" % b.disp)
				return
			goal = b.position
	if st == 2 and target == null:
		if move_to(goal, D.run, dt):
			set_st(0)
			return
	else:
		_basic(dt, tick, .5)
func _far() -> Vector3:
	var b := position
	var bd := 0.0
	for i in range(1, game.gen.cells.size()):
		var c: Vector3 = game.gen.center(i)
		if c.distance_to(position) * randf_range(.6, 1) > bd:
			bd = c.distance_to(position)
			b = c
	return b
func _flute(dt: float, tick: bool) -> void:
	if st == 5:
		var any := false
		for p in game.players.values():
			if p.alive and dist(p) < D.reach and game.los(position, p.position):
				any = true
				face(p.position, dt, 3)
				var to: Vector3 = position - p.position
				to.y = 0
				if tick:
					game.push(p, to.normalized() * .62)
				if dist(p) < 2.0 and cd <= 0:
					cd = D.cd
					game.hurt(p, D.dmg, Vector3.ZERO, D.name)
		lost = 0.0 if any else lost + dt
		if lost > 2.0 or t > 12:
			cd = 4
			target = null
			set_st(0)
			tm = 0
		return
	if st == 3:
		set_st(5)
		lost = 0
		return
	if st == 2 and target and dist(target) < D.reach * .8 and cd <= 0 and lost < .2:
		set_st(5)
		return
	_basic(dt, tick, .1)

# ======================= 表现 =======================
func net_push(tt: int, p: Vector3, y: float, s: int, a: int) -> void:
	if buf.size() and tt <= buf[-1][0]:
		return
	buf.append([tt, p, y, s, a])
	if buf.size() > 14:
		buf.pop_front()
func net_lerp(tt: float) -> void:
	if buf.is_empty():
		return
	while buf.size() > 2 and buf[1][0] <= tt:
		buf.pop_front()
	var a = buf[0]
	var b = buf[mini(1, buf.size() - 1)]
	var f := clampf((tt - a[0]) / maxf(1, b[0] - a[0]), 0, 1.1)
	var np: Vector3 = a[1].lerp(b[1], f)
	vsp = lerpf(vsp, Vector2(np.x - position.x, np.z - position.z).length() / maxf(.001, get_process_delta_time()), .2)
	position = np
	yaw = lerp_angle(a[2], b[2], f)
	if st != 7:
		st = b[3]
		aux = b[4]
var _pp := Vector3.ZERO
func _process(dt: float) -> void:
	at += dt
	if host:
		vsp = lerpf(vsp, Vector2(position.x - _pp.x, position.z - _pp.z).length() / maxf(dt, .001), .2)
		_pp = position
	hitfx = maxf(0, hitfx - dt * 4)
	mat.set_shader_parameter("flash", hitfx)
	root.rotation.y = yaw
	var w := sin(at * (3.0 + vsp * 2.0))
	var k := clampf(vsp / 3.0, 0, 1)
	if pst != st:
		_on_state()
		pst = st
	voice -= dt
	if voice < 0 and st != 7:
		voice = randf_range(6, 14) if st < 2 else randf_range(2.5, 5)
		if key in ["drown", "anchor", "mimic", "rat", "debt", "puppet"] and not (key == "mimic" and st in [0, 1, 6]):
			Sfx.at(D.snd if key != "anchor" or st == 2 else "growl", global_position, -7)
	if st == 7:
		root.scale = root.scale.lerp(Vector3(1.3, .02, 1.3), minf(1, dt * 6))
		return
	var stv := st == 4
	root.rotation.z = sin(at * 30) * .06 if stv else 0.0
	match key:
		"rat":
			N.b.position.y = .16 + absf(w) * .06 * k
			N.tail.rotation.y = sin(at * 9) * .5
			N.b.rotation.x = sin(at * 22) * .2 if st == 3 else 0.0
		"umbra":
			var op := 1.0 if st == 5 else 0.0
			for i in 8:
				N["r%d" % i].rotation.x = lerpf(N["r%d" % i].rotation.x, -1.45 * op - .06, dt * 9)
			N.pole.rotation.y += dt * 14 * op
			N.pole.position.y = absf(w) * .16 * k
			N.eye.visible = op > 0
		"conch":
			var s := 1.0 + (sin(at * 40) * .05 if st == 6 else (t if host else at) * 0.0)
			N.b.scale = N.b.scale.lerp(Vector3.ONE * (s * (1.25 if st == 5 else 1.0)), dt * 5)
			for q in [-1, 1]:
				N["e%d" % q].rotation.z = sin(at * 2 + q) * .2
				N["e%d" % q].scale = Vector3.ONE * (1.6 if st in [5, 6] else 1.0)
		"moth":
			N.b.position.y = 1.7 + sin(at * 2.3) * .25
			for q in [-1, 1]:
				N["w%d" % q].rotation.z = q * sin(at * 26) * .8
		"watch":
			N.b.position.y = absf(w) * .05 * k
			N.c.rotation.y = -absf(sin(at * 3.3)) * .8 if st == 5 else 0.0
			N.h.rotation.z = lerpf(N.h.rotation.z, (.5 if st == 6 else 0.0), dt * 6)
			N.b.rotation.x = -.25 * k if st == 2 else 0.0
			mat.set_shader_parameter("tint", Color(1.8, .6, .5) if st in [6, 2, 3] else Color.WHITE)
		"clay":
			if not (host and aux == 1):
				for q in [-1, 1]:
					N["a%d" % q].rotation.x = lerpf(N["a%d" % q].rotation.x, (1.5 if st >= 2 else .1) + q * .1, dt * 9)
		"puppet":
			N.b.position.y = lerpf(N.b.position.y, (2.0 if st == 5 else 1.35) + sin(at * 1.7) * .12, dt * 4)
			N.b.rotation.z = sin(at * 2.1) * .18
			for q in [-1, 1]:
				N["a%d" % q].rotation.z = q * (.4 + sin(at * (9 if st == 5 else 2) + q) * .5)
		"drown", "mimic":
			for q in [-1, 1]:
				N["a%d" % q].rotation.x = (1.4 if st >= 2 else .5) + sin(at * 2 + q) * .15 + (sin(minf(1, t if host else at) * 6) * .7 if st == 3 else 0.0)
			N.b.rotation.z = sin(at * 2.4) * .08
			N.b.rotation.x = -.14
			if key == "mimic":
				var dis := st in [0, 1, 6]
				root.visible = not dis
				disguise.root.visible = dis
				if dis:
					Player.pose(disguise, dt, yaw, 0, vsp, false, false, false, false)
		"anchor":
			N.b.position.y = absf(w) * .08 * k
			N.b.rotation.z = w * .05 * k
			N.a.rotation.x = lerpf(N.a.rotation.x, 2.6 if st == 3 and (aux == 0) else (.2 if st == 3 else .5 + w * .2), dt * (4 if aux == 0 else 18))
			N.a2.rotation.x = -w * .5 * k
		"debt":
			N.b.position.y = sin(at * 1.6) * .08
			for q in [-1, 1]:
				N["a%d" % q].rotation.x = lerpf(N["a%d" % q].rotation.x, 1.7 if st in [3, 5] else .25 + sin(at * 2 + q) * .15, dt * 8)
		"flute":
			N.b.rotation.z = sin(at * 1.4) * .07 * (2 if st == 5 else 1)
			if snd:
				if st == 5 and not snd.playing:
					snd.play()
				elif st != 5 and snd.playing:
					snd.stop()
func _on_state() -> void:
	if key == "mimic" and disguise and st in [0, 1, 6]:
		var sl := aux % 3
		if sl != disguise.get("sl", 0):
			var old: Node3D = disguise.root
			disguise = Player.lantern(Data.PCOL[sl])
			disguise.sl = sl
			add_child(disguise.root)
			old.queue_free()
	if st == 3 and key != "rat":
		Sfx.at("growl" if D.tier > 1 else "swing", global_position, -2, 1.2 if D.tier == 2 else .8)
	if st == 7:
		Sfx.at("death", global_position, -2, .7)
