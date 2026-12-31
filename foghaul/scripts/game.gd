class_name Game
extends Node3D
## 世界、规则与同步。主机权威：物理/怪物/经济；客户端权威：自身移动
var hud: Hud
var font: Font
var gen: LevelGen
var lv: LevelBuild
var phase := "menu"
var mod := "none"
var theme := {}
var players := {}
var objs := {}
var mons := {}
var rafts := []
var meP: Player
var recs := {}                       # uid -> 永久记录(主机)
var run := {level=1, money=0, box=[], earned=0, stats={}, slot=0, choices=[], raftlets=0}
var scales := []                     # {p, st:0锁 1待敲 2收货 3落罩 4完成, q, v, t}
var tide := false
var ltime := 0.0
var warned := false
var leave_t := -1.0
var nid := 1
var nmid := 1
var plan := {}
var budget := 0
var spawnq := []
var loaded := {}
var starting := false
var seed_ := 0
var over_t := -1.0
var ring_t := 0.0
var snap_t := 0.0
var send_t := 0.0
var toff := 0.0
var tinit := false
var last_snap := 0
var rr := 0
var dirty := false
var env: Environment
var cull_t := 0.0
var fogfar := 26.0
var bellm := []
var fxp := []
var omnis := []
var spec_i := 0
var specy := 0.0
var specp := -.3
var speccam: Camera3D
var horn_force := 0
var building := false
var throwcd := {}
var held_t := {}
var wick_t := {}
var cur_scale := -1
var last_pay := 0
signal phase_changed

func _ready() -> void:
	font = load("res://assets/font.otf")
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 3
	env.fog_depth_end = 26
	env.fog_depth_curve = .9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.25
	we.environment = env
	add_child(we)
	speccam = Camera3D.new()
	speccam.far = 60
	add_child(speccam)
	for i in 3:
		var o := OmniLight3D.new()
		o.light_cull_mask = 2
		o.omni_range = 8
		o.visible = false
		add_child(o)
		omnis.append(o)
	Net.peer_gone.connect(_gone)
	Net.peer_ready.connect(_joined)
	Net.left.connect(_on_left)
func leave() -> void:
	bid += 1
	building = false
	starting = false
	_clear()
	phase = "menu"
	phase_changed.emit()
func _on_left(_r: String) -> void:
	if phase != "menu":
		leave()
func frozen() -> bool:
	return building or phase == "menu" or (hud and hud.modal())
func by_slot(s: int) -> Player:
	for p in players.values():
		if p.slot == s:
			return p
	return null
func np() -> int:
	return maxi(1, Net.players.size())
# =================== 流程(主机) ===================
func host_new(slot: int, cont: bool) -> void:
	run = {level=1, money=0, box=[], earned=0, stats={}, slot=slot, choices=[], raftlets=0}
	recs = {}
	if cont:
		var d := Store.load_run(slot)
		if d.size():
			for k in d.run:
				run[k] = d.run[k]
		if d.size():
			recs = d.recs
		for k in ["level", "money", "earned", "raftlets"]:
			run[k] = int(run[k])
	go_hub()
func rec(uid: String) -> Dictionary:
	if not recs.has(uid):
		recs[uid] = {ups={}, inv=[null, null, null], hp=100, crown=false, n=0}
	return recs[uid]
func save_run() -> void:
	run.slot = int(run.slot)
	Store.save_run(run.slot, {run=run, recs=recs, date=Time.get_datetime_string_from_system().replace("T", " ").left(16)})
func _roll_choices() -> void:
	var pool := []
	for t in Data.THEMES:
		if t.id != run.get("last", "") :
			pool.append(t.id)
	pool.shuffle()
	var ms := Data.MODS.keys()
	ms.erase("none")
	ms.shuffle()
	if run.level < 4:
		ms.erase("twin")
	run.choices = [[pool[0], "none"], [pool[1], ms[0] if run.level > 1 else "none"], [pool[2], ms[1] if run.level > 2 else "none"]]
func go_hub() -> void:
	_roll_choices()
	save_run()
	_start({phase="hub", seed=1, theme="dock", mod="none", cells=1, scales=0, level=run.level})
func start_level(i: int) -> void:
	if starting or phase != "hub" or not Net.host():
		return
	var c: Array = run.choices[i]
	run.last = c[0]
	plan = Data.level_plan(run.level, np(), c[1])
	_start({phase="level", seed=randi() & 0x7fffffff, theme=c[0], mod=c[1], cells=plan.cells, scales=plan.scales, level=run.level})
func go_ring() -> void:
	_start({phase="ring", seed=2, theme="opera", mod="none", cells=1, scales=0, level=run.level})
func _start(d: Dictionary) -> void:
	starting = true
	loaded = {}
	d.money = run.money
	d.choices = run.choices
	cfg = d
	Net.info = {level=run.level, phase=d.phase}
	if Net.active:
		c_build.rpc(d)
	_build(d)
var cfg := {}
@rpc("authority", "call_remote", "reliable")
func c_build(d: Dictionary) -> void:
	cfg = d
	_build(d)
func _clear() -> void:
	for o in objs.values():
		o.queue_free()
	for m in mons.values():
		m.queue_free()
	for p in players.values():
		p.queue_free()
	for b in bellm:
		b.queue_free()
	if lv:
		lv.queue_free()
	objs = {}
	mons = {}
	players = {}
	rafts = []
	scales = []
	bellm = []
	lv = null
	meP = null
	gen = null
	tide = false
	leave_t = -1
	ltime = 0
	over_t = -1
	cur_scale = -1
	spawnq = []
	wick_t = {}
	horn_force = 0
	tinit = false
	throwcd = {}
	held_t = {}
var bid := 0
func _build(d: Dictionary) -> void:
	bid += 1
	var my := bid
	building = true
	phase = d.phase
	phase_changed.emit()
	hud.loading(d)
	_clear()
	mod = d.mod
	theme = Data.theme(d.theme)
	seed_ = d.seed
	run.level = d.level
	run.money = d.money
	run.choices = d.choices
	await get_tree().process_frame
	await get_tree().process_frame
	if my != bid:
		return
	gen = LevelGen.new()
	if d.phase != "level":
		_special_map(d.phase)
	else:
		gen.generate(d.seed, theme, d.cells, d.scales, mod == "dark")
	var fc := Color(theme.fog)
	if d.phase == "hub":
		fc = Color("14202a")
	env.background_color = fc
	env.fog_light_color = fc
	env.ambient_light_color = fc.lightened(.35)
	env.ambient_light_energy = .7
	fogfar = (15.0 if mod == "fog" else (22.0 if mod == "dark" else 27.0))
	env.fog_depth_end = fogfar
	env.fog_depth_begin = 1.5 if mod == "fog" else 4.0
	var b := LevelBuild.new()
	add_child(b)
	lv = b
	await b.build(gen, mod == "dark")
	if my != bid:
		b.queue_free()
		return
	for i in gen.scales.size():
		_bell(i)
	Sfx.amb(theme.amb if d.phase == "level" else "amb_sea")
	Sfx.music("music_hub" if d.phase == "hub" else ("music_chase" if d.phase == "ring" else ""))
	building = false
	if Net.host():
		_loaded(1)
	else:
		c_loaded.rpc_id(1, seed_)
func _special_map(ph: String) -> void:
	gen.generate(1, theme, 1, 0)
	for z in range(1, 13):
		for x in range(1, 13):
			var deck := x >= 4 and x <= 9 and z >= 3 and z <= 10
			var i := gen.idx(x, z)
			if ph == "hub" and not deck:
				gen.t[i] = 126
			if ph == "ring" and (x < 3 or x > 10 or z < 3 or z > 10):
				gen.t[i] = 88
			gen.ch[i] = 5.0
	gen._heights()
	gen.lamps = [Vector3(3.5, 3.4, 3.5), Vector3(10.5, 3.4, 10.5), Vector3(7, 3.8, 7)]
	if ph == "ring":
		gen.cells[0].type = "room"
func _bell(i: int) -> void:
	var p: Vector3 = gen.scales[i]
	var n := MK.inst([["l", Vector3(0, 0, 0), [[.3, 0], [.25, .08], [.18, .36], [.06, .46], [0, .46]], "d8a848"], ["s", Vector3(0, -.02, 0), Vector3(.07, .07, .07), "60401a"]], "bell")
	n.position = bell_pos(i) + Vector3(0, 1.2, 0)
	add_child(n)
	bellm.append(n)
	var po := MK.inst([["b", Vector3(0, .85, 0), Vector3(.1, 1.7, .1), "5a3820"], ["b", Vector3(0, 1.7, .12), Vector3(.1, .1, .5), "5a3820"]], "bellpost")
	po.position = bell_pos(i) - Vector3(0, 0, .3)
	add_child(po)
	bellm.append(po)
	var lid := MK.inst([["l", Vector3(0, 0, 0), [[2.35, 0], [2.3, .3], [2.1, 1.3], [1.2, 2.0], [.3, 2.2], [0, 2.2]], "b88838"]], "lid")
	lid.position = p + Vector3(0, 6.5, 0)
	lid.visible = false
	add_child(lid)
	bellm.append(lid)
	var l := Label3D.new()
	l.font = font
	l.font_size = 72
	l.pixel_size = .006
	l.outline_size = 16
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = p + Vector3(0, 2.7, 0)
	l.visibility_range_begin = 4.5
	add_child(l)
	bellm.append(l)
func bell_pos(i: int) -> Vector3:
	return gen.scales[i] + Vector3(2.6, 0, 0)
@rpc("any_peer", "call_remote", "reliable")
func c_loaded(s: int) -> void:
	if s == seed_:
		_loaded(multiplayer.get_remote_sender_id())
func _loaded(pid: int) -> void:
	loaded[pid] = true
	if not starting:
		if pid != 1:
			_late(pid)
			return
	if building:
		return
	for k in Net.players:
		if not loaded.has(k):
			if pid == 1:
				get_tree().create_timer(25).timeout.connect(_force_begin.bind(seed_))
			return
	_begin()
func _force_begin(s: int) -> void:
	if starting and not building and s == seed_:
		_begin()
func _begin() -> void:
	if not starting:
		return
	starting = false
	for pid in Net.players:
		_add_player(pid)
	if not Net.active:
		_add_player(1)
	if phase == "level":
		_populate()
	elif phase == "hub":
		for i in run.box.size():
			_spawn("i:" + run.box[i][0], gen.ferry + Vector3(-1.5 + i * .5, .6, 3), 0, {n=run.box[i][1]})
	if phase == "hub":
		run.box = []
	ring_t = 45.0
	_full()
func _add_player(pid: int) -> void:
	var inf: Dictionary = Net.players.get(pid, {name=Store.s.name, uid=Store.s.uid, slot=0})
	var r := rec(inf.uid)
	r.name = inf.name
	var a: float = TAU * inf.slot / 3.0
	var pos := gen.ferry + Vector3(cos(a), 0, sin(a)) * (3.0 if phase == "ring" else 1.3) + Vector3(0, .1, 0)
	var mh := 100 + 20 * int(r.ups.get("hp", 0))
	st[pid] = {name=inf.name, uid=inf.uid, slot=inf.slot, hp=clampi(int(r.hp), 1, mh) if phase == "level" else mh, maxhp=mh, alive=true, inv=r.inv.duplicate(true), sel=-1, ups=r.ups, crown=r.crown, pos=pos}
	if phase == "ring":
		st[pid].inv = [{id="wok", n=999}, null, null]
		st[pid].sel = 0
var st := {}                # 主机：pid -> 状态
func _full(to := 0) -> void:
	for k in st.keys():
		if not Net.players.has(k) and Net.active:
			st.erase(k)
	var ol := []
	for o in objs.values():
		ol.append(o.info())
	var ml := []
	for m in mons.values():
		if m.st != 7:
			ml.append([m.id, m.key, m.position])
	var dl := []
	for d in lv.door_nodes:
		dl.append(d.get("ang", 0.0) if d.open else 0.0)
	var f := {st=st, objs=ol, mons=ml, scales=scales, doors=dl, tide=tide, money=run.money, seed=seed_, raftlets=run.raftlets, box=run.box}
	if to == 0:
		if Net.active:
			c_full.rpc(f)
		_apply_full(f)
	else:
		c_full.rpc_id(to, f)
@rpc("authority", "call_remote", "reliable")
func c_full(f: Dictionary) -> void:
	if f.seed == seed_ and not building:
		_apply_full(f)
func _apply_full(f: Dictionary) -> void:
	st = f.st
	run.money = f.money
	scales = f.scales
	tide = f.tide
	run.raftlets = f.raftlets
	run.box = f.box
	if not Net.host():
		for o in objs.values():
			o.queue_free()
		objs = {}
		rafts = []
		for d in f.objs:
			_mk(d)
		for m in f.mons:
			_mkmon(m[0], m[1], m[2])
	for i in f.doors.size():
		if f.doors[i] != 0:
			lv.set_door(i, f.doors[i], true)
	_sync_players()
	_scale_vis()
	hud.started()
func _sync_players() -> void:
	for pid in players.keys():
		if not st.has(pid):
			players[pid].queue_free()
			players.erase(pid)
	for pid in st:
		if not players.has(pid):
			var p := Player.new()
			add_child(p)
			p.setup(self, pid, st[pid].slot, st[pid].name, pid == Net.me())
			p.position = st[pid].pos
			p.safe = p.position
			players[pid] = p
			if p.local:
				meP = p
				p.sta = 60
				if phase == "hub":
					p.yaw = PI
		players[pid].apply(st[pid])
	hud.refresh()
func mark() -> void:
	dirty = true
@rpc("authority", "call_remote", "reliable")
func c_st(s: Dictionary, money: int, rl: int) -> void:
	if building or gen == null:
		return
	else:
		st = s
		run.money = money
		run.raftlets = rl
		_sync_players()
func _late(pid: int) -> void:  # 中途加入/重连
	if not Net.players.has(pid):
		return
	_add_player(pid)
	if phase == "level":
		var u: String = st[pid].uid
		if run.get("dead", {}).has(u):
			st[pid].alive = false
			st[pid].hp = 0
			st[pid].inv = [null, null, null]
		st[pid].pos = gen.ferry + Vector3(0, .1, 0)
	_full(pid)
	mark()
func _joined(pid: int) -> void:
	if phase != "menu":
		loaded.erase(pid)
		var d := cfg.duplicate()
		d.money = run.money
		c_build.rpc_id(pid, d)
func _gone(pid: int) -> void:
	if not st.has(pid):
		return
	var s: Dictionary = st[pid]
	var r := rec(s.uid)
	if phase == "level":
		r.inv = s.inv
		r.hp = maxi(1, s.hp)
	hud.toast("%s 掉线了，可随时重连" % s.name)
	c_toast.rpc("%s 掉线了" % s.name)
	st.erase(pid)
	if players.has(pid):
		players[pid].queue_free()
		players.erase(pid)
	mark()
	if starting:
		_loaded(1)

# =================== 生成(主机) ===================
func _spawn(k: String, p: Vector3, v: int, ex := {}) -> Loot:
	var d := {id=nid, k=k, p=p, v=v, f=v}
	d.merge(ex, true)
	nid = nid % 59000 + 1
	var o := _mk(d)
	if not starting and Net.active:
		c_spawn.rpc(d)
	return o
@rpc("authority", "call_remote", "reliable")
func c_spawn(d: Dictionary) -> void:
	if not building and gen:
		_mk(d)
func _mk(d: Dictionary) -> Loot:
	if objs.has(d.id):
		return objs[d.id]
	var o := Loot.new()
	o.setup(self, d, Net.host())
	add_child(o)
	objs[o.id] = o
	if o.spec == "raft":
		rafts.append(o)
	return o
func _del(id: int) -> void:
	if not objs.has(id):
		return
	var o: Loot = objs[id]
	objs.erase(id)
	rafts.erase(o)
	o.queue_free()
@rpc("authority", "call_remote", "reliable")
func c_del(id: int) -> void:
	_del(id)
func remove(o: Loot) -> void:
	if Net.active:
		c_del.rpc(o.id)
	_del(o.id)
func _populate() -> void:
	run.dead = {}
	var pool := []
	var heavy := []
	var curse := []
	for k in Data.LOOT:
		var L: Array = Data.LOOT[k]
		if L[5] == "-":
			continue
		if L[6] in ["noisy", "boom", "float", "greedy", "magnet", "heal"]:
			curse.append(k)
		elif L[5] == "" or L[5] == theme.id:
			for w in (3 if L[5] == theme.id else 1):
				(heavy if L[3] >= 9 else pool).append(k)
	var sp: Array = gen.spots.duplicate()
	sp = sp.filter(func(s): return gen.cells[s.cell].type != "ferry")
	sp.shuffle()
	var tot := 0.0
	var bigs := sp.filter(func(s): return s.big)
	var smalls := sp.filter(func(s): return not s.big)
	var i := 0
	var nc := 0
	var maxc = 1 + run.level / 3
	while (tot < plan.total or i < gen.cells.size() * 2.4) and (bigs.size() or smalls.size()) and i < 90:
		i += 1
		var big: bool = bigs.size() > 0 and (i % 6 == 0 or smalls.is_empty())
		var s: Dictionary = (bigs if big else smalls).pop_back()
		var k: String
		if nc < maxc and i % 9 == 4 and not big:
			k = curse[randi() % curse.size()]
			nc += 1
		else:
			k = (heavy if big else pool)[randi() % (heavy if big else pool).size()]
		if s.has("shelf"):
			for _t in 8:
				if _small(k):
					break
				else:
					k = pool[randi() % pool.size()]
			if not _small(k):
				k = "cup"
		var L: Array = Data.LOOT[k]
		var v := int(randf_range(L[1], L[2]) * .78 * plan.pay * (1.0 + .06 * (run.level - 1)))
		tot += v
		var o := _spawn(k, s.p, v)
		o.position.y += maxf(0, o.ext.y - .3)
		if big:
			o.rotation.y = randi() % 4 * PI / 2
	for f in 2 + np() / 2:
		if smalls.size():
			_spawn("i:" + ["soup_s", "cracker", "soup_s", "lime"][randi() % 4], smalls.pop_back().p, 0, {n=1})
	var fp := gen.ferry
	_spawn("raft", fp + Vector3(0, .6, -1.8), 0)
	for j in run.raftlets:
		_spawn("raftlet", fp + Vector3(-1.6 + 1.1 * j, .6, 2.6), 0)
	for b in run.box:
		_spawn("i:" + b[0], fp + Vector3(randf_range(-2, 2), .6, randf_range(1.5, 3)), 0, {n=b[1]})
	run.box = []
	var ns := gen.scales.size()
	scales = []
	plan.quota = minf(plan.quota * plan.pay, tot * .62)
	for j in ns:
		scales.append({st=1 if j == 0 else 0, q=int(plan.quota / ns / 10) * 10, v=0, t=0.0})
	# 怪物排期
	budget = plan.budget
	var cand := []
	for k in Data.MON:
		if Data.MON[k].lv <= run.level:
			cand.append(k)
	spawnq = []
	var tier3 := 0
	var used := {}
	if mod == "twin":
		var t3 := cand.filter(func(k): return Data.MON[k].tier == 3)
		for _j in 2:
			if t3.size():
				spawnq.append([randf_range(30, 70), t3[randi() % t3.size()]])
	var tm := randf_range(18, 30)
	for _j in 60:
		if budget <= 0:
			break
		var k: String = cand[randi() % cand.size()]
		var c: int = Data.MON[k].cost
		if c > budget or used.get(k, 0) >= 2:
			continue
		if Data.MON[k].tier == 3:
			if tier3 >= 1 + run.level / 6:
				continue
			else:
				tier3 += 1
		budget -= c
		used[k] = used.get(k, 0) + 1
		spawnq.append([tm, k])
		tm += randf_range(14, 34)
func _small(k: String) -> bool:
	var L: Array = Data.LOOT[k]
	return L[3] <= 5 and MK.from(L[7], k).get_aabb().size.y < .75 and MK.from(L[7], k).get_aabb().size.x < .8
func spawn_mon(k: String, near := false) -> void:
	var best := Vector3.ZERO
	var bs := -1.0
	for _i in 14:
		var c := randi_range(1, gen.cells.size() - 1) if gen.cells.size() > 1 else 0
		var p := gen.center(c) + Vector3(randf_range(-4.5, 4.5), 0, randf_range(-4.5, 4.5))
		var o := lv.near_open(p)
		p = Vector3(o.x + .5, 0, o.y + .5)
		var d := 99.0
		var vis := false
		for q in players.values():
			if q.alive:
				d = minf(d, q.position.distance_to(p))
				vis = vis or gen.los(q.position, p)
		var sc := (d if not near else 40.0 - absf(d - 16.0)) - (50.0 if vis else 0.0) - (99.0 if d < 9 else 0.0) + randf() * 6 - (30.0 if gen.cells[gen.cell_index(p)].type == "ferry" else 0.0)
		if sc > bs or bs == -1.0:
			bs = sc
			best = p
	for i in int(Data.MON[k].pack):
		var id := nmid
		nmid = nmid % 250 + 1
		while mons.has(nmid):
			nmid = nmid % 250 + 1
		var q := best + Vector3(i % 2, 0, i / 2) * .5
		if Net.active:
			c_mon.rpc(id, k, q)
		_mkmon(id, k, q)
@rpc("authority", "call_remote", "reliable")
func c_mon(id: int, k: String, p: Vector3) -> void:
	if not building and gen:
		_mkmon(id, k, p)
func _mkmon(id: int, k: String, p: Vector3) -> void:
	if mons.has(id):
		mons[id].queue_free()
	var m := Monster.new()
	m.setup(self, id, k, p, Net.host())
	add_child(m)
	mons[id] = m
func mon_dead(m: Monster) -> void:
	run.stats.kill = int(run.stats.get("kill", 0)) + 1
	if m.key != "rat" or randf() < .3:
		_spawn("orb", m.position + Vector3(0, .8, 0), int(randf_range(.7, 1.2) * [200, 420, 900][m.D.tier - 1] * (1 + .05 * run.level)))
	spawnq.append([ltime + 150.0, m.key])
	spawnq.sort_custom(func(a, b): return a[0] < b[0])
	var id := m.id
	get_tree().create_timer(1.6).timeout.connect(_reap.bind(id, m.get_instance_id()))

# =================== 每帧 ===================
func _physics_process(dt: float) -> void:
	if phase == "menu" or building or gen == null:
		return
	if meP:
		meP.local_tick(dt)
	if Net.host():
		if not starting:
			_host_tick(dt)
	else:
		send_t += dt
		if send_t > .033 and meP:
			send_t = 0
			c_in.rpc_id(1, _pack_me())
func _host_tick(dt: float) -> void:
	ltime += dt
	for p in players.values():
		p.lifted = maxf(0, p.lifted - dt) if not p.local else p.lifted
		throwcd[p.pid] = maxf(0, throwcd.get(p.pid, 0) - dt)
	for o in objs.values():
		o.grab_n = 0
	for p in players.values():
		if p.alive and p.grab > 0 and p.grab < 60000 and objs.has(p.grab):
			objs[p.grab].grab_n += 1
	var turned := {}
	for p in players.values():
		if p.alive and p.grab > 0 and p.grab < 60000 and objs.has(p.grab):
			_pull(p, objs[p.grab], turned, dt)
	for o in objs.values():
		o.host_tick(dt)
	for m in mons.values():
		m.host_tick(dt)
	if phase == "level":
		_rules(dt)
	elif phase == "ring":
		_ring(dt)
	if dirty:
		dirty = false
		if Net.active:
			c_st.rpc(st, run.money, run.raftlets)
	if dirty == false:
		_sync_players_light()
	snap_t += dt
	if Net.active and snap_t >= .05:
		snap_t = 0
		_snapshot()
var _lst := ""
func _sync_players_light() -> void:
	var h := str(st.hash(), run.money)
	if h != _lst:
		_lst = h
		_sync_players()
func _pull(p: Player, o: Loot, turned: Dictionary, dt: float) -> void:
	var tgt := p.eye() + p.look() * p.gd
	o.sleeping = false
	if o.held_by >= 100:
		return
	if o.spec == "raft":
		var back: float = o.ext.z + .75
		var f := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
		var want := p.global_position + f * back
		var d := want - o.position
		d.y = 0
		if turned.has(o.id):
			return
		turned[o.id] = 1
		var v := (d * 7.0).limit_length(5.6)
		o.linear_velocity.x = lerpf(o.linear_velocity.x, v.x, .3)
		o.linear_velocity.z = lerpf(o.linear_velocity.z, v.z, .3)
		o.angular_velocity.y = clampf(wrapf(p.yaw - o.global_basis.get_euler().y, -PI, PI) * 7.0, -3.5, 3.5)
		return
	var F := p.strength()
	var c := o.global_position
	var err := tgt - c
	var vd := (err * 9.0).limit_length(6.5)
	var n := maxf(1, o.grab_n)
	var g := 16.0 * o.gravity_scale
	var f := (vd - o.linear_velocity) * o.mass * 13.0 / n + Vector3(0, o.mass * g / n, 0)
	f = f.limit_length(minf(F, o.mass * 95.0))
	o.apply_central_force(f)
	if not turned.has(o.id):
		turned[o.id] = 1
		var ratio := clampf(F * n / (o.mass * 16.0), 0, 1)
		var q := Quaternion(Vector3.UP, p.yaw) * p.grot
		var dq := q * o.quaternion.inverse()
		if dq.w < 0:
			dq = -dq
		var ax := dq.get_axis() if absf(dq.w) < .9999 else Vector3.UP
		var an := dq.get_angle()
		o.angular_velocity = o.angular_velocity.lerp((ax * an * 8.0).limit_length(7), .28 * ratio)
func closed_door_near(p: Vector3, r: float) -> int:
	for i in lv.door_nodes.size():
		var d: Dictionary = lv.door_nodes[i]
		if not d.open and Vector2(d.p.x - p.x, d.p.z - p.z).length() < r:
			return i
	return -1
func los(a: Vector3, b: Vector3) -> bool:
	if not gen.los(a, b):
		return false
	for d in lv.door_nodes:
		if d.open:
			continue
		var h := Vector2(0, 1) if d.ax == 1 else Vector2(1, 0)
		var c := Vector2(d.p.x, d.p.z)
		if Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), c - h, c + h) != null:
			return false
	return true
func watched(p: Vector3) -> bool:
	for q in players.values():
		if not q.alive:
			continue
		var d: Vector3 = p + Vector3(0, 1, 0) - q.eye()
		if d.length() < 24 and q.look().dot(d.normalized()) > .6 and los(q.position, p):
			return true
	return false
func nearest_player(p: Vector3, r: float) -> Variant:
	var b = null
	for q in players.values():
		if q.alive:
			var d: float = q.position.distance_to(p)
			if d < r:
				r = d
				b = q
	return b
func random_player() -> Variant:
	var a := players.values().filter(func(p): return p.alive)
	return a[randi() % a.size()] if a.size() else null
func on_scale(p: Vector3) -> bool:
	for s in gen.scales:
		if Vector2(p.x - s.x, p.z - s.z).length() < 2.5:
			return true
	return false
func in_ferry(p: Vector3) -> bool:
	return absf(p.x - gen.ferry.x) < 3.1 and absf(p.z - gen.ferry.z) < 4.0
# =================== 规则 ===================
func _rules(dt: float) -> void:
	while spawnq.size() and spawnq[0][0] < ltime:
		var e = spawnq.pop_front()
		if mons.size() < 16:
			spawn_mon(e[1])
	if mod == "rush" and not tide and ltime > 360:
		_tide("急潮来了！怪物变得狂暴！")
	for r in rafts:
		var v := 0
		for o in objs.values():
			if o.raft == r and o.worth():
				v += o.value
		r.raft_label(v)
		r.value = v
	for i in scales.size():
		var s: Dictionary = scales[i]
		if s.st not in [2, 3]:
			continue
		var v := 0
		for o in objs.values():
			if o.worth() and Vector2(o.position.x - gen.scales[i].x, o.position.z - gen.scales[i].z).length() < 2.35 and o.position.y < 3:
				v += o.value
		if v != s.v:
			s.v = v
			_push_scale(i)
		if s.st == 3:
			s.t -= dt
			if s.t <= 0:
				_cash(i)
	if fmod(ltime, 3.0) < dt:
		_check_possible()
	# 灯芯复活：放到船上或正在收货的秤台上
	var lit := players.values().any(func(q): return q.alive)  # 得有人活着，全灭不算
	for o in objs.values():
		if o.spec == "wick":
			var ok := lit and in_ferry(o.position)
			wick_t[o.id] = wick_t.get(o.id, 0.0) + dt if ok else 0.0
			if wick_t[o.id] > 2.0:
				_revive(o, 45)
	var alive := 0
	var aboard := 0
	for p in players.values():
		if p.alive:
			alive += 1
			if in_ferry(p.position):
				aboard += 1
	if leave_t > 0:
		leave_t -= dt
		if aboard == 0:
			leave_t = -1
			rpc_toast_all("船上没人，开船取消")
		elif leave_t <= 0:
			_depart()
			return
	if alive == 0 and players.size() > 0:
		if over_t < 0:
			over_t = 4.5
			rpc_toast_all("全队灯灭…")
		over_t -= dt
		if over_t <= 0:
			_gameover()
	else:
		over_t = -1
func _tide(msg: String) -> void:
	tide = true
	rpc_toast_all(msg)
	rpc_snd.rpc("horn", gen.ferry, 6.0, .6)
	c_tide.rpc()
	for i in 2 + run.level / 4:
		spawnq.append([ltime + 8 + i * 20, ["drown", "moth", "umbra", "rat"][randi() % 4]])
	spawnq.sort_custom(func(a, b): return a[0] < b[0])
	noise(meP.position if meP else gen.ferry, 30)
@rpc("authority", "call_local", "reliable")
func c_tide() -> void:
	tide = true
	Sfx.music("music_chase")
func _push_scale(i: int) -> void:
	c_scale.rpc(i, scales[i])
@rpc("authority", "call_local", "reliable")
func c_scale(i: int, s: Dictionary) -> void:
	if i < scales.size():
		scales[i] = s
		_scale_vis()
func _scale_vis() -> void:
	cur_scale = -1
	for i in scales.size():
		if bellm.size() < i * 4 + 4:
			return
		var s: Dictionary = scales[i]
		var l: Label3D = bellm[i * 4 + 3]
		if s.st in [1, 2, 3] and cur_scale < 0:
			cur_scale = i
		match int(s.st):
			0:
				l.text = "秤台未开"
				l.modulate = Color("8090a0")
			1:
				l.text = "敲钟开秤\n账额 %d 文" % s.q
				l.modulate = Color("ffd080")
			2:
				l.text = "%d / %d 文" % [s.v, s.q]
				l.modulate = Color("80ffb0") if s.v >= s.q else Color("ffd080")
			3:
				l.text = "落罩！快离开！"
				l.modulate = Color("ff6040")
			4:
				l.text = "已结账"
				l.modulate = Color("70a080")
	if hud:
		hud.refresh()
func use_bell(i: int) -> void:
	var s: Dictionary = scales[i]
	match int(s.st):
		0:
			return
		1:
			s.st = 2
			rpc_snd.rpc("bell", gen.scales[i], 4.0, 1.0)
			rpc_toast_all("秤台已开，把古物搬上铜盘")
			noise(gen.scales[i], 18)
		2:
			if s.v < s.q:
				rpc_snd.rpc("deny", gen.scales[i], 0.0, 1.0)
				rpc_toast_all("还差 %d 文" % (s.q - s.v))
				return
			s.st = 3
			s.t = 5.0
			rpc_snd.rpc("bell_big", gen.scales[i], 6.0, 1.0)
			noise(gen.scales[i], 24)
	_push_scale(i)
func _cash(i: int) -> void:
	var s: Dictionary = scales[i]
	var c: Vector3 = gen.scales[i]
	var sum := 0
	for o in objs.values():
		if Vector2(o.position.x - c.x, o.position.z - c.z).length() > 2.35 or o.position.y > 3:
			continue
		if o.worth():
			sum += o.value
			run.stats.items = int(run.stats.get("items", 0)) + 1
			remove(o)
		elif o.spec == "wick":
			_revive(o, 60)
	for p in players.values():
		if p.alive and Vector2(p.position.x - c.x, p.position.z - c.z).length() < 2.3:
			var d: Vector3 = p.position - c
			d.y = 0
			hurt(p, 40, d.normalized() * 14 + Vector3(0, 5, 0), "铜罩")
	s.st = 4
	s.v = sum
	run.money += sum
	run.earned += sum
	last_pay += sum
	_push_scale(i)
	rpc_cash.rpc(i, sum)
	mark()
	if i + 1 < scales.size():
		scales[i + 1].st = 1
		_push_scale(i + 1)
		rpc_toast_all("结账 %d 文！下一座秤台已亮起" % sum)
	else:
		_tide("账已结清！涨潮了，快回渡船！")
func _check_possible() -> void:
	var i := cur_scale
	if i < 0 or scales[i].st == 3:
		return
	var tot := 0
	for o in objs.values():
		if o.worth():
			tot += o.value
	var need := 0
	for j in range(i, scales.size()):
		need += scales[j].q
	if tot < need:
		var k := .9 * tot / maxf(1, need)
		for j in range(i, scales.size()):
			scales[j].q = int(scales[j].q * k / 10) * 10
			_push_scale(j)
		rpc_toast_all("古物损毁太多，掌柜骂骂咧咧地降了账额")
func _revive(o: Loot, hp_: int) -> void:
	var s := o.owner_slot
	var pos := o.position
	remove(o)
	for pid in st:
		if st[pid].slot == s and not st[pid].alive:
			st[pid].alive = true
			st[pid].hp = mini(hp_, st[pid].maxhp)
			run.get("dead", {}).erase(st[pid].uid)
			pos.y = maxf(gen.height_at(pos.x, pos.z), 0) + .1
			players[pid].position = pos
			players[pid].buf = []
			c_warp.rpc(pid, pos)
			rpc_snd.rpc("revive", pos, 4.0, 1.0)
			rpc_toast_all("%s 的灯重新亮了" % st[pid].name)
			mark()
@rpc("authority", "call_local", "reliable")
func c_warp(pid: int, p: Vector3) -> void:
	if players.has(pid):
		players[pid].position = p
		players[pid].velocity = Vector3.ZERO
		players[pid].buf = []
		players[pid].omni.visible = true
func horn() -> void:
	if not scales.all(func(s): return s.st == 4):
		rpc_toast_all("账额还没结清，不能开船")
		return
	var miss := []
	for p in players.values():
		if p.alive and not in_ferry(p.position):
			miss.append(p.pname)
	if miss.size() and ltime - horn_force > 8.0:
		horn_force = ltime
		rpc_toast_all("还差 %s 没上船！8秒内再按一次强行开船" % "、".join(miss))
		rpc_snd.rpc("horn", gen.ferry, 8.0, 1.2)
		return
	if leave_t < 0:
		leave_t = 5.0 if miss.is_empty() else 14.0
		rpc_snd.rpc("horn", gen.ferry, 8.0, 1.0)
		rpc_toast_all("渡船 %d 秒后离岸" % int(leave_t))
		c_leave.rpc(leave_t)
@rpc("authority", "call_remote", "reliable")
func c_leave(t: float) -> void:
	leave_t = t
func _depart() -> void:
	var left_ := []
	for pid in st:
		var r := rec(st[pid].uid)
		var ok: bool = st[pid].alive and in_ferry(players[pid].position)
		r.inv = st[pid].inv if ok else [null, null, null]
		r.hp = mini(st[pid].maxhp, st[pid].hp + int(st[pid].maxhp * .4)) if ok else st[pid].maxhp / 2
		if not ok:
			left_.append(st[pid].name)
	for o in objs.values():
		if o.item != "" and in_ferry(o.position) and run.box.size() < 12:
			run.box.append([o.item, o.charge])
		elif o.worth() and (in_ferry(o.position)):
			run.money += o.value / 2
			last_pay += o.value / 2
	run.level += 1
	c_result.rpc({pay=last_pay, level=run.level - 1, left=left_, time=int(ltime), theme=theme.name})
	last_pay = 0
	go_hub()
func _gameover() -> void:
	c_result.rpc({over=true, level=run.level, earned=run.earned, stats=run.stats, theme=theme.name})
	var multi := players.size() > 1
	var sl: int = run.slot
	Store.del_run(sl)
	var cr := {}
	for u in recs:
		cr[u] = recs[u].crown
	run = {level=1, money=0, box=[], earned=0, stats={}, slot=sl, choices=run.choices, raftlets=0}
	recs = {}
	last_pay = 0
	for u in cr:
		rec(u).crown = cr[u]
	if multi:
		go_ring()
	else:
		go_hub()
func _ring(dt: float) -> void:
	ring_t -= dt
	var al := players.values().filter(func(p): return p.alive)
	if over_t < 0 and (al.size() <= 1 or ring_t <= 0):
		over_t = 4.0
		if al.size() == 1:
			for u in recs:
				recs[u].crown = false

		if al.size() == 1:
			rec(st[al[0].pid].uid).crown = true
			st[al[0].pid].crown = true
			mark()
			rpc_toast_all("%s 夺得灯王金冠！" % al[0].pname)
			rpc_snd.rpc("revive", al[0].position, 6.0, 1.0)
		else:
			rpc_toast_all("平局，金冠归海龙王")
	if over_t > 0:
		over_t -= dt
		if over_t <= 0:
			over_t = -1
			go_hub()

# =================== 伤害/效果(主机) ===================
func hurt(p: Player, d: int, k: Vector3, src: String) -> void:
	if not Net.host() or not st.has(p.pid) or not st[p.pid].alive:
		return
	var s: Dictionary = st[p.pid]
	if phase == "ring":
		d = 0 if src != "深坑" else 999
	elif phase == "hub":
		d = 0
	d = int(round(d * (Data.BAL_DMG[np() - 1] if d < 900 else 1.0)))
	if p.roll > 0 and d < 900:
		d = int(d * .5)
	s.hp = maxi(0, s.hp - d)
	c_hurt.rpc(p.pid, d, k)
	mark()
	if s.hp <= 0:
		_die(p, src)
@rpc("authority", "call_local", "reliable")
func c_hurt(pid: int, d: int, k: Vector3) -> void:
	if not players.has(pid):
		return
	var p: Player = players[pid]
	if d > 0:
		Sfx.at("hurt", p.position, 0)
	if p.local:
		p.knock += k
		p.shake = minf(1.6, p.shake + .3 + d * .02)
		if d > 0:
			hud.hurt_fx(d)
			Store.vib(60 + d)
		if k.length() > 6 or d >= 20:
			p.release()
func _die(p: Player, src: String) -> void:
	var s: Dictionary = st[p.pid]
	s.alive = false
	s.hp = 0
	var pos := p.position + Vector3(0, .6, 0)
	if pos.y < -.5:
		pos = p.safe + Vector3(0, .6, 0)
	if phase == "level":
		run.dead[s.uid] = 1
		run.stats.death = int(run.stats.get("death", 0)) + 1
		for i in 3:
			if s.inv[i]:
				_spawn("i:" + s.inv[i].id, pos + Vector3(randf_range(-.4, .4), .2, randf_range(-.4, .4)), 0, {n=s.inv[i].n})
				s.inv[i] = null
		s.sel = -1
		_spawn("wick", pos, 0, {s=s.slot})
	p.alive = false
	p.grab = 0
	rpc_snd.rpc("death", pos, 3.0, 1.0)
	rpc_toast_all("%s 的灯灭了（%s）%s" % [s.name, src, "　把灯芯带回渡船或秤台可复活" if phase == "level" and players.size() > 1 else ""])
	mark()
func heal(p: Player, n: int) -> void:
	var s: Dictionary = st[p.pid]
	if s.alive and s.hp < s.maxhp:
		s.hp = mini(s.maxhp, s.hp + n)
		mark()
func drain(p: Player, n: int) -> void:
	c_drain.rpc(p.pid, n)
@rpc("authority", "call_local", "reliable")
func c_drain(pid: int, n: int) -> void:
	if players.has(pid) and players[pid].local:
		players[pid].sta = maxf(0, players[pid].sta - n)
		players[pid].sta_wait = 1.0
func lift(p: Player, t: float) -> void:
	if p.local:
		p.lifted = t
		p.release()
	elif p.lifted < .15:
		p.lifted = t
		c_lift.rpc_id(p.pid, t)
@rpc("authority", "call_remote", "unreliable")
func c_lift(t: float) -> void:
	if meP:
		meP.lifted = t
		meP.release()
func push(p: Player, v: Vector3) -> void:
	if p.local:
		p.knock += v
	else:
		c_push.rpc_id(p.pid, v)
@rpc("authority", "call_remote", "unreliable")
func c_push(v: Vector3) -> void:
	if meP:
		meP.knock += v
func noise(p: Vector3, r: float, src = null) -> void:
	if Net.host():
		for m in mons.values():
			if m != src:
				m.hear(p, r)
func impact(o: Loot, dv: float) -> void:
	var thr := 3.0 if o.grab_n == 0 else 3.4
	var vol := clampf(dv * 2.2 - 16, -16, 2)
	var snd := "hit_metal" if o.key in ["coin_str", "gear", "bellship", "prop", "helmet", "ingot", "incense", "mortar"] else ("hit_hard" if o.base_mass > 8 else "hit_soft")
	if ltime < 2.5 or phase != "level":
		return
	if o.spec == "wick" or o.item != "":
		rpc_snd.rpc("hit_soft", o.position, vol, 0.0)
		return
	if o.raft:
		thr += 2.5
	if dv > 2.6:
		rpc_snd.rpc(snd, o.position, vol, 0.0)
		if dv > 3.4:
			noise(o.position, clampf(dv * 1.5, 3, 14))
	if dv < thr or o.fx.has("guard") or not o.worth():
		return
	var l := int(o.full * o.frag * clampf((dv - thr) * .085, .02, .6))
	if l < 3:
		return
	set_value(o, o.value - l, true)
func set_value(o: Loot, v: int, show: bool) -> void:
	if not objs.has(o.id) or o.fx.has("guard"):
		return
	if v < o.full * .12:
		var p := o.position
		var big := o.spec == "boom"
		rpc_break.rpc(p, o.value, o.ext.length())
		remove(o)
		noise(p, 12)
		run.stats.broke = int(run.stats.get("broke", 0)) + 1
		if big:
			_boom(p, 4.0, 60, 0)
		return
	c_val.rpc(o.id, v, show)
@rpc("authority", "call_local", "reliable")
func c_val(id: int, v: int, show: bool) -> void:
	if not objs.has(id):
		return
	var o: Loot = objs[id]
	if show:
		hud.pop(o.position + Vector3(0, .3, 0), "-%d" % (o.value - v), Color("ff7050"))
		Sfx.at("crack", o.position, -4)
	o.value = v
func lost_in_pit(o: Loot) -> void:
	if o.spec in ["raft", "wick"] or o.item != "":
		o.position = o.safe + Vector3(0, .5, 0)
		o.linear_velocity = Vector3.ZERO
		o.pv = Vector3.ZERO
		rpc_toast_all("%s 掉进深坑，被潮水冲回了坑边" % o.disp)
		return
	rpc_break.rpc(Vector3(o.position.x, .2, o.position.z), o.value, .3)
	remove(o)
func shock(p: Vector3, r: float, imp: float) -> void:
	rpc_snd.rpc("boom", p, 0.0, 1.3)
	rpc_shake.rpc(p, r * 4)
	for o in objs.values():
		var d: Vector3 = o.position - p
		if d.length() < r + 1:
			o.sleeping = false
			if o.spec != "raft":
				o.apply_central_impulse((d.normalized() + Vector3(0, .8, 0)) * imp * o.mass * (1 - d.length() / (r + 1.5)))
				if o.worth():
					set_value(o, o.value - int(o.full * o.frag * .3), true)
func _boom(p: Vector3, r: float, dmg: int, stn: float, hurtp := true) -> void:
	rpc_boom.rpc(p, r)
	for m in mons.values():
		var d: Vector3 = m.position + Vector3(0, .8, 0) - p
		if d.length() < r + m.D.r and m.st != 7:
			d.y = 0
			m.hurt(dmg * (1 - .4 * d.length() / r), d.normalized() * 6, stn)
	if hurtp:
		for q in players.values():
			var d: Vector3 = q.position + Vector3(0, .8, 0) - p
			if d.length() < r and gen.los(p, q.position):
				hurt(q, int(dmg * .4 * (1 - .5 * d.length() / r)), d.normalized() * 9, "爆炸")
	for o in objs.values():
		var d: Vector3 = o.position - p
		if d.length() < r and o.spec != "raft":
			o.sleeping = false
			o.apply_central_impulse(d.normalized() * o.mass * 6 * (1 - d.length() / r))
			if o.worth():
				set_value(o, o.value - int(o.full * o.frag * .5), true)
func explode_item(o: Loot) -> void:
	var I: Dictionary = Data.ITEMS[o.item]
	var p := o.position
	remove(o)
	noise(p, I.get("noise", 15))
	if o.item == "lime":
		rpc_break.rpc(p, 0, 1.2)
	if o.item == "lime":
		for m in mons.values():
			if m.position.distance_to(p) < I.rad:
				m.hurt(I.dmg, Vector3.ZERO, I.stun)
	if o.item != "lime":
		_boom(p, I.rad, I.dmg, I.get("stun", 0.0), o.item != "cracker")
func force_drop(id: int) -> void:
	c_fdrop.rpc(id)
@rpc("authority", "call_local", "reliable")
func c_fdrop(id: int) -> void:
	for p in players.values():
		if p.grab == id:
			p.grab = 0
func toggle_door(i: int, from: Vector3) -> void:
	var d: Dictionary = lv.door_nodes[i]
	var a := 0.0
	if not d.open:
		var side: float = from.x - d.p.x if d.ax == 1 else from.z - d.p.z
		a = (-1.6 if side > 0 else 1.6) * (1.0 if d.ax == 1 else 1.0)
	c_door.rpc(i, a)
@rpc("authority", "call_local", "reliable")
func c_door(i: int, a: float) -> void:
	if lv and i < lv.door_nodes.size():
		lv.set_door(i, a)
		Sfx.at("door", lv.door_nodes[i].p, -4)

# =================== 客户端请求 ===================
func _from() -> Player:
	var id := multiplayer.get_remote_sender_id()
	return players.get(id if id != 0 else 1)
@rpc("any_peer", "call_local", "reliable")
func c_throw(id: int, d: Vector3, k: float) -> void:
	var p := _from()
	if not Net.host() or p == null or not objs.has(id):
		return
	var o: Loot = objs[id]
	if o.spec == "raft":
		return
	var v := minf((6.5 + 1.6 * p.up("throw")) * k, p.strength() * .1 / o.mass * (4 + p.up("throw")) * k)
	o.sleeping = false
	o.apply_central_impulse(d.normalized() * v * o.mass)
	o.pv = o.linear_velocity + d.normalized() * v
@rpc("any_peer", "call_local", "reliable")
func c_act(kind: String, i: int) -> void:
	var p := _from()
	if not Net.host() or p == null or not p.alive:
		return
	match kind:
		"bell":
			if i < scales.size() and p.position.distance_to(bell_pos(i)) < 4.5:
				use_bell(i)
		"horn":
			if in_ferry(p.position):
				horn()
		"door":
			if i < lv.door_nodes.size():
				toggle_door(i, p.position)
				noise(lv.door_nodes[i].p, 7)
		"pick":
			if not objs.has(i) or objs[i].item == "":
				return
			var s: Dictionary = st[p.pid]
			var o: Loot = objs[i]
			if o.armed:
				return
			for k in 3:
				if s.inv[k] == null:
					s.inv[k] = {id=o.item, n=o.charge}
					s.sel = k
					remove(o)
					rpc_snd.rpc("grab", p.position, -4.0, 1.4)
					mark()
					return
			c_toast_to(p.pid, "道具栏已满，先丢掉一件")
		"drop":
			var s: Dictionary = st[p.pid]
			if i >= 0 and i < 3 and s.inv[i]:
				var o := _spawn("i:" + s.inv[i].id, p.eye() + p.look() * .6, 0, {n=s.inv[i].n})
				o.linear_velocity = p.look() * 2
				s.inv[i] = null
				s.sel = -1
				mark()
		"sel":
			var s: Dictionary = st[p.pid]
			s.sel = i if s.sel != i and i >= 0 and s.inv[i] else -1
			mark()
		"share":  # 分灯油
			var q := by_slot(i)
			if q and q.alive and st[p.pid].hp > 15 and st[q.pid].hp < st[q.pid].maxhp and p.position.distance_to(q.position) < 5:
				st[p.pid].hp -= 10
				heal(q, 10)
				rpc_snd.rpc("heal", q.position, 0.0, 1.0)
				rpc_toast_all("%s 分给 %s 10点灯油" % [p.pname, q.pname])
				mark()
func c_toast_to(pid: int, s: String) -> void:
	if pid == 1 or not Net.active:
		hud.toast(s)
	else:
		c_toast.rpc_id(pid, s)
@rpc("any_peer", "call_local", "reliable")
func c_use(o_: Vector3, d: Vector3, tid: int) -> void:
	var p := _from()
	if not Net.host() or p == null or not p.alive or throwcd.get(p.pid, 0) > 0:
		return
	var s: Dictionary = st[p.pid]
	if s.sel < 0 or s.inv[s.sel] == null:
		return
	var it: Dictionary = s.inv[s.sel]
	var I: Dictionary = Data.ITEMS[it.id]
	var used := true
	throwcd[p.pid] = I.get("cd", .5)
	d = d.normalized()
	var o0 := p.eye()
	if o_.distance_to(o0) < 1.5:
		o0 = o_
	if phase == "hub":
		c_toast_to(p.pid, "渡船上不能使用道具")
		return
	match I.type:
		"use":
			if s.hp >= s.maxhp:
				used = false
				c_toast_to(p.pid, "灯油是满的")
			else:
				heal(p, I.heal)
				rpc_snd.rpc("heal", p.position, 0.0, 1.0)
		"melee":
			rpc_swing.rpc(p.pid)
			used = false
			for m in mons.values():
				var v: Vector3 = m.position + Vector3(0, m.D.h * .5, 0) - o0
				if m.st == 7 or v.length() > 2.5 + m.D.r or d.dot(v.normalized()) < .45:
					continue
				var kk = d * I.kb
				kk.y = 0
				m.hurt(I.dmg, kk, I.get("stun", .25))
				used = true
				rpc_snd.rpc("hit_hard", m.position, 2.0, 1.0)
			for q in players.values():
				if q != p and q.alive:
					var v: Vector3 = q.position + Vector3(0, .8, 0) - o0
					if v.length() < 2.4 and d.dot(v.normalized()) > .6:
						var kk = d * I.kb * (1.3 if phase == "ring" else .5)
						kk.y = 3.5
						hurt(q, 5, kk, p.pname)
						rpc_snd.rpc("hit_metal", q.position, 2.0, 1.0)
		"gun":
			rpc_snd.rpc("gun" if it.id != "talisgun" else "swing", o0, 2.0, 1.0 if it.id == "popgun" else 1.5)
			noise(o0, 20.0 if it.id != "talisgun" else 5.0)
			var ends := PackedVector3Array()
			for i in int(I.pel):
				var dd = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * I.spread).normalized()
				var q := PhysicsRayQueryParameters3D.create(o0, o0 + dd * 26, 1 | 16 | 2)
				var r := get_world_3d().direct_space_state.intersect_ray(q)
				var L: float = r.position.distance_to(o0) if r else 26.0
				var hit: Monster = null
				for m in mons.values():  # 胶囊近似
					if m.st == 7:
						continue
					var base: Vector3 = m.position
					var cp := Geometry3D.get_closest_points_between_segments(o0, o0 + dd * L, base + Vector3(0, .1, 0), base + Vector3(0, m.D.h, 0))
					if cp[0].distance_to(cp[1]) < m.D.r + .18:
						L = o0.distance_to(cp[0])
						hit = m
				if hit:
					var kk = dd * I.kb
					kk.y = 0
					hit.hurt(I.dmg, kk, I.get("stun", 0.0))
				elif r and r.collider is Loot and r.collider.worth():
					set_value(r.collider, r.collider.value - int(r.collider.full * .1), true)
				ends.append(o0 + dd * L)
			rpc_shot.rpc(p.pid, ends)
		"throw":
			var o := _spawn("i:" + it.id, o0 + d * .6, 0, {n=1, a=true})
			o.fuse = I.fuse
			o.linear_velocity = d * (9 + p.up("throw")) + Vector3(0, 2, 0)
			rpc_snd.rpc("throw", o0, -4.0, 1.0)
		"mine":
			var o := _spawn("i:mine", o0 + d * .9, 0, {n=1, a=true})
			o.linear_velocity = d * 2
			mines.append(o)
		"charm":
			if objs.has(tid) and objs[tid].spec != "raft" and objs[tid].position.distance_to(p.position) < 7:
				objs[tid].fx[I.fx] = float(I.dur)
				objs[tid].sleeping = false
				rpc_fx.rpc("charm", objs[tid].position, tid)
			else:
				used = false
				c_toast_to(p.pid, "对准或抓住一件古物再贴符")
		"tool":
			var b: Loot = null
			for o in objs.values():
				if o.worth() and not on_scale(o.position) and o.raft == null and (b == null or o.value - o.position.distance_to(p.position) * 12 > b.value - b.position.distance_to(p.position) * 12):
					b = o
			if b:
				if p.pid == 1:
					c_find(b.position, b.disp, b.value)
				else:
					c_find.rpc_id(p.pid, b.position, b.disp, b.value)
	if used and phase != "ring":
		it.n -= 1
		if it.n <= 0:
			s.inv[s.sel] = null
			s.sel = -1
			if I.type in ["melee", "gun", "tool"]:
				c_toast_to(p.pid, "%s 用坏了" % I.name)
	mark()
var mines := []
@rpc("authority", "call_remote", "reliable")
func c_find(p: Vector3, n: String, v: int) -> void:
	hud.mark_at(p, "%s %d文" % [n, v], Color("ffe070"), 14.0)
	Sfx.ui("ping")
@rpc("any_peer", "call_local", "reliable")
func c_roll() -> void:
	var p := _from()
	if not Net.host() or p == null:
		return
	noise(p.position, 6)
	for i in 8:
		await get_tree().create_timer(.09).timeout
		if not is_instance_valid(p) or not p.alive:
			return
		for m in mons.values():
			if m.st != 7 and m.position.distance_to(p.position) < 1.1 + m.D.r and not m.hitset.has("r%d" % p.pid):
				m.hitset["r%d" % p.pid] = 1
				m.hurt(8 + 25 * p.up("roll"), (m.position - p.position).normalized() * 6, .7 if m.D.tier < 3 else .2)
				rpc_snd.rpc("hit_hard", p.position, 0.0, 1.0)
				var mm = m
				get_tree().create_timer(1.0).timeout.connect(_unhit.bind(mm.get_instance_id(), "r%d" % p.pid))
@rpc("any_peer", "call_local", "reliable")
func c_rest() -> void:
	var p := _from()
	if Net.host() and p and p.up("rest") > 0:
		heal(p, 2)
@rpc("any_peer", "call_local", "reliable")
func c_pit() -> void:
	var p := _from()
	if Net.host() and p:
		hurt(p, 25 if phase != "ring" else 999, Vector3.ZERO, "深坑")
@rpc("any_peer", "call_local", "reliable")
func c_hop(d: Vector3) -> void:  # 死亡后灯芯蹦跳
	var p := _from()
	if not Net.host() or p == null or p.alive:
		return
	for o in objs.values():
		if o.spec == "wick" and o.owner_slot == p.slot:
			o.sleeping = false
			d.y = 0
			o.apply_central_impulse((d.normalized() * 2.2 + Vector3(0, 4.5, 0)) * o.mass)
			rpc_snd.rpc("jump", o.position, 0.0, 1.5)
			noise(o.position, 5)
@rpc("any_peer", "call_local", "reliable")
func c_ping(pos: Vector3, txt: String) -> void:
	var p := _from()
	if p and hud:
		hud.mark_at(pos, "%s：%s" % [p.pname, txt], Data.PCOL[p.slot], 7.0)
		Sfx.ui("ping", -6)
@rpc("any_peer", "call_local", "reliable")
func c_buy(k: String, up_: bool) -> void:
	var p := _from()
	if not Net.host() or p == null or phase != "hub":
		return
	var s: Dictionary = st[p.pid]
	var pr := Data.up_price(k, int(s.ups.get(k, 0))) if up_ else int(Data.ITEMS[k].price)
	if run.money < pr:
		c_toast_to(p.pid, "钱不够")
		return
	if up_:
		s.ups[k] = int(s.ups.get(k, 0)) + 1
		rec(s.uid).ups = s.ups
		s.maxhp = 100 + 20 * int(s.ups.get("hp", 0))
		s.hp = s.maxhp
	else:
		match Data.ITEMS[k].type:
			"raftlet":
				if run.raftlets >= 2:
					c_toast_to(p.pid, "最多两只小浮筏")
					return
				else:
					run.raftlets += 1
			"refill":
				for q in st.values():
					for it in q.inv:
						if it and Data.ITEMS[it.id].has("n"):
							it.n = Data.ITEMS[it.id].n
			_:
				var ok := false
				for i in 3:
					if s.inv[i] == null:
						s.inv[i] = {id=k, n=int(Data.ITEMS[k].get("n", 1))}
						ok = true
						break
				if not ok:
					c_toast_to(p.pid, "你的道具栏满了")
					return
	run.money -= pr
	rec(s.uid).inv = s.inv
	save_run()
	rpc_snd.rpc("buy", p.position, 0.0, 1.0)
	rpc_toast_all("%s 购入 %s" % [p.pname, Data.UPS[k].name if up_ else Data.ITEMS[k].name])
	mark()
func step_noise(run_: bool, water: bool) -> void:
	if Net.host():
		noise(meP.position, (9.0 if run_ else 4.0) + (4.0 if water else 0.0))
	else:
		c_step.rpc_id(1, run_, water)
@rpc("any_peer", "call_remote", "unreliable")
func c_step(r: bool, w: bool) -> void:
	var p := _from()
	if p:
		noise(p.position, (9.0 if r else 4.0) + (4.0 if w else 0.0))

# =================== 表现 RPC ===================
@rpc("authority", "call_local", "unreliable")
func rpc_snd(n: String, p: Vector3, v: float, pt: float) -> void:
	Sfx.at(n, p, v, pt)
@rpc("authority", "call_local", "reliable")
func rpc_monhit(id: int, h: int) -> void:
	if mons.has(id):
		mons[id].hitfx = 1.0
		mons[id].hp = h
		Sfx.at("hit_soft", mons[id].position, 0)
		hud.hitmark()
		if h <= 0:
			mons[id].st = 7
			burst(mons[id].position + Vector3(0, 1, 0), Color("a060ff"), 14)
@rpc("authority", "call_local", "reliable")
func rpc_alert(id: int, slot: int) -> void:
	if mons.has(id) and meP and slot == meP.slot:
		Sfx.ui("sting", -4)
		meP.danger = 6.0
		Store.vib(120)
		hud.met(mons[id].key)
@rpc("authority", "call_local", "reliable")
func rpc_shake(p: Vector3, r: float) -> void:
	if meP:
		meP.shake = maxf(meP.shake, 1.0 - meP.position.distance_to(p) / r)
@rpc("authority", "call_local", "reliable")
func rpc_tip(s: String) -> void:
	hud.toast(s)
@rpc("authority", "call_local", "reliable")
func rpc_cash(i: int, sum: int) -> void:
	Sfx.at("coin", gen.scales[i], 6)
	Sfx.at("boom", gen.scales[i], 0, 1.6)
	burst(gen.scales[i] + Vector3(0, 1, 0), Color("ffd060"), 30)
	hud.pop(gen.scales[i] + Vector3(0, 2, 0), "+%d 文" % sum, Color("ffe070"))
	var lid: Node3D = bellm[i * 4 + 2]
	lid.visible = true
	lid.position.y = 0
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(lid, "position:y", 7.0, 1.2)
	tw.tween_callback(func(): lid.visible = false)
@rpc("authority", "call_local", "reliable")
func rpc_break(p: Vector3, v: int, s: float) -> void:
	Sfx.at("shatter", p, 2)
	burst(p, Color("e8e0d0"), int(12 + s * 12))
	if v > 0:
		hud.pop(p + Vector3(0, .4, 0), "碎了！-%d" % v, Color("ff4030"))
@rpc("authority", "call_local", "reliable")
func rpc_boom(p: Vector3, r: float) -> void:
	Sfx.at("boom", p, 5)
	burst(p, Color("ffa040"), 36)
	rpc_shake(p, r * 4)
	var o := OmniLight3D.new()
	o.light_color = Color("ffb060")
	o.omni_range = r * 2.5
	o.light_energy = 8
	o.position = p
	add_child(o)
	var tw := create_tween()
	tw.tween_property(o, "light_energy", 0.0, .5)
	tw.tween_callback(o.queue_free)
@rpc("authority", "call_local", "reliable")
func rpc_fx(k: String, p: Vector3, _id: int) -> void:
	Sfx.at("charge" if k == "charm" else "release", p, 0)
	burst(p, Color("a0e0ff"), 12)
@rpc("authority", "call_local", "unreliable")
func rpc_swing(pid: int) -> void:
	if players.has(pid):
		players[pid].vmt = 1.0
		Sfx.at("swing", players[pid].position, -2)
@rpc("authority", "call_local", "unreliable")
func rpc_shot(pid: int, ends: PackedVector3Array) -> void:
	if not players.has(pid):
		return
	var p: Player = players[pid]
	p.vmt = .5
	if p.local:
		p.shake += .25
	var a := p.eye() + Basis(Vector3.UP, p.yaw) * Vector3(.3, -.25, -.6)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for e in ends:
		im.surface_add_vertex(a)
		im.surface_add_vertex(e)
		burst(e, Color("ffd080"), 3)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("ffe0a0")
	mi.material_override = m
	add_child(mi)
	get_tree().create_timer(.07).timeout.connect(mi.queue_free)
@rpc("authority", "call_remote", "reliable")
func c_toast(s: String) -> void:
	hud.toast(s)
func rpc_toast_all(s: String) -> void:
	hud.toast(s)
	if Net.active:
		c_toast.rpc(s)
@rpc("authority", "call_local", "reliable")
func c_result(d: Dictionary) -> void:
	hud.result(d)
func burst(p: Vector3, c: Color, n: int) -> void:
	var g := CPUParticles3D.new()
	g.one_shot = true
	g.emitting = true
	g.amount = n
	g.lifetime = .7
	g.explosiveness = 1
	g.direction = Vector3.UP
	g.spread = 90
	g.initial_velocity_min = 1.5
	g.initial_velocity_max = 5
	g.gravity = Vector3(0, -9, 0)
	g.scale_amount_min = .4
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * .06
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	bm.material = m
	g.mesh = bm
	g.position = p
	add_child(g)
	get_tree().create_timer(1.2).timeout.connect(g.queue_free)

# =================== 快照同步 ===================
static func _pp(b: StreamPeerBuffer, p: Vector3) -> void:
	b.put_16(int(clampf(p.x, -160, 160) * 200))
	b.put_16(int(clampf(p.y, -160, 160) * 200))
	b.put_16(int(clampf(p.z, -160, 160) * 200))
static func _gp(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_16() / 200.0
	var y := b.get_16() / 200.0
	return Vector3(x, y, b.get_16() / 200.0)
static func _pq(b: StreamPeerBuffer, q: Quaternion) -> void:
	q = q.normalized()
	b.put_16(int(q.x * 32000))
	b.put_16(int(q.y * 32000))
	b.put_16(int(q.z * 32000))
	b.put_16(int(q.w * 32000))
static func _gq(b: StreamPeerBuffer) -> Quaternion:
	var x := b.get_16()
	var y := b.get_16()
	var z := b.get_16()
	var q := Quaternion(x, y, z, b.get_16())
	return q.normalized() if q.length_squared() > 1 else Quaternion.IDENTITY
const ME_SIZE := 27  # 4 种子 +6 位置 +4 朝向 +1 标志 +2 抓取 +1 距离 +8 姿态 +1 速度
func _pack_me() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	var p := meP
	b.put_u32(seed_)
	_pp(b, p.position)
	b.put_16(int(wrapf(p.yaw, -PI, PI) * 10000))
	b.put_16(int(p.pitch * 10000))
	b.put_u8(p.getflags())
	b.put_u16(p.grab)
	b.put_u8(int(p.gd * 30))
	_pq(b, p.grot)
	b.put_u8(int(clampf(p.speed_now, 0, 20) * 10))
	return b.data_array
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func c_in(d: PackedByteArray) -> void:
	var p := _from()
	if p == null or d.size() < ME_SIZE:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = d
	if b.get_u32() != seed_:
		return
	var np_ := _gp(b)
	var y := b.get_16() / 10000.0
	var pt := b.get_16() / 10000.0
	var fl := b.get_u8()
	if not p.alive:
		return
	p.net_push(Time.get_ticks_msec(), np_, y, pt, fl)
	p.grab = b.get_u16()
	p.gd = b.get_u8() / 30.0
	p.grot = _gq(b)
	var sp := b.get_u8() / 10.0
	p.set_meta("sp", sp)
func _snapshot() -> void:
	var b := StreamPeerBuffer.new()
	b.put_u32(seed_)
	b.put_u32(Time.get_ticks_msec())
	b.put_u8(int(clampf(leave_t, 0, 25) * 10))
	b.put_u8(players.size())
	for p in players.values():
		b.put_u8(p.slot)
		_pp(b, p.position)
		b.put_16(int(wrapf(p.yaw, -PI, PI) * 10000))
		b.put_16(int(p.pitch * 10000))
		b.put_u8(p.getflags())
		b.put_u16(p.grab)
		b.put_u8(int(p.gd * 30))
	b.put_u8(mons.size())
	for m in mons.values():
		b.put_u8(m.id)
		_pp(b, m.position)
		b.put_16(int(wrapf(m.yaw, -PI, PI) * 10000))
		b.put_u8(m.st)
		b.put_u8(m.aux)
	var L := []
	var all := objs.values()
	for o in all:
		if not o.sleeping or o.grab_n > 0:
			L.append(o)
	if L.size() > 44:
		L.sort_custom(func(a, c): return a.last_net < c.last_net)
		L = L.slice(0, 44)
	for i in mini(4, all.size()):
		rr = (rr + 1) % all.size()
		if all[rr] not in L:
			L.append(all[rr])
	b.put_u8(L.size())
	var t := Time.get_ticks_msec()
	for o in L:
		o.last_net = t
		b.put_u16(o.id)
		_pp(b, o.position)
		_pq(b, o.quaternion)
	c_snap.rpc(b.data_array)
@rpc("authority", "call_remote", "unreliable_ordered", 2)
func c_snap(d: PackedByteArray) -> void:
	if building or gen == null or players.is_empty():
		return
	var b := StreamPeerBuffer.new()
	b.data_array = d
	if b.get_u32() != seed_:
		return
	var t := b.get_u32()
	last_snap = Time.get_ticks_msec()
	var o := float(t) - last_snap
	if not tinit:
		toff = o
		tinit = true
	toff = lerpf(toff, o, .25 if o > toff else .02)
	var lt := b.get_u8() / 10.0
	leave_t = lt if lt > 0 else -1.0
	for i in b.get_u8():
		var s := b.get_u8()
		var pos := _gp(b)
		var y := b.get_16() / 10000.0
		var pt := b.get_16() / 10000.0
		var fl := b.get_u8()
		var gr := b.get_u16()
		var gd := b.get_u8() / 30.0
		var p := by_slot(s)
		if p and not p.local:
			p.net_push(t, pos, y, pt, fl)
			p.grab = gr
			p.gd = gd
	for i in b.get_u8():
		var id := b.get_u8()
		var pos := _gp(b)
		var y := b.get_16() / 10000.0
		var s := b.get_u8()
		var a := b.get_u8()
		if mons.has(id):
			mons[id].net_push(t, pos, y, s, a)
	for i in b.get_u8():
		var id := b.get_u16()
		var pos := _gp(b)
		var q := _gq(b)
		if objs.has(id):
			objs[id].net_push(t, pos, q)
func _process(dt: float) -> void:
	if phase == "menu" or gen == null or building or lv == null:
		return
	if Net.host():
		for p in players.values():
			if not p.local:
				p.net_lerp(Time.get_ticks_msec() - 70)
				p.speed_now = p.get_meta("sp", 0.0)
		for m in mines.duplicate():
			if not is_instance_valid(m) or m.is_queued_for_deletion():
				mines.erase(m)
				continue
			for e in mons.values():
				if e.st != 7 and e.position.distance_to(m.position) < 1.0 + e.D.r:
					explode_item(m)
					mines.erase(m)
					break
	else:
		var t := Time.get_ticks_msec() + toff - 110.0
		for o in objs.values():
			o.net_lerp(t)
		for m in mons.values():
			m.net_lerp(t)
		for p in players.values():
			if not p.local:
				p.net_lerp(t)
		for r in rafts:
			var v := 0
			for o in objs.values():
				if o != r and o.worth() and r.inside(o.position):
					v += o.value
			r.raft_label(v)
	# 观战镜头
	var cam: Camera3D = meP.cam if meP else speccam
	if meP and not meP.alive:
		var al := players.values().filter(func(p): return p.alive)
		var foc := Vector3.ZERO
		if al.size():
			var tp: Player = al[spec_i % al.size()]
			foc = tp.eye() + Vector3(0, .2, 0)
			hud.spec = tp.pname
		else:
			foc = gen.ferry + Vector3(0, 1.5, 0)
			hud.spec = ""
		var back := Basis.from_euler(Vector3(specp, specy, 0)) * Vector3(0, 0, 2.6)
		var q := PhysicsRayQueryParameters3D.create(foc, foc + back, 1)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		var tp2: Vector3 = r.position - back.normalized() * .2 if r else foc + back
		speccam.position = speccam.position.lerp(tp2, minf(1, dt * 14))
		speccam.rotation = Vector3(specp, specy, 0)
		if not speccam.current:
			speccam.make_current()
			speccam.position = tp2
		cam = speccam
	elif meP and not meP.cam.current:
		meP.cam.make_current()
	if meP:
		meP.danger = maxf(0, meP.danger - dt)
	cull_t -= dt
	if cull_t < 0:
		cull_t = .2
		var c := cam.global_position
		lv.cull(c, fogfar)
		for o in objs.values():
			o.visible = o.position.distance_squared_to(c) < fogfar * fogfar
		var ls := gen.lamps.duplicate()
		ls.sort_custom(func(a, b2): return a.distance_squared_to(c) < b2.distance_squared_to(c))
		for i in 3:
			omnis[i].visible = i < ls.size()
			if i < ls.size():
				omnis[i].position = ls[i]
				omnis[i].light_color = lv.lampcol
				omnis[i].light_energy = 1.3
	for i in scales.size():
		if bellm.size() > i * 4 + 2 and scales[i].st == 3:
			bellm[i * 4 + 2].visible = true
			bellm[i * 4 + 2].position.y = maxf(.0, bellm[i * 4 + 2].position.y - dt * 1.1) if bellm[i * 4 + 2].position.y > 3.2 else 3.2
# 延时回调只带实例号，对象已释放时安静跳过
func _reap(id: int, iid: int) -> void:
	var m = instance_from_id(iid)
	if m and mons.get(id) == m:
		mons.erase(id)
		m.queue_free()
func _unhit(iid: int, key: String) -> void:
	var m = instance_from_id(iid)
	if m:
		m.hitset.erase(key)
