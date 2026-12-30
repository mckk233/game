class_name Stage
extends Node3D
## 表现层：相机、第一人称枪、传送门渲染、队友、影子、粒子、凝胶
var g: Game
var w: World
var cam: Camera3D
var pv: PortalView
var avatars: Array = []
var gun: Node3D
var gun_mi: Array = []
var gun_kick := 0.0
var bob := 0.0
var shake := 0.0
var shadows: Array = []
var gel_mm := {}
var gel_rev := -1
var gel_t := 0.0
var pings: Array = []
var fov := 80.0
var quality := {}
var cam_override = null      # 截图/过场用
var sway := Vector2.ZERO
var last_yaw := 0.0
var last_pitch := 0.0
var env: WorldEnvironment
var hurt := 0.0

func setup(game: Game) -> void:
	g = game; w = g.w
	quality = Settings.quality()
	fov = Settings.fov
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = LevelMesh.THEMES[w.data.theme % LevelMesh.THEMES.size()].fog
	env.environment = e
	add_child(env)
	cam = Camera3D.new()
	cam.fov = fov; cam.near = 0.05; cam.far = 200.0
	add_child(cam); cam.make_current()
	LevelMesh.build(w)
	pv = PortalView.new(); add_child(pv)
	pv.setup(w, quality.slots, quality.height, quality.recurse)
	cam.cull_mask = pv.main_mask()
	for p in w.players:
		var a := Avatar.new(); add_child(a); a.setup(p); avatars.append(a)
	gun = Node3D.new(); gun.scale = Vector3.ONE * 0.5; cam.add_child(gun)
	for i in 3:
		var mi := MeshInstance3D.new(); mi.mesh = Avatar.gun_mesh(i); mi.material_override = MB.mat()
		mi.layers = 1 << 7
		gun.add_child(mi); gun_mi.append(mi)
	for i in w.objs.size() + 3:
		var mi := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1, 1); mi.mesh = q
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/shadow.gdshader"); mi.material_override = m
		add_child(mi); shadows.append(mi)
	for k in [1, 2, 3]:
		var mm := MultiMeshInstance3D.new(); mm.multimesh = MultiMesh.new()
		mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		var pm := PlaneMesh.new(); pm.size = Vector2(1, 1); mm.multimesh.mesh = pm
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/gelpaint.gdshader")
		m.set_shader_parameter("col", Pal.GEL[k]); mm.material_override = m
		mm.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(200, 100, 200))
		add_child(mm); gel_mm[k] = mm
	g.fx.connect(_fx); g.pinged.connect(_ping)
	refresh_self()

func refresh_self() -> void:
	var me := g.me()
	for a in avatars:
		a.set_self(a.p == me)
		a.label.text = Net.name_of(a.p.who)
	for i in 3: gun_mi[i].visible = me != null and me.who == i

func frame(dt: float) -> void:
	var me := g.me()
	if me == null: return
	var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var t: Transform3D = cam_override if cam_override != null else me.cam_pose(f)
	shake = maxf(shake - dt * 2.5, 0.0)
	if shake > 0.0 and Settings.shake:
		t = t * Transform3D(Basis.from_euler(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.02), Vector3.ZERO)
	cam.global_transform = t
	var sp := Vector2(me.vel.x, me.vel.z).length()
	cam.fov = lerpf(cam.fov, fov + clampf((me.vel.length() - 8.0) * 0.7, 0.0, 12.0), minf(1.0, dt * 6.0))
	# 第一人称枪
	bob += sp * dt * 1.6 if me.grounded else 0.0
	gun_kick = maxf(gun_kick - dt * 5.0, 0.0)
	var dy := angle_difference(last_yaw, me.yaw); var dp := me.pitch - last_pitch
	last_yaw = me.yaw; last_pitch = me.pitch
	sway = sway.lerp(Vector2(clampf(dy, -0.1, 0.1), clampf(dp, -0.1, 0.1)) * 0.5, minf(1.0, dt * 10.0))
	var hold := me.holding != null
	gun.position = gun.position.lerp(Vector3(0.21 + sway.x + sin(bob) * 0.008, (-0.185 if not hold else -0.24) - sway.y - absf(cos(bob)) * 0.010 - clampf(me.vel.y * 0.004, -0.04, 0.04), -0.46 + gun_kick * 0.08), minf(1.0, dt * 18.0))
	gun.basis = Basis.from_euler(Vector3(gun_kick * 0.25 + 0.03, 0.05, 0)).scaled(Vector3.ONE * 0.5)
	gun.visible = me.alive and cam_override == null
	for a in avatars: a.update(dt, f)
	_shadows()
	_gel(dt)
	_pings(dt)
	var vs := get_viewport().get_visible_rect().size
	pv.update(cam, vs.x / vs.y)

func _shadows() -> void:
	var i := 0
	var ss: Array = []
	for o in w.objs: ss.append([o.mid(), 0.95 if o.kind != "turret" else 0.8, o.alive])
	for p in w.players: ss.append([p.global_position + Vector3(0, 0.5, 0), 0.95, p.alive])
	for s in ss:
		var mi: MeshInstance3D = shadows[i]; i += 1
		mi.visible = false
		if not s[2]: continue
		var h := w.ray(s[0], s[0] - Vector3(0, 9, 0), World.SOLID | World.DOOR | World.BRIDGE | World.GLASS)
		if h.is_empty(): continue
		var d: float = s[0].y - h.position.y
		var k := clampf(1.0 - d / 9.0, 0.0, 1.0)
		if k <= 0.02: continue
		mi.visible = true
		mi.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * s[1] * (1.0 + d * 0.12)), h.position + Vector3(0, 0.022, 0))
		if absf(h.normal.y) < 0.95: mi.global_basis = MB.basis_to(h.normal).scaled(Vector3.ONE * s[1])
		mi.material_override.set_shader_parameter("k", k)

func _gel(dt: float) -> void:
	gel_t -= dt
	if gel_rev == w.paint_rev or gel_t > 0.0: return
	gel_t = 0.12; gel_rev = w.paint_rev
	var by := {1: [], 2: [], 3: []}
	for k: Vector4i in w.paint: by[w.paint[k]].append(k)
	for t in by:
		var mm: MultiMesh = gel_mm[t].multimesh
		var n: int = by[t].size()
		if mm.instance_count < n: mm.instance_count = n + 64
		mm.visible_instance_count = n
		var i := 0
		for k: Vector4i in by[t]:
			var nn := Vector3(World.PN[k.w])
			var q := (Vector3(k.x, k.y, k.z) + Vector3.ONE * 0.5) * 0.5
			for a in 3:
				if nn[a] > 0.5: q[a] = floorf(k[a] * 0.5 / 2.0 + 0.01) * 2.0
				elif nn[a] < -0.5: q[a] = ceilf((k[a] + 1) * 0.5 / 2.0 - 0.01) * 2.0
			var h := fposmod(sin(k.x * 12.9 + k.y * 78.2 + k.z * 37.7) * 4375.5, 1.0)
			var b := MB.basis_to(nn).rotated(nn, h * TAU)
			mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (0.95 + h * 0.3)), q + nn * (0.008 + h * 0.006 + t * 0.002)))
			i += 1

# ==================== 特效 ====================
func burst(pos: Vector3, col: Color, n := 16, speed := 3.0, dir := Vector3.ZERO, life := 0.5, size := 0.07, grav := -6.0) -> void:
	if quality.get("fx", 1) == 0: n = n / 2
	var p := CPUParticles3D.new()
	var m := BoxMesh.new(); m.size = Vector3.ONE * size
	p.mesh = m
	var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = col
	p.material_override = mt
	p.amount = maxi(n, 1); p.one_shot = true; p.explosiveness = 0.95; p.lifetime = life
	p.direction = dir if dir != Vector3.ZERO else Vector3.UP
	p.spread = 180.0 if dir == Vector3.ZERO else 40.0
	p.initial_velocity_min = speed * 0.4; p.initial_velocity_max = speed
	p.gravity = Vector3(0, grav, 0)
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0)); p.scale_amount_curve = c
	add_child(p); p.global_position = pos; p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

func streak(a: Vector3, b: Vector3, col: Color, r := 0.05, life := 0.12) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = BeamMesh.cross_mesh(); mi.material_override = BeamMesh.mat("res://shaders/laser.gdshader", col)
	add_child(mi); BeamMesh.place(mi, a, b, r)
	get_tree().create_timer(life).timeout.connect(mi.queue_free)

func _fx(k: String, a: Array) -> void:
	var me := g.me()
	match k:
		"shoot":
			var col: Color = Pal.GATE[a[0]][a[1]]
			var from: Vector3 = a[2]
			if me and a[0] == me.who:
				gun_kick = 1.0
				from = cam.global_transform * Vector3(0.26, -0.2, -0.8)
			else: from = w.players[a[0]].eye() + w.players[a[0]].view_dir() * 0.6 - Vector3(0, 0.35, 0)
			streak(from, a[3], col, 0.07)
			burst(a[3], col, 22 if a[4] else 9, 4.0 if a[4] else 2.0, a[5], 0.45, 0.06)
			Sfx.at("shoot" if a[4] else "shoot_bad", from if not (me and a[0] == me.who) else null, 1.0 if a[1] == 0 else 0.88)
		"portal": Sfx.at("portal_open", a[2])
		"portal_off": Sfx.at("portal_close", a[2])
		"pass": Sfx.at("pass", a[0])
		"jump": Sfx.at("jump", a[0], randf_range(0.95, 1.05), -8)
		"land": Sfx.at("land", a[0], randf_range(0.9, 1.1), clampf(a[1] - 14.0, -14.0, 0.0))
		"step": Sfx.at("step", a[0], randf_range(0.85, 1.15), -14)
		"boing":
			Sfx.at("boing", a[0]); burst(a[0], Pal.GEL[1], 14, 4.0)
		"plate": Sfx.at("plate", a[0]); burst(a[0], Color(0.5, 0.85, 1.0), 14, 5.0, Vector3.UP)
		"splat": burst(a[0], Pal.GEL[a[1]], 5, 2.0, Vector3.ZERO, 0.35, 0.08); Sfx.at("splat", a[0], randf_range(0.8, 1.3), -14)
		"press": Sfx.at("press", a[0])
		"ticktock": Sfx.at("tick", a[0], 1.0, -6)
		"sig":
			if w.ent_by_id.has(a[0]) and w.ent_by_id[a[0]].d.type != "gate":
				Sfx.at("sig_on" if a[1] else "sig_off", w.ent_by_id[a[0]].d.pos, 1.0, -4)
		"door": Sfx.at("door", a[1], 1.0 if a[0] else 0.85, -3)
		"flip": Sfx.at("door", a[0], 1.3)
		"field": Sfx.at("sig_off", a[1], 0.6)
		"grab": Sfx.at("grab", w.objs[a[1]].global_position, 1.0, -6)
		"release": Sfx.at("grab", w.objs[a[0]].global_position, 0.75, -8)
		"obj_die": burst(a[1], Color(0.6, 0.9, 1.0) if a[2] != "burn" else Color(1.0, 0.5, 0.2), 26, 3.0, Vector3.ZERO, 0.8, 0.09, 1.0); Sfx.at("fizz", a[1])
		"obj_spawn": burst(a[1], Color(0.5, 0.9, 1.0), 16, 2.5); Sfx.at("spawn", a[1])
		"die":
			burst(a[1] + Vector3(0, 1, 0), Pal.BODY[a[0]], 40, 6.0, Vector3.ZERO, 0.9, 0.1)
			Sfx.at("die", a[1])
		"respawn": burst(a[1] + Vector3(0, 1, 0), Pal.BODY[a[0]], 24, 3.0, Vector3.ZERO, 0.6, 0.07, 2.0); Sfx.at("spawn", a[1])
		"checkpoint": Sfx.at("checkpoint", a[1])
		"hurt": hurt = minf(hurt + a[1] * 0.02, 1.0); shake = maxf(shake, 0.25)
		"turret_see": Sfx.at("turret_see", a[1])
		"turret_off": Sfx.at("turret_off", a[1])
		"shot": streak(a[0], a[1] + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), randf_range(-0.2, 0.2)), Color(1.0, 0.8, 0.4), 0.02, 0.05); Sfx.at("shot", a[0], randf_range(0.9, 1.1), -6)
		"orb": Sfx.at("orb", a[0])
		"orb_die": Sfx.at("fizz", a[0], 1.4); burst(a[0], Color(1.0, 0.7, 0.3), 16, 4.0)
		"bounce": Sfx.at("bounce", a[0], randf_range(0.95, 1.05), -4); burst(a[0], Color(1.0, 0.8, 0.4), 8, 2.5, Vector3.ZERO, 0.3, 0.05)
		"orb_catch": Sfx.at("sig_on", a[0], 0.7); burst(a[0], Color(1.0, 0.8, 0.4), 30, 5.0)
		"slam": Sfx.at("slam", a[0]); shake = maxf(shake, 0.5 if me and me.global_position.distance_to(a[0]) < 8.0 else 0.0)

func _ping(who: int, pos: Vector3, n: Vector3, kind: int) -> void:
	var nd := Node3D.new(); add_child(nd)
	var c: Color = Pal.BODY[who]
	var m := MB.new_mat(c, 0.8)
	MB.new().torus(0.42, 0.035, Vector3.ZERO, Color.WHITE, 1.0).torus(0.2, 0.03, Vector3.ZERO, Color.WHITE, 1.0).inst(nd, m)
	nd.global_transform = Transform3D(MB.basis_to(n), pos + n * 0.05)
	var l := Label3D.new(); l.font = Tags.font()
	l.text = ["◎ 看这里", "◎ 门开这里", "◎ 站这里", "◎ 放这里"][kind]
	l.font_size = 44; l.pixel_size = 0.0011; l.fixed_size = true; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	l.modulate = c.lerp(Color.WHITE, 0.3); l.outline_size = 12; l.layers = 1 << 7
	add_child(l); l.global_position = pos + n * 0.4 + Vector3(0, 0.3, 0)
	pings.append([nd, l, 7.0])
	Sfx.at("ping", null)

func _pings(dt: float) -> void:
	for p in pings.duplicate():
		p[2] -= dt
		p[0].scale = Vector3.ONE * (1.0 + 0.25 * sin(p[2] * 7.0))
		if p[2] < 1.0: p[1].modulate.a = p[2]
		if p[2] <= 0.0:
			p[0].queue_free(); p[1].queue_free(); pings.erase(p)
