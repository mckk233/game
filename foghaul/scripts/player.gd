class_name Player
extends CharacterBody3D
## 灯笼人。本地玩家自行模拟移动；其他玩家插值显示
var game
var pid := 1
var slot := 0
var local := false
var pname := ""
var hp := 100
var maxhp := 100
var alive := true
var inv := [null, null, null]
var sel := -1
var ups := {}
var crown := false
var yaw := 0.0
var pitch := 0.0
var crouch := false
var lamp := true
var sprint := false
var roll := 0.0
var sta := 60.0
var stamax := 60.0
var move := Vector2.ZERO
var want_sprint := false
var want_jump := false
var jumps := 0
var knock := Vector3.ZERO
var hold_lock := 0.0
var speed_now := 0.0
var air := 0.0
var stept := 0.0
var bob := 0.0
var shake := 0.0
var sta_wait := 0.0
var safe := Vector3.ZERO
var inwater := false
# 抓取
var grab := 0
var gl := Vector3.ZERO
var gd := 2.0
var grot := Quaternion.IDENTITY
var pull_by := -1
var jam := 0.0
var ghold := 0.0
var cam: Camera3D
var spot: SpotLight3D
var omni: OmniLight3D
var body: Node3D
var head: Node3D
var limbs := {}
var tag: Label3D
var col: CollisionShape3D
var buf := []
var beam: MeshInstance3D
var vm: MeshInstance3D
var vm_key := ""
var vmt := 0.0
var lifted := 0.0
var crownm: Node3D
var handi: MeshInstance3D
var hk := ""
var danger := 0.0
var swim := 0.0
var idle_t := 0.0
const EYE := 1.32

static func lantern(parts_col: Color) -> Dictionary:  # 造型：纸灯笼头 + 斗笠 + 蓑衣雨披
	var root := Node3D.new()
	var hc := parts_col.to_html(false)
	var coat := parts_col.darkened(.62).lerp(Color("2c4a50"), .5).to_html(false)
	var o := {root=root}
	o.body = MK.inst([["l", Vector3(0, .38, 0), [[.34, 0], [.27, .3], [.19, .56], [.1, .62], [0, .62]], coat], ["t", Vector3(0, .4, 0), .33, .025, "c8a860"], ["b", Vector3(0, .72, .2), Vector3(.05, .1, .04), "c8a860"]])
	root.add_child(o.body)
	o.head = Node3D.new()
	o.head.position.y = 1.22
	root.add_child(o.head)
	o.head.add_child(MK.inst([["s", Vector3.ZERO, Vector3(.25, .23, .25), hc + "70"], ["t", Vector3(0, .0, 0), .252, .008, "40201a"], ["t", Vector3(0, .1, 0), .228, .008, "40201a"], ["t", Vector3(0, -.1, 0), .228, .008, "40201a"], ["c", Vector3(0, -.22, 0), .14, .16, .05, "3a2620"], ["l", Vector3(0, .17, 0), [[.36, 0], [.16, .1], [.03, .22], [0, .22]], "b89858"], ["b", Vector3(-.09, .02, -.225), Vector3(.05, .11, .03), "1c1014"], ["b", Vector3(.09, .02, -.225), Vector3(.05, .11, .03), "1c1014"]]))
	for s in [-1, 1]:
		var a := Node3D.new()
		a.position = Vector3(s * .24, .9, 0)
		a.add_child(MK.inst([["c", Vector3(0, -.17, 0), .045, .06, .34, coat], ["s", Vector3(0, -.36, 0), Vector3(.055, .055, .055), "e8d8b0"]]))
		root.add_child(a)
		o["a%d" % s] = a
		var l := Node3D.new()
		l.position = Vector3(s * .12, .42, 0)
		l.add_child(MK.inst([["c", Vector3(0, -.18, 0), .06, .065, .36, "24282c"], ["b", Vector3(0, -.38, -.04), Vector3(.12, .08, .22), "6a4a2c"]]))
		root.add_child(l)
		o["l%d" % s] = l
	return o
func setup(g, p: int, s: int, nm: String, loc: bool) -> Player:
	game = g
	pid = p
	slot = s
	pname = nm
	local = loc
	collision_layer = LevelBuild.L_PLAYER
	collision_mask = LevelBuild.L_WORLD | LevelBuild.L_DOOR
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = .3
	col = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = .3
	c.height = 1.5
	col.shape = c
	col.position.y = .75
	add_child(col)
	limbs = lantern(Data.PCOL[slot])
	body = limbs.root
	add_child(body)
	head = limbs.head
	omni = OmniLight3D.new()
	omni.light_color = Data.PCOL[slot].lerp(Color("ffd8a0"), .6)
	omni.omni_range = 5.5
	omni.light_energy = 1.0
	omni.position.y = 1.35
	add_child(omni)
	crownm = MK.inst([["t", Vector3(0, .0, 0), .16, .03, "ffd040a0"], ["b", Vector3(0, .08, -.16), Vector3(.05, .14, .03), "ffd040a0"], ["b", Vector3(.14, .08, .08), Vector3(.05, .14, .03), "ffd040a0"], ["b", Vector3(-.14, .08, .08), Vector3(.05, .14, .03), "ffd040a0"]])
	crownm.position.y = .42
	head.add_child(crownm)
	crownm.visible = false
	beam = MeshInstance3D.new()
	beam.mesh = ImmediateMesh.new()
	beam.top_level = true
	beam.cast_shadow = 0
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.vertex_color_use_as_albedo = true
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.disable_fog = true
	beam.material_override = bm
	add_child(beam)
	if local:
		body.visible = false
		cam = Camera3D.new()
		cam.position.y = EYE
		cam.fov = Store.s.fov
		cam.far = 60
		cam.near = .06
		add_child(cam)
		cam.make_current()
		spot = SpotLight3D.new()
		spot.light_color = Color("ffe8c0")
		spot.spot_range = 17
		spot.spot_angle = 36
		spot.spot_angle_attenuation = .8
		spot.light_energy = 3.2
		spot.spot_attenuation = .7
		spot.shadow_enabled = Store.s.shadow
		spot.position = Vector3(.15, -.1, 0)
		cam.add_child(spot)
		vm = MeshInstance3D.new()
		vm.layers = 2
		vm.position = Vector3(.32, -.3, -.55)
		vm.cast_shadow = 0
		cam.add_child(vm)
	else:
		tag = Label3D.new()
		tag.text = nm
		tag.font = game.font
		tag.font_size = 40
		tag.pixel_size = .004
		tag.outline_size = 12
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 1.95
		tag.modulate = Data.PCOL[slot]
		add_child(tag)
		handi = MeshInstance3D.new()
		handi.layers = 2
		handi.position = Vector3(0, -.36, -.1)
		limbs.a1.add_child(handi)
	return self
func eye() -> Vector3:
	return global_position + Vector3(0, (.72 if crouch or roll > 0 else EYE), 0)
func look() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD
func up(k: String) -> int:
	return int(ups.get(k, 0))
func reach() -> float:
	return 3.6 + .8 * up("rng")
func strength() -> float:
	return 265.0 + 95.0 * up("str")
func cur() -> Variant:
	return inv[sel] if sel >= 0 and sel < 3 else null
func under_table() -> bool:
	return crouch and game.gen != null and game.gen.at(int(global_position.x), int(global_position.z)) == 84
func apply(d: Dictionary) -> void:
	var was := alive
	hp = d.hp
	maxhp = d.maxhp
	alive = d.alive
	inv = d.inv
	sel = d.sel
	ups = d.ups
	crown = d.crown
	pname = d.name
	stamax = 60 + 15 * up("sta")
	crownm.visible = crown
	col.set_deferred("disabled", not alive)
	if was and not alive:
		if local:
			grab = 0
			roll = 0
			crouch = false
	if not local:
		visible = alive
	elif not alive:
		omni.visible = false
		spot.visible = false

func local_tick(dt: float) -> void:
	var h: Hud = game.hud
	if not alive or game.frozen():
		move = Vector2.ZERO
		velocity = Vector3.ZERO
		return
	hold_lock = maxf(0, hold_lock - dt)
	# 站起检测
	if h:
		var wc: bool = h.want_crouch
		if crouch and not wc and _blocked_up():
			wc = true
		if crouch != wc:
			crouch = wc
			_shape()
	var spd := 3.5
	var gen: LevelGen = game.gen
	inwater = gen.at(int(position.x), int(position.z)) == 126
	sprint = want_sprint and move.length() > .5 and not crouch and sta > 0 and roll <= 0
	if sprint:
		spd = 5.5 + .45 * up("spd")
		sta = maxf(0, sta - dt * 11.0)
		sta_wait = .8 if sta > 0 else 1.8
		if sta <= 0:
			want_sprint = false
	else:
		sta_wait -= dt
		if sta_wait <= 0:
			sta = minf(stamax, sta + dt * (13.0 if move.length() < .2 else 8.0))
	if crouch:
		spd = 1.7
	if inwater:
		spd *= .68
	var go = game.objs.get(grab)
	if go and go.spec != "raft":
		spd *= clampf(1.25 - go.base_mass * 16.0 / strength() * .45, .5, 1.0)
	elif go:
		spd = minf(spd, 4.7)
		want_sprint = want_sprint
	var dir := Basis(Vector3.UP, yaw) * Vector3(move.x, 0, move.y)
	if dir.length() > 1:
		dir = dir.normalized()
	var grd := is_on_floor()
	if roll > 0:
		roll -= dt
		velocity.x = move_toward(velocity.x, 0, dt * 4)
		velocity.z = move_toward(velocity.z, 0, dt * 4)
		if is_on_wall() and game.gen:
			var n := get_wall_normal()
			velocity = velocity.bounce(n) * .6
		if roll <= 0:
			_shape()
	else:
		var ac := (4.5 if game.gen.theme.get("slip", false) and not crouch else 14.0) if grd else 5.0
		velocity.x = lerpf(velocity.x, dir.x * spd, minf(1, ac * dt))
		velocity.z = lerpf(velocity.z, dir.z * spd, minf(1, ac * dt))
	velocity += knock
	knock = Vector3.ZERO
	if lifted > 0:
		velocity = Vector3.ZERO
		velocity.y = 1.2 if position.y < 1.1 else 0.0
		lifted -= dt
	else:
		velocity.y -= (16.0 if game.mod != "light" else 8.0) * dt
	if grd:
		jumps = 0
		if air > .45 and velocity.y <= 0:
			Sfx.at("land", position, -6)
	air = 0.0 if grd else air + dt
	if want_jump:
		want_jump = false
		if (grd or air < .12) or jumps < up("jump"):
			if not (grd or air < .12):
				jumps += 1
			velocity.y = 6.0 if game.mod != "light" else 5.2
			air = .2
			Sfx.at("jump", position, -10)
	# 被队友牵引
	pull_by = -1
	for p in game.players.values():
		if p != self and p.alive and p.grab == 60000 + slot:
			pull_by = p.slot
			var tgt: Vector3 = p.eye() + p.look() * p.gd - Vector3(0, .8, 0)
			velocity += (tgt - position).limit_length(3) * 22.0 * dt
			if tgt.y > position.y + .4:
				velocity.y = maxf(velocity.y, 1.6)
	var before := position
	move_and_slide()
	# 小台阶/斜坡辅助
	speed_now = Vector2(position.x - before.x, position.z - before.z).length() / dt
	if grd and move.length() > .5 and speed_now < .05 and roll <= 0 and not is_on_wall():
		jam += dt
		if jam > .15:
			jam = 0.0
			position.y += .04
	else:
		jam = 0.0
	if grd and roll <= 0:
		stept += speed_now * dt
		bob += speed_now * dt
		if stept > (1.9 if sprint else 1.6):
			stept = 0
			var sn: String = "step_water" if inwater else ("hit_metal" if gen.theme.step == "metal" else "step_" + gen.theme.step)
			Sfx.at(sn, position, (-20 if crouch else (-6 if sprint else -12)) - (14 if sn == "hit_metal" else 0))
			if not crouch:
				game.step_noise(sprint, inwater)
		if gen.at(int(position.x), int(position.z)) != 88:
			safe = position
	if position.y < -4:
		position = safe + (gen.center(maxi(0, gen.cell_index(safe))) - safe).normalized() * .4 + Vector3(0, .3, 0)
		velocity = Vector3.ZERO
		game.c_pit.rpc_id(1)
	if crouch and up("rest") > 0 and speed_now < .3:
		idle_t += dt
		if idle_t > 6.0 / up("rest"):
			idle_t = 0
			game.c_rest.rpc_id(1)
	_grab_tick(dt)
func _blocked_up() -> bool:
	var q := PhysicsRayQueryParameters3D.create(position + Vector3(0, .5, 0), position + Vector3(0, 1.55, 0), LevelBuild.L_WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _shape() -> void:
	var c := col.shape as CapsuleShape3D
	var s := crouch or roll > 0
	c.height = .68 if s else 1.5
	c.radius = .28 if s else .3
	col.position.y = c.height * .5
func do_roll() -> void:
	if roll > 0 or not alive or sta < 14 or lifted > 0:
		return
	sta -= 14
	sta_wait = 1.0
	roll = .9
	grab = 0
	var d := Basis(Vector3.UP, yaw) * (Vector3(move.x, 0, move.y) if move.length() > .3 else Vector3.FORWARD)
	velocity = d.normalized() * (9.0 + up("spd") * .4) + Vector3(0, 2.4, 0)
	_shape()
	Sfx.at("swing", position, -6)
	game.c_roll.rpc_id(1)

func aim() -> Dictionary:  # 带辅助的瞄准：先精确射线，再锥形搜索
	var e := cam.global_position
	var f := -cam.global_basis.z
	var best := {}
	var bs := 99.0
	var R := reach()
	for o in game.objs.values():
		var d: Vector3 = o.global_position - e
		var l := d.length()
		if l > R + o.ext.length():
			continue
		var tight: float = maxf(.16, minf(o.ext.length() * .75, .7))
		var along := d.dot(f)
		if along < .1:
			continue
		var perp := (d - f * along).length() - tight
		var lim := .42 if o.spec != "raft" else .1
		if perp > lim:
			continue
		var sc: float = maxf(perp, 0) * 3 + l * .25 + (0.35 if o.spec == "raft" else 0.0) - (.3 if o.item != "" else 0.0)
		if sc < bs and _vis(e, o.global_position):
			bs = sc
			best = {o=o, d=l}
	for p in game.players.values():
		if p == self or not p.alive:
			continue
		var d: Vector3 = p.global_position + Vector3(0, .8, 0) - e
		var along := d.dot(f)
		if along > .2 and along < R and (d - f * along).length() < .5 and along * .25 + .2 < bs:
			bs = along * .25 + .2
			best = {p=p, d=along}
	return best
func _vis(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, LevelBuild.L_WORLD | LevelBuild.L_DOOR)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty() or r.position.distance_to(b) < .5
func toggle_grab() -> void:
	if grab:
		release()
		return
	if not alive or roll > 0 or lifted > 0:
		return
	var a := aim()
	if a.is_empty():
		Sfx.ui("click", -12)
		return
	if a.has("p"):
		grab = 60000 + a.p.slot
		gd = clampf(a.d, 1.2, 3.0)
		Sfx.ui("grab", -6)
		return
	var o: Loot = a.o
	grab = o.id
	gd = clampf(a.d, 1.1 + o.ext.length() * .5, reach())
	gl = Vector3.ZERO
	grot = Quaternion(Vector3.UP, yaw).inverse() * o.quaternion
	ghold = 0
	Sfx.ui("grab", -6)
	Store.vib(15)
	game.hud.on_grab(o)
func release(throwf := 0.0) -> void:
	if grab == 0:
		return
	if throwf > 0 and grab < 60000:
		game.c_throw.rpc_id(1, grab, look(), throwf)
	grab = 0
	Sfx.ui("release" if throwf == 0 else "throw", -8)
func _grab_tick(dt: float) -> void:
	if grab == 0:
		return
	if grab >= 60000:
		var p = game.by_slot(grab - 60000)
		if p == null or not p.alive or p.global_position.distance_to(position) > 6:
			grab = 0
		return
	var o = game.objs.get(grab)
	if o == null:
		grab = 0
		return
	ghold += dt
	var d: float = o.global_position.distance_to(cam.global_position)
	if d > reach() + 2.2 + o.ext.length() * .5:
		release()
		game.hud.toast("潮线断了，东西太重或离得太远")
func _process(dt: float) -> void:
	if local:
		var cy := .62 if crouch or roll > 0 else EYE
		cam.position.y = lerpf(cam.position.y, cy + sin(bob * 3.6) * .025 * clampf(speed_now / 3, 0, 1), minf(1, dt * 12))
		shake = maxf(0, shake - dt * 1.8)
		cam.rotation = Vector3(pitch + randf_range(-1, 1) * shake * .04, yaw + randf_range(-1, 1) * shake * .04, sin(roll * 14.0) * .25 if roll > 0 else lerpf(cam.rotation.z, -move.x * .012, minf(1, dt * 6)))
		if alive:
			omni.visible = lamp
			spot.visible = lamp
		omni.light_energy = .75
		vmt = maxf(0, vmt - dt * 3.2)
		vm.rotation = Vector3(-1.1 * sin(vmt * PI), .1, 0)
		vm.position = Vector3(.32, -.3 + sin(bob * 3.6) * .012, -.55 - .25 * sin(vmt * PI))
		var c = cur()
		var k: String = c.id if c else ""
		if k != vm_key:
			vm_key = k
			vm.mesh = MK.from(Data.ITEMS[k].parts, "i:" + k) if k != "" else null
	else:
		_anim(dt)
	_beam()
func net_push(t: int, p: Vector3, y: float, pt: float, fl: int) -> void:
	if buf.size() and t <= buf[-1][0]:
		return
	buf.append([t, p, y, pt, fl])
	if buf.size() > 14:
		buf.pop_front()
func net_lerp(t: float) -> void:
	if buf.is_empty():
		return
	while buf.size() > 2 and buf[1][0] <= t:
		buf.pop_front()
	var a = buf[0]
	var b = buf[mini(1, buf.size() - 1)]
	var f := clampf((t - a[0]) / maxf(1, b[0] - a[0]), 0, 1.15)
	var np: Vector3 = a[1].lerp(b[1], f)
	if a[1].distance_to(b[1]) > 4:
		np = b[1]
	speed_now = lerpf(speed_now, Vector2(np.x - position.x, np.z - position.z).length() / maxf(.001, get_process_delta_time()), .15)
	position = np
	yaw = lerp_angle(a[2], b[2], f)
	pitch = lerpf(a[3], b[3], f)
	flags(b[4])
func flags(f: int) -> void:
	crouch = f & 1
	lamp = f & 2
	sprint = f & 4
	roll = .5 if f & 8 else 0.0
	lifted = .2 if f & 16 else 0.0
func getflags() -> int:
	return int(crouch) | int(lamp) << 1 | int(sprint) << 2 | int(roll > 0) << 3 | int(lifted > 0) << 4
func _anim(dt: float) -> void:
	pose(limbs, dt, yaw, pitch, speed_now, crouch, roll > 0, grab != 0, lifted > 0)
	omni.visible = lamp and alive
	var cv := get_viewport().get_camera_3d()
	body.visible = cv == null or Vector2(cv.global_position.x - global_position.x, cv.global_position.z - global_position.z).length() > .62
	tag.visible = body.visible
	omni.light_energy = 1.1
	var c = cur()
	var k: String = c.id if c else ""
	if k != hk:
		hk = k
		handi.mesh = MK.from(Data.ITEMS[k].parts, "i:" + k) if k != "" else null
	if speed_now > 1.2 and not crouch:
		stept += speed_now * dt
		if stept > 1.9:
			stept = 0
			Sfx.at("step_wood" if game.gen and game.gen.theme.step == "wood" else "step_stone", position, -8 if sprint else -14)
static func pose(o: Dictionary, dt: float, y: float, pt: float, sp: float, cr: bool, ro: bool, gr: bool, li: bool) -> void:
	var r: Node3D = o.root
	o.t = o.get("t", 0.0) + sp * dt * 3.2
	var t: float = o.t
	r.rotation.y = lerp_angle(r.rotation.y, y, minf(1, dt * 14))
	var k := clampf(sp / 4.0, 0, 1)
	r.scale.y = lerpf(r.scale.y, .58 if cr else 1.0, minf(1, dt * 12))
	o.head.rotation.x = pt * .8
	o.head.position.y = 1.22 + absf(sin(t)) * .03 * k
	o.head.rotation.z = sin(t) * .06 * k
	o["l1"].rotation.x = sin(t) * .8 * k
	o["l-1"].rotation.x = -sin(t) * .8 * k
	o["a-1"].rotation.x = lerpf(o["a-1"].rotation.x, 1.45 + pt if gr else sin(t) * .6 * k, minf(1, dt * 12))
	o["a1"].rotation.x = -sin(t) * .6 * k + (2.6 if li else .25)
	r.rotation.x = r.rotation.x - dt * 12 if ro else 0.0
	r.position.y = .35 if ro else 0.0
func _beam() -> void:
	var im := beam.mesh as ImmediateMesh
	im.clear_surfaces()
	if grab == 0 or not alive:
		return
	var e := Vector3.ZERO
	if grab >= 60000:
		var p = game.by_slot(grab - 60000)
		if p == null:
			return
		e = p.global_position + Vector3(0, .8, 0)
	else:
		var o = game.objs.get(grab)
		if o == null:
			return
		e = o.global_position
	var s := cam.global_transform * Vector3(-.28, -.3, -.4) if local else global_position + Basis(Vector3.UP, yaw) * Vector3(-.25, .95, -.4)
	var mid := (eye() + look() * gd).lerp((s + e) * .5, .55)
	var c: Color = Data.PCOL[slot]
	var cp := get_viewport().get_camera_3d()
	if cp == null:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var pr := s
	for i in 13:
		var f := i / 12.0
		var q := s.lerp(mid, f).lerp(mid.lerp(e, f), f) + Vector3(0, sin(f * 20 - Time.get_ticks_msec() * .012) * .015, 0)
		var side := (q - pr if i else mid - s).cross(cp.global_position - q).normalized() * (.014 + .02 * f)
		c.a = .55 + .35 * sin(f * 14 - Time.get_ticks_msec() * .02)
		im.surface_set_color(c)
		im.surface_add_vertex(q + side)
		im.surface_set_color(c)
		im.surface_add_vertex(q - side)
		pr = q
	im.surface_end()
