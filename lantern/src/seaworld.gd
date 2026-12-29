extends Node3D
# 海域画面：地形分块加载，只显示附近的内容
const K := preload("res://src/kit.gd")
const D := preload("res://src/data.gd")
const Sim := preload("res://src/sim.gd")
const R := 4
var w
var chunks := {}
var pois := {}
var nds := {}
var mobs := {}
var beams := []
var globs := []
var bcn := {}
var t := 0.0
var scan_t := 0.0
var quake := 0.0
var snow := CPUParticles3D.new()
var vm := StandardMaterial3D.new()
var gm := StandardMaterial3D.new()
var fmesh := []
var fmat := []
var ship_node: Node3D
var trader: Node3D
var nt := 0.0
var ring := []

func build(world) -> void:
	w = world
	vm.vertex_color_use_as_albedo = true
	vm.vertex_color_is_srgb = true
	vm.roughness = 0.95
	gm.vertex_color_use_as_albedo = true
	gm.vertex_color_is_srgb = true
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for x in range(-R - 1, R + 2):
		for y in range(-R - 1, R + 2):
			if Vector2(x, y).length() < R + 0.6: ring.append(Vector2i(x, y))
	ring.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode cull_disabled;\nuniform vec4 col : source_color;\nuniform float glow = 0.5;\nuniform float sway = 0.05;\nvoid vertex() { vec3 o = MODEL_MATRIX[3].xyz; float h = VERTEX.y + 0.5; VERTEX.x += sin(TIME * 1.1 + INSTANCE_CUSTOM.x * 20.0 + h * 2.5) * h * sway; }\nvoid fragment() { ALBEDO = col.rgb; ROUGHNESS = 0.8; EMISSION = col.rgb * glow; }"
	# 0 海笔 1 珊瑚管 2 扇盘 3 高藻 4 锈杆 5 冰晶 6 黑烟囱 7 裂谷刺
	var def := [[0.05, 0.25, 1.0, Color("ff8a5c"), 0.0, 0.06], [0.12, 0.16, 1.0, Color("4fd8c4"), 0.0, 0.05], [0.9, 0.2, 1.0, Color("8a6bd1"), 0.0, 0.02], [0.05, 0.05, 1.0, Color("6fae4c"), 0.0, 0.16],
		[0.1, 0.16, 1.0, Color("a4583a"), 0.0, 0.0], [0.0, 0.3, 1.0, Color("c8f0ff"), 0.0, 0.0], [0.22, 0.6, 1.0, Color("33282a"), 0.0, 0.0], [0.0, 0.22, 1.0, Color("ff5fae"), 0.0, 0.02]]
	for q in def:
		var c := CylinderMesh.new()
		c.top_radius = q[0]
		c.bottom_radius = q[1]
		c.height = q[2]
		c.radial_segments = 5
		c.rings = 5 if q[5] > 0.1 else 1
		fmesh.append(c)
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("col", q[3])
		m.set_shader_parameter("glow", q[4])
		m.set_shader_parameter("sway", q[5])
		fmat.append(m)
	snow.amount = 260
	snow.lifetime = 9
	snow.preprocess = 9
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(35, 22, 35)
	snow.gravity = Vector3(0, -0.15, 0)
	snow.initial_velocity_max = 0.3
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 4
	sm.rings = 2
	snow.mesh = sm
	snow.layers = 2
	snow.material_override = K.mat(Color(0.7, 0.85, 0.9, 0.5), 1, 0, 0.0)
	add_child(snow)
	trader = Node3D.new()
	add_child(trader)
	var pk := K.mat(Color("ff9ad0"), 0.5, 0.1, 0.3)
	K.cyl(trader, 2.6, 2.6, 16, Vector3(0, 1.5, 0), K.mat(Color("6a5a7a"), 0.6, 0.3), Vector3(PI / 2, 0, 0), 2, 8)
	K.ball(trader, 2.6, Vector3(0, 1.5, -8), pk, Vector3.ONE, 2)
	K.box(trader, Vector3(3, 2.6, 5), Vector3(0, 5, 1), pk, Vector3.ZERO, 2)
	for i in 6: K.ball(trader, 0.35, Vector3(2.4 if i % 2 else -2.4, 3.6, -5 + i * 2), K.mat(Color("ffe08a"), 0.3, 0, 3), Vector3.ONE, 2)
	K.omni(trader, Vector3(0, 9, 0), Color("ff9ad0"), 3, 40, 2)
	trader.visible = false

func prewarm(p: Vector3) -> void:
	for q in ring: _chunk(Vector2i(floori(p.x / 64), floori(p.z / 64)) + q)

func _chunk(k: Vector2i) -> void:
	if chunks.has(k): return
	var hs: PackedFloat32Array = w.chunk(k)
	var cs: PackedColorArray = w.ccol[k]
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	v.resize(16 * 16 * 6)
	nn.resize(v.size())
	cc.resize(v.size())
	var bio: int = w.biome(k.x * 64.0 + 32, k.y * 64.0 + 32)
	var wall: Color = D.BIO[bio].w
	var o := 0
	for j in 16:
		for i in 16:
			var q := j * 17 + i
			var a := Vector3(i * 4, hs[q], j * 4)
			var b := Vector3(i * 4 + 4, hs[q + 1], j * 4)
			var d := Vector3(i * 4, hs[q + 17], j * 4 + 4)
			var c := Vector3(i * 4 + 4, hs[q + 18], j * 4 + 4)
			for tr in [[a, b, c], [a, c, d]]:
				var n: Vector3 = (tr[2] - tr[0]).cross(tr[1] - tr[0]).normalized()
				var col: Color = wall.lerp(cs[q], smoothstep(0.55, 0.88, n.y)).darkened(0.2 * absf(sin(o * 1.7 + k.x * 3.1)))
				for e in 3:
					v[o] = tr[e]
					nn[o] = n
					cc[o] = col
					o += 1
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_NORMAL] = nn
	ar[Mesh.ARRAY_COLOR] = cc
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var root := K.add(self, mesh, Vector3(k.x * 64.0, 0, k.y * 64.0), vm, Vector3.ZERO, 2)
	chunks[k] = root
	# 植被
	var r := RandomNumberGenerator.new()
	r.seed = hash(k) + w.seed_v
	var kinds := {}
	for f in D.BIO[bio].fl: kinds[f] = kinds.get(f, 0) + 1
	for f in kinds:
		var xs: Array[Transform3D] = []
		for i in kinds[f] * (13 if f != 3 else 16):
			var p := Vector2(r.randf_range(0, 63.9), r.randf_range(0, 63.9))
			var wx: float = k.x * 64.0 + p.x
			var wz: float = k.y * 64.0 + p.y
			var skip := false
			for z in w.near_poi(wx, wz):
				if w.poi[z].k in ["st", "wreck", "fac", "mine", "cave", "beacon"] and Vector2(wx - w.poi[z].p.x, wz - w.poi[z].p.z).length() < w.poi[z].r * 0.9: skip = true
			if skip: continue
			var hh: float = r.randf_range(1.2, 3.2)
			var ww := r.randf_range(0.7, 1.5)
			match f:
				3: hh = r.randf_range(9, 26); ww = r.randf_range(2.4, 4.5)
				4: hh = r.randf_range(2, 9)
				5: hh = r.randf_range(2, 7); ww = r.randf_range(1.0, 3.0)
				6: hh = r.randf_range(3, 10); ww = r.randf_range(1.2, 2.4)
				7: hh = r.randf_range(3, 12); ww = r.randf_range(1.0, 2.6)
				2: hh = r.randf_range(0.6, 1.4)
			var tl := 0.25 if f not in [3, 6] else 0.06
			xs.append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-tl, tl), r.randf() * TAU, r.randf_range(-tl, tl))) * Basis.from_scale(Vector3(ww, hh, ww)), Vector3(p.x, w.h(wx, wz) + hh * 0.46, p.y)))
		if xs.is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = fmesh[f]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
			mm.set_instance_custom_data(i, Color(r.randf(), 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.layers = 2
		mi.material_override = fmat[f]
		root.add_child(mi)

func _poi(i: int) -> void:
	var q: Dictionary = w.poi[i]
	var n := Node3D.new()
	add_child(n)
	pois[i] = n
	for g in [false, true]:
		var bs: Array = q.box.filter(func(b): return b.g == g)
		if bs.is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = BoxMesh.new()
		mm.instance_count = bs.size()
		for k in bs.size():
			mm.set_instance_transform(k, bs[k].xf * Transform3D(Basis.from_scale(bs[k].h * 2.0), Vector3.ZERO))
			mm.set_instance_color(k, bs[k].c)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.layers = 2
		mi.material_override = gm if g else vm
		n.add_child(mi)
	match q.k:
		"st":
			var lb := Label3D.new()
			lb.text = q.n
			lb.font_size = 160
			lb.pixel_size = 0.03
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lb.position = q.p + Vector3(0, 56, 0)
			lb.modulate = D.ST[q.i].col
			n.add_child(lb)
			K.omni(n, q.p + Vector3(0, 32, 14), D.ST[q.i].col, 5, 70, 2)
			K.omni(n, q.dock + Vector3(0, 9, 0), Color("fff0cc"), 3, 34, 2)
		"beacon": _beacon(n, q)
		"cave": _lid(n, q)
		"fac":
			var l := K.omni(n, q.p + Vector3(0, 16, 0), Color("6fe3cf"), 0.0, 60, 2)
			bcn["f%d" % i] = l
			var gp: Vector3 = w.np(q.gen)
			K.omni(n, gp + Vector3(0, 2, 0), Color("6fe3cf"), 1.2, 12, 2)
		"mine": K.omni(n, q.p + Vector3(0, 12, 0), Color("ffcf4a"), 2.5, 45, 2)
		"wreck": K.omni(n, q.spot + Vector3(0, 6, 0), Color("4fd8c4"), 1.6, 30, 2)

func _lid(n: Node3D, q: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	var u: float = -q.L * 0.5
	while u <= q.L * 0.5:
		var par: Vector3 = w.cave_par(q, u)
		if w.cave_mount(q, u, par.x) >= par.z + 5.0:
			var row := []
			for k in 9:
				var v: float = par.x + (k - 4) / 4.0 * (par.y + 10.0)
				var c: Vector2 = w.cave_xz(q, u, v)
				var bt: float = q.lv + par.z + sin(u * 0.9 + k * 2.1) * 0.7
				row.append([Vector3(c.x, bt, c.y), Vector3(c.x, maxf(bt + 3.0, q.lv + w.cave_mount(q, u, v) + 0.6), c.y)])
			rows.append(row)
		u += 4.0
	var col: Color = D.BIO[q.bio].w
	var tri := func(a: Vector3, b: Vector3, c: Vector3, up: Vector3) -> void:
		var nn := (c - a).cross(b - a).normalized()
		if nn.dot(up) < 0.0:
			var z := b
			b = c
			c = z
			nn = -nn
		st.set_color(col.darkened(0.25 * absf(sin(a.x * 3.1 + b.z))))
		for p in [a, b, c]:
			st.set_normal(nn)
			st.add_vertex(p)
	for i in rows.size() - 1:
		for k in 8:
			for s in 2:
				var up := Vector3.DOWN if s == 0 else Vector3.UP
				tri.call(rows[i][k][s], rows[i][k + 1][s], rows[i + 1][k + 1][s], up)
				tri.call(rows[i][k][s], rows[i + 1][k + 1][s], rows[i + 1][k][s], up)
	if rows.size() > 1:
		for e in [[0, 1], [rows.size() - 1, rows.size() - 2]]:
			var outw: Vector3 = (rows[e[0]][4][0] - rows[e[1]][4][0]).normalized()
			for k in 8:
				var a = rows[e[0]][k]
				var b = rows[e[0]][k + 1]
				tri.call(a[0], b[0], b[1], outw)
				tri.call(a[0], b[1], a[1], outw)
	K.add(n, st.commit(), Vector3.ZERO, vm, Vector3.ZERO, 2)
	for k in 3:
		var uu := [-32.0, 0.0, 32.0][k] as float
		var c: Vector2 = w.cave_xz(q, uu, w.cave_par(q, uu).x)
		K.omni(n, Vector3(c.x, q.lv + 5.0, c.y), D.BIO[q.bio].f.lightened(0.3), 1.6, 30, 2)

func _beacon(b: Node3D, q: Dictionary) -> void:
	b.position = q.p
	var stone := K.mat(Color("5b6f7a"), 0.8, 0.2)
	var brass := K.mat(Color("b5803a"), 0.35, 0.8)
	K.cyl(b, 3, 4.5, 4, Vector3(0, 0, 0), stone, Vector3.ZERO, 2, 6)
	K.cyl(b, 1.2, 1.8, 10, Vector3(0, 7, 0), stone, Vector3.ZERO, 2, 6)
	K.cyl(b, 2.4, 1.4, 0.8, Vector3(0, 12.2, 0), brass, Vector3.ZERO, 2, 6)
	for k in 6:
		var a := k * TAU / 6
		K.cyl(b, 0.12, 0.12, 4, Vector3(cos(a) * 2, 14.5, sin(a) * 2), brass, Vector3.ZERO, 2, 6)
	K.cyl(b, 0.2, 2.6, 1.6, Vector3(0, 17.2, 0), brass, Vector3.ZERO, 2, 6)
	var cm: StandardMaterial3D = K.mat(Color("ffb347"), 0.3, 0, 0.2).duplicate()
	K.ball(b, 1.3, Vector3(0, 14.5, 0), cm, Vector3(1, 1.4, 1), 2)
	K.box(b, Vector3(1.2, 1.6, 0.5), Vector3(0, 4, 2.0), K.mat(Color("5fe0c0"), 0.4, 0, 1.5), Vector3(-0.3, 0, 0), 2)
	bcn[q.i] = [cm, K.omni(b, Vector3(0, 14.5, 4), Color("ffb347"), 0.6, 60, 2)]

func _node(i: int) -> void:
	var q: Dictionary = w.nodes[i]
	var n := Node3D.new()
	n.position = w.np(i)
	add_child(n)
	nds[i] = n
	match q.k:
		"ore", "relic":
			var c: Color = {"scrap": Color("9a7a5a"), "copper": Color("e07a3c"), "titan": Color("b8c8d8"), "lumen": Color("7ff0ff"), "obsid": Color("8a4fe0"), "relic": Color("ffd36b")}[q.it]
			var m := K.mat(c, 0.35, 0.4, {"lumen": 0.7, "obsid": 0.0, "relic": 0.6}.get(q.it, 0.0))
			for k in 4: K.cyl(n, 0.02 if q.it != "scrap" else 0.3, 0.42, 1.1 + (k * 7 % 3) * 0.5, Vector3(cos(k * 1.9) * 0.6, 0.4, sin(k * 1.9) * 0.6), m, Vector3(sin(k * 2.0) * 0.4, k, cos(k * 3.0) * 0.4), 2, 5)
		"crate":
			K.box(n, Vector3(1.5, 0.95, 1.0), Vector3.ZERO, K.mat(Color("5a6b4a"), 0.7, 0.2), Vector3.ZERO, 2)
			K.box(n, Vector3(1.56, 0.14, 1.06), Vector3(0, 0.1, 0), K.mat(Color("ffcf4a"), 0.4, 0, 0.12), Vector3.ZERO, 2)
		"plant":
			for k in 5:
				var a := k * 1.26
				K.cyl(n, 0.05, 0.1, 1.2, Vector3(cos(a) * 0.35, 0.4, sin(a) * 0.35), K.mat(Color("4f9a6a")), Vector3(sin(a) * 0.3, 0, -cos(a) * 0.3), 2, 5)
				K.ball(n, 0.24, Vector3(cos(a) * 0.55, 1.05, sin(a) * 0.55), K.mat(Color("9dffb0"), 0.3, 0, 0.35), Vector3.ONE, 2)
		"gen":
			K.box(n, Vector3(0.9, 0.7, 0.3), Vector3(0, 0.2, -0.4), K.mat(Color("6fe3cf"), 0.3, 0, 1.6), Vector3.ZERO, 2)
		"salv":
			K.cyl(n, 0.7, 0.7, 1.6, Vector3.ZERO, K.mat(Color("d9a441"), 0.5, 0.4), Vector3(0, 0, PI / 2), 2, 8)
			K.cyl(n, 0.76, 0.76, 0.25, Vector3.ZERO, K.mat(Color("5fe0c0"), 0.4, 0, 0.0), Vector3(0, 0, PI / 2), 2, 8)

func _mob(ty: int) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var parts := []
	var bone := K.mat(Color("e0cfae"), 0.7)
	match ty:
		D.RAM:
			var sh := K.mat(Color("7a3f52"), 0.5, 0.2)
			K.ball(n, 1.7, Vector3(0, 0, 0.6), sh, Vector3(1.1, 0.8, 1.5), 2)
			for i in 4: K.cyl(n, 0.1, 0.45, 1.1, Vector3(0, 1.4 - i * 0.1, -0.6 + i * 0.9), bone, Vector3(0.5, 0, 0), 2, 5)
			K.box(n, Vector3(2.6, 1.0, 1.0), Vector3(0, 0, -2.4), bone, Vector3.ZERO, 2)
			for sx in [-1.0, 1.0]:
				K.ball(n, 0.2, Vector3(0.9 * sx, 0.7, -1.7), K.mat(Color("fff27a"), 0.3, 0, 4), Vector3.ONE, 2)
				for i in 3: parts.append(K.box(n, Vector3(1.8, 0.12, 0.7), Vector3(2.2 * sx, -0.2, -0.4 + i * 1.2), sh, Vector3.ZERO, 2))
		D.VEIL:
			var sail := K.mat(Color(0.45, 0.9, 0.95, 0.5), 0.3, 0, 0.9)
			K.cyl(n, 0.1, 2.3, 1.8, Vector3(0, 0.8, 0), sail, Vector3.ZERO, 2, 9)
			K.ball(n, 0.6, Vector3(0, 0.3, 0), K.mat(Color("d9fbff"), 0.3, 0, 3), Vector3.ONE, 2)
			for i in 7:
				var a := i * TAU / 7
				parts.append(K.box(n, Vector3(0.16, 4.2, 0.05), Vector3(cos(a) * 1.6, -2.1, sin(a) * 1.6), sail, Vector3.ZERO, 2))
		D.NEEDLE:
			for i in 7:
				var o := Vector3(sin(i * 2.3), cos(i * 1.7), sin(i * 4.1)) * 0.9
				parts.append(K.cyl(n, 0.02, 0.13, 1.1, o, K.mat(Color("ff7a90"), 0.3, 0.3, 1.2), Vector3(-PI / 2, 0, 0), 2, 5))
		D.RAY:
			var sk := K.mat(Color("2b2350"), 0.6, 0.1)
			var gl := K.mat(Color("ff5f8a"), 0.3, 0, 3)
			K.ball(n, 3, Vector3.ZERO, sk, Vector3(1.1, 0.5, 1.7), 2)
			for sx in [-1.0, 1.0]:
				var piv := Node3D.new()
				n.add_child(piv)
				K.box(piv, Vector3(6, 0.5, 5), Vector3(4.6 * sx, 0, 0), sk, Vector3(0, 0.35 * sx, 0), 2)
				K.box(piv, Vector3(4.5, 0.25, 2.6), Vector3(8.6 * sx, 0, 1.2), sk, Vector3(0, 0.6 * sx, 0), 2)
				for i in 4: K.ball(piv, 0.35, Vector3((2.5 + i * 1.8) * sx, 0.35, -1.2 + i * 0.5), gl, Vector3.ONE, 2)
				K.ball(n, 0.45, Vector3(1.4 * sx, 0.6, -4.2), gl, Vector3.ONE, 2)
				parts.append(piv)
			K.cyl(n, 0.1, 0.6, 9, Vector3(0, 0, 9), sk, Vector3(PI / 2, 0, 0), 2, 6)
			K.omni(n, Vector3(0, 3, 0), Color("ff5f8a"), 2.5, 14, 2)
		D.PUFF:
			var m := K.mat(Color("c8d24a"), 0.5, 0, 0.5)
			parts.append(K.ball(n, 1.2, Vector3.ZERO, m, Vector3.ONE, 2))
			for i in 10: K.cyl(n, 0.0, 0.14, 0.8, Vector3(sin(i * 2.4) * cos(i * 0.9), sin(i * 0.9), cos(i * 2.4) * cos(i * 0.9)) * 1.4, K.mat(Color("ff6b3a"), 0.3, 0, 2), Vector3(i, i * 2, 0), 2, 5)
		D.SPIT:
			var sh := K.mat(Color("4f7a5a"), 0.4, 0.2)
			for i in 4: K.ball(n, 1.5 - i * 0.3, Vector3(0, i * 0.7, 0.6 + i * 0.35), sh, Vector3(1, 0.8, 1), 2)
			K.cyl(n, 0.25, 0.6, 1.8, Vector3(0, -0.2, -1.6), K.mat(Color("b8ff5a"), 0.3, 0, 1.4), Vector3(-PI / 2, 0, 0), 2, 7)
			for i in 5: parts.append(K.box(n, Vector3(0.18, 2.2, 0.1), Vector3(-1 + i * 0.5, -1.5, 0), sh, Vector3.ZERO, 2))
		D.LURE:
			var sk := K.mat(Color("2c2a33"), 0.8)
			K.ball(n, 1.6, Vector3.ZERO, sk, Vector3(1, 0.8, 1.2), 2)
			for i in 6: K.cyl(n, 0.0, 0.12, 0.7, Vector3(-0.9 + i * 0.36, 0.1, -1.7), bone, Vector3(PI if i % 2 else 0.0, 0, 0), 2, 4)
			K.cyl(n, 0.05, 0.08, 2.2, Vector3(0, 1.9, -0.9), sk, Vector3(-0.5, 0, 0), 2, 5)
			parts.append(K.ball(n, 0.4, Vector3(0, 2.9, -1.5), K.mat(Color("ffd36b"), 0.3, 0, 4), Vector3.ONE, 2))
			K.omni(n, Vector3(0, 3.2, -1.8), Color("ffd36b"), 1.6, 12, 2)
		D.CRAWL, D.GUARD:
			var g := ty == D.GUARD
			var sc := 1.7 if g else 0.75
			var sh := K.mat(Color("8a5a2c") if g else Color("5f3f7a"), 0.5, 0.3)
			var ly := 2
			K.ball(n, sc, Vector3.ZERO, sh, Vector3(1.2, 0.55, 0.9), ly)
			for sx in [-1.0, 1.0]:
				K.ball(n, sc * 0.12, Vector3(0.35 * sc * sx, 0.5 * sc, -0.75 * sc), K.mat(Color("ff6b5a"), 0.3, 0, 4), Vector3.ONE, ly)
				K.box(n, Vector3(0.35, 0.3, 1.0) * sc, Vector3(0.9 * sx, 0, -1.2) * sc, sh, Vector3(0, 0.3 * sx, 0), ly)
				for i in 3: parts.append(K.box(n, Vector3(1.2, 0.14, 0.14) * sc, Vector3(1.4 * sx, -0.2, -0.3 + i * 0.45) * sc, sh, Vector3(0, 0, -0.4 * sx), ly))
		D.EEL:
			var sk := K.mat(Color("3a7a8a"), 0.4, 0.2, 0.15)
			for i in 9: parts.append(K.ball(n, 0.75 - i * 0.06, Vector3(0, 0, i * 1.0), sk, Vector3(0.9, 0.9, 1.3), 2))
			for sx in [-1, 1]: K.ball(n, 0.14, Vector3(0.4 * sx, 0.3, -0.7), K.mat(Color("d8ff6a"), 0.3, 0, 4), Vector3.ONE, 2)
		D.TURT:
			var sh := K.mat(Color("4f6a5a"), 0.7)
			K.ball(n, 5, Vector3.ZERO, sh, Vector3(1, 0.5, 1.2), 2)
			K.ball(n, 1.6, Vector3(0, 0.4, -6.6), K.mat(Color("7a9a7a")), Vector3.ONE, 2)
			for i in 6: K.ball(n, 0.5, Vector3(cos(i * 1.05) * 2.6, 2.1, sin(i * 1.05) * 3.2), K.mat(Color("ffc46b"), 0.3, 0, 2.5), Vector3.ONE, 2)
			for sx in [-1.0, 1.0]:
				for z in [-3.0, 3.2]: parts.append(K.box(n, Vector3(4, 0.4, 1.8), Vector3(5.4 * sx, -0.6, z), K.mat(Color("7a9a7a")), Vector3.ZERO, 2))
			K.omni(n, Vector3(0, 5, 0), Color("ffc46b"), 1.6, 18, 2)
		D.SHOAL:
			for i in 9: parts.append(K.box(n, Vector3(0.12, 0.4, 0.9), Vector3(sin(i * 2.1), cos(i * 1.3), sin(i * 3.7)) * 1.6, K.mat(Color("cfe8f0"), 0.2, 0.7, 0.3), Vector3.ZERO, 2))
		D.BELL:
			var sail := K.mat(Color(0.6, 0.35, 0.95, 0.5), 0.3, 0, 1.0)
			K.cyl(n, 2.0, 8.5, 7, Vector3(0, 3, 0), sail, Vector3.ZERO, 2, 12)
			K.ball(n, 2.4, Vector3(0, 1, 0), K.mat(Color("ffd9ff"), 0.3, 0, 3), Vector3.ONE, 2)
			for i in 12:
				var a := i * TAU / 12
				parts.append(K.box(n, Vector3(0.4, 16, 0.12), Vector3(cos(a) * 6.5, -8, sin(a) * 6.5), sail, Vector3.ZERO, 2))
			K.omni(n, Vector3(0, -3, 0), Color("c08aff"), 4, 40, 2)
		D.WYRM:
			var sh := K.mat(Color("8a6a4a"), 0.8)
			for i in 9: parts.append(K.cyl(n, 2.6 - i * 0.18, 2.9 - i * 0.18, 2.6, Vector3(0, 0, i * 2.4), sh if i % 2 else K.mat(Color("5a4436"), 0.8), Vector3(PI / 2, 0, 0), 2, 8))
			for i in 8: K.cyl(n, 0.0, 0.5, 2.4, Vector3(cos(i * PI / 4) * 2.0, sin(i * PI / 4) * 2.0, -2.2), bone, Vector3(-PI / 2, 0, 0), 2, 5)
			K.ball(n, 1.2, Vector3(0, 0, -1), K.mat(Color("ff6b3a"), 0.3, 0, 3), Vector3.ONE, 2)
		D.MAW:
			var sk := K.mat(Color("3f4a52"), 0.5, 0.1)
			K.cyl(n, 0.7, 1.7, 3.2, Vector3(0, 0, 0.2), sk, Vector3(PI / 2, 0, 0), 2, 7)
			K.cyl(n, 1.7, 0.2, 4.2, Vector3(0, 0, 3.7), sk, Vector3(-PI / 2, 0, 0), 2, 7)
			for j in 2:
				var jaw := K.box(n, Vector3(2.2, 0.5, 2.0), Vector3(0, 0.55 - j * 1.1, -2.0), sk, Vector3(0.2 - j * 0.4, 0, 0), 2)
				parts.append(jaw)
				for i in 6: K.cyl(jaw, 0.0, 0.13, 0.6, Vector3(-0.9 + i * 0.36, -0.4 + j * 0.8, -0.8), bone, Vector3(PI if j == 0 else 0.0, 0, 0), 2, 4)
			K.box(n, Vector3(0.2, 2.0, 1.4), Vector3(0, 1.7, 0.8), sk, Vector3(0.5, 0, 0), 2)
			K.box(n, Vector3(0.16, 2.8, 1.0), Vector3(0, 0, 5.8), sk, Vector3.ZERO, 2)
			for sx in [-1, 1]:
				K.box(n, Vector3(2.4, 0.16, 1.1), Vector3(1.9 * sx, -0.3, 0.6), sk, Vector3(0, 0.5 * sx, 0), 2)
				K.ball(n, 0.16, Vector3(0.95 * sx, 0.7, -1.4), K.mat(Color("ff5a3a"), 0.3, 0, 5), Vector3.ONE, 2)
		D.ZAP:
			var sk := K.mat(Color("2e5a7a"), 0.4, 0.2)
			var gl := K.mat(Color("8fd8ff"), 0.3, 0, 4)
			K.ball(n, 1.1, Vector3.ZERO, sk, Vector3(1, 0.5, 1.5), 2)
			for sx in [-1.0, 1.0]:
				parts.append(K.box(n, Vector3(2.4, 0.2, 1.9), Vector3(1.6 * sx, 0, 0), sk, Vector3(0, 0.4 * sx, 0), 2))
				for i in 3: K.ball(n, 0.13, Vector3((0.8 + i * 0.6) * sx, 0.2, -0.3 + i * 0.2), gl, Vector3.ONE, 2)
			for i in 5: K.ball(n, 0.2 - i * 0.02, Vector3(0, 0, 1.8 + i * 0.6), gl if i % 2 else sk, Vector3.ONE, 2)
		D.TICK:
			var sk := K.mat(Color("7a7f3a"), 0.5, 0.3)
			K.ball(n, 0.6, Vector3.ZERO, sk, Vector3(1, 0.6, 1.2), 2)
			K.ball(n, 0.12, Vector3(0, 0.2, -0.7), K.mat(Color("ff6b5a"), 0.3, 0, 4), Vector3.ONE, 2)
			for i in 6: parts.append(K.box(n, Vector3(0.7, 0.07, 0.07), Vector3(0.6 * (1 if i % 2 else -1), -0.15, -0.4 + (i / 2) * 0.4), sk, Vector3.ZERO, 2))
		D.DART:
			var sk := K.mat(Color("8a7a9a"), 0.4, 0.3)
			K.cyl(n, 0.15, 0.7, 2.0, Vector3(0, 0, -0.4), sk, Vector3(-PI / 2, 0, 0), 2, 6)
			K.cyl(n, 0.7, 0.1, 1.6, Vector3(0, 0, 1.4), sk, Vector3(-PI / 2, 0, 0), 2, 6)
			for i in 7: K.cyl(n, 0.0, 0.08, 1.5, Vector3(sin(i * 0.9 - 2.7) * 0.6, 0.6 + cos(i * 0.9 - 2.7) * 0.3, 0.3), bone, Vector3(0.9, 0, sin(i) * 0.4), 2, 4)
			parts.append(K.box(n, Vector3(0.1, 1.3, 0.6), Vector3(0, 0, 2.3), sk, Vector3.ZERO, 2))
		D.INK:
			var sk := K.mat(Color("6a2f52"), 0.5)
			K.ball(n, 1.3, Vector3(0, 0.4, 0.9), sk, Vector3(1, 1, 1.5), 2)
			for sx in [-1, 1]: K.ball(n, 0.24, Vector3(0.9 * sx, 0.5, -0.4), K.mat(Color("ffe08a"), 0.3, 0, 3), Vector3.ONE, 2)
			for i in 8:
				var a := i * TAU / 8
				parts.append(K.cyl(n, 0.05, 0.22, 3.0, Vector3(cos(a) * 0.7, sin(a) * 0.6, -2.0), sk, Vector3(-PI / 2, 0, 0), 2, 5))
		D.BURR:
			var sh := K.mat(Color("5a4a3a"), 0.8)
			K.ball(n, 2.1, Vector3.ZERO, sh, Vector3(1, 0.55, 1.15), 2)
			for i in 9: K.cyl(n, 0.0, 0.35, 1.3, Vector3(sin(i * 2.3) * 1.2, 1.1, cos(i * 2.3) * 1.3), bone, Vector3.ZERO, 2, 5)
			K.ball(n, 0.6, Vector3(0, 0.1, -2.5), sh, Vector3.ONE, 2)
			for sx in [-1, 1]:
				K.ball(n, 0.13, Vector3(0.3 * sx, 0.4, -2.95), K.mat(Color("ff8a3a"), 0.3, 0, 4), Vector3.ONE, 2)
				for z in [-1.0, 1.3]: parts.append(K.box(n, Vector3(1.5, 0.25, 0.8), Vector3(2.2 * sx, -0.3, z), sh, Vector3.ZERO, 2))
		D.NEST:
			var fl := K.mat(Color("8a3a4a"), 0.7, 0, 0.15)
			K.ball(n, 2.4, Vector3(0, -0.6, 0), fl, Vector3(1.1, 0.9, 1.1), 2)
			for i in 8:
				var a := i * 0.79
				parts.append(K.ball(n, 0.75, Vector3(cos(a) * 1.8, 0.7 + (i % 3) * 0.6, sin(a) * 1.8), K.mat(Color("ffb05a"), 0.3, 0, 1.6), Vector3.ONE, 2))
			K.omni(n, Vector3(0, 3, 0), Color("ff8a5a"), 1.8, 16, 2)
		D.COLO:
			var sh := K.mat(Color("4a5a52"), 0.8, 0.1)
			K.ball(n, 5.2, Vector3(0, 0, 1), sh, Vector3(1, 0.75, 1.7), 2)
			for i in 6: K.box(n, Vector3(3.6 - i * 0.4, 1.2, 2.0), Vector3(0, 3.9 - i * 0.35, -4 + i * 2.4), K.mat(Color("7a5040"), 0.8, 0.3), Vector3(0.2, 0, 0), 2)
			K.ball(n, 3.0, Vector3(0, -0.4, -7.6), sh, Vector3(1.1, 0.8, 1.1), 2)
			for i in 9: K.cyl(n, 0.0, 0.35, 1.8, Vector3(-2.4 + i * 0.6, -1.2, -9.8), bone, Vector3(PI if i % 2 else 0.0, 0, 0), 2, 5)
			for sx in [-1, 1]:
				K.ball(n, 0.45, Vector3(2.0 * sx, 1.0, -9.4), K.mat(Color("ffd36b"), 0.3, 0, 5), Vector3.ONE, 2)
				parts.append(K.box(n, Vector3(6, 0.6, 3), Vector3(6.6 * sx, -1.6, -1), sh, Vector3(0, 0.4 * sx, 0), 2))
			K.omni(n, Vector3(0, 6, -6), Color("ffd36b"), 2.5, 26, 2)
		D.SHADE:
			var sk := K.mat(Color("1c2230"), 0.3, 0.3)
			K.cyl(n, 0.1, 0.8, 3.0, Vector3(0, 0, -0.8), sk, Vector3(-PI / 2, 0, 0), 2, 6)
			K.cyl(n, 0.8, 0.2, 2.4, Vector3(0, 0, 1.9), sk, Vector3(-PI / 2, 0, 0), 2, 6)
			K.box(n, Vector3(0.12, 1.4, 1.0), Vector3(0, 0.9, 0.4), sk, Vector3(0.5, 0, 0), 2)
			parts.append(K.box(n, Vector3(0.1, 1.6, 0.8), Vector3(0, 0, 3.2), sk, Vector3.ZERO, 2))
			for sx in [-1, 1]:
				K.box(n, Vector3(1.6, 0.1, 0.8), Vector3(1.0 * sx, 0, 0.2), sk, Vector3(0, 0.5 * sx, 0), 2)
				K.ball(n, 0.12, Vector3(0.35 * sx, 0.25, -1.4), K.mat(Color("ff3a4a"), 0.3, 0, 5), Vector3.ONE, 2)
		D.WHALE:
			var sk := K.mat(Color("3d5568"), 0.7)
			var bl := K.mat(Color("9fb2b8"), 0.8)
			K.ball(n, 5.0, Vector3(0, 0, 0), sk, Vector3(0.95, 0.8, 1.9), 2)
			K.ball(n, 4.0, Vector3(0, -1.1, -3.5), bl, Vector3(0.95, 0.7, 1.7), 2)
			K.cyl(n, 0.9, 3.4, 9.0, Vector3(0, 0.3, 11.0), sk, Vector3(PI / 2, 0, 0), 2, 9)
			for i in 5: K.box(n, Vector3(0.12, 0.12, 6.0), Vector3(-1.6 + i * 0.8, -3.6, -4.5), sk, Vector3.ZERO, 2)
			for i in 4: # 背上长着的灯苔
				K.ball(n, 0.35, Vector3(sin(i * 2.0) * 1.2, 3.9 - i * 0.25, -2.0 + i * 2.6), K.mat(Color("9fe8ff"), 0.3, 0, 2.2), Vector3.ONE, 2)
			for sx in [-1.0, 1.0]:
				K.ball(n, 0.3, Vector3(4.0 * sx, -0.3, -5.6), K.mat(Color("ffe9b0"), 0.3, 0, 1.6), Vector3.ONE, 2)
				parts.append(K.box(n, Vector3(6.5, 0.4, 2.2), Vector3(6.2 * sx, -1.8, -1.5), sk, Vector3(0, -0.4 * sx, 0), 2))
				parts.append(K.box(n, Vector3(4.2, 0.35, 2.0), Vector3(2.0 * sx, 0.4, 16.0), sk, Vector3(0, -0.45 * sx, 0), 2))
		D.GULP:
			var sk := K.mat(Color("2a2432"), 0.5, 0.1)
			var gm2 := K.mat(Color("7a2f3a"), 0.7)
			for j in 2: # 上下颚
				var jaw := Node3D.new()
				jaw.position = Vector3(0, 0, -0.5)
				n.add_child(jaw)
				var sy := 1.0 if j == 0 else -1.0
				K.cyl(jaw, 0.5, 2.6, 5.5, Vector3(0, 0.6 * sy, -2.8), sk, Vector3(-PI / 2, 0, 0), 2, 8).scale = Vector3(1, 1, 0.38)
				K.cyl(jaw, 0.3, 2.1, 4.8, Vector3(0, 0.2 * sy, -2.6), gm2, Vector3(-PI / 2, 0, 0), 2, 8).scale = Vector3(1, 1, 0.3)
				for i in 9:
					var a := (i - 4) * 0.27
					K.cyl(jaw, 0.0, 0.14, 1.1, Vector3(sin(a) * 1.9, -0.25 * sy, -1.4 - cos(a) * 3.2), bone, Vector3(PI if j == 0 else 0.0, 0, 0), 2, 4)
				parts.append(jaw)
			for i in 9: parts.append(K.ball(n, 2.5 - i * 0.24, Vector3(0, 0, 0.8 + i * 2.1), sk, Vector3(0.9, 1, 1.15), 2))
			for sx in [-1, 1]: K.ball(n, 0.15, Vector3(1.0 * sx, 1.7, -2.4), K.mat(Color("ff4a6a"), 0.3, 0, 5), Vector3.ONE, 2)
		D.SQUID:
			var sk := K.mat(Color("7a2a35"), 0.45, 0.1)
			K.ball(n, 2.4, Vector3(0, 0.4, 0), sk, Vector3(1, 0.9, 1), 2)
			K.cyl(n, 0.2, 2.3, 7.5, Vector3(0, 5.0, 0), sk, Vector3.ZERO, 2, 9)
			for sx in [-1.0, 1.0]:
				K.box(n, Vector3(2.6, 2.4, 0.25), Vector3(1.4 * sx, 7.4, 0), sk, Vector3(0, 0, 0.6 * sx), 2)
				K.ball(n, 0.6, Vector3(1.9 * sx, 0.3, -1.0), K.mat(Color("ffe08a"), 0.3, 0, 1.8), Vector3.ONE, 2)
				K.ball(n, 0.28, Vector3(2.25 * sx, 0.3, -1.35), K.mat(Color("0a0608"), 0.2), Vector3.ONE, 2)
			for i in 8:
				var a := i * TAU / 8 + 0.2
				var arm := Node3D.new()
				arm.position = Vector3(cos(a) * 1.7, -0.8, sin(a) * 1.7)
				arm.rotation = Vector3(0, -a, 0)
				n.add_child(arm)
				K.cyl(arm, 0.42, 0.3, 3.6, Vector3(1.0, -1.4, 0), sk, Vector3(0, 0, 0.62), 2, 6)
				K.cyl(arm, 0.3, 0.05, 5.6, Vector3(1.9, -5.2, 0), sk, Vector3(0, 0, -0.06), 2, 6)
				parts.append(arm)
		D.BONE:
			var sk := K.mat(Color("39424a"), 0.6, 0.1)
			var pl := K.mat(Color("cdbf9c"), 0.75)
			K.cyl(n, 0.9, 2.5, 6.0, Vector3(0, 0, -1.6), sk, Vector3(-PI / 2, 0, 0), 2, 9)
			K.cyl(n, 2.5, 0.35, 9.0, Vector3(0, 0, 5.8), sk, Vector3(-PI / 2, 0, 0), 2, 9)
			for i in 5: K.box(n, Vector3(3.6 - i * 0.5, 0.45, 1.9), Vector3(0, 2.3 - i * 0.28, -2.2 + i * 1.9), pl, Vector3(0.18, 0, 0), 2)
			K.box(n, Vector3(3.4, 1.7, 2.6), Vector3(0, 0.7, -4.6), pl, Vector3(0.15, 0, 0), 2)
			for i in 7: K.cyl(n, 0.0, 0.2, 1.0, Vector3(-1.3 + i * 0.43, -0.5, -5.7), bone, Vector3(PI, 0, 0), 2, 4)
			K.box(n, Vector3(0.3, 3.4, 2.2), Vector3(0, 3.4, 1.8), pl, Vector3(0.5, 0, 0), 2)
			for sx in [-1.0, 1.0]:
				K.ball(n, 0.2, Vector3(1.75 * sx, 0.7, -5.2), K.mat(Color("ff7a2a"), 0.3, 0, 5), Vector3.ONE, 2)
				K.box(n, Vector3(4.2, 0.3, 1.9), Vector3(3.4 * sx, -0.8, 0.4), sk, Vector3(0, 0.5 * sx, 0), 2)
			parts.append(K.box(n, Vector3(0.3, 5.0, 1.7), Vector3(0, 0.3, 10.4), sk, Vector3.ZERO, 2))
		D.SAW:
			var sk := K.mat(Color("5f6f5a"), 0.5, 0.2)
			K.cyl(n, 0.35, 0.95, 2.4, Vector3(0, 0, -0.4), sk, Vector3(-PI / 2, 0, 0), 2, 7)
			K.cyl(n, 0.95, 0.12, 3.4, Vector3(0, 0, 2.5), sk, Vector3(-PI / 2, 0, 0), 2, 7)
			K.box(n, Vector3(0.45, 0.14, 2.6), Vector3(0, 0, -2.7), bone, Vector3.ZERO, 2)
			for i in 6: for sx in [-1, 1]: K.cyl(n, 0.0, 0.1, 0.45, Vector3(0.4 * sx, 0, -1.7 - i * 0.4), bone, Vector3(0, 0, -PI / 2 * sx), 2, 4)
			for sx in [-1, 1]:
				K.box(n, Vector3(1.6, 0.12, 0.8), Vector3(1.3 * sx, -0.1, 0.4), sk, Vector3(0, 0.5 * sx, 0), 2)
				K.ball(n, 0.12, Vector3(0.5 * sx, 0.4, -1.1), K.mat(Color("ffd36b"), 0.3, 0, 4), Vector3.ONE, 2)
			parts.append(K.box(n, Vector3(0.12, 1.8, 0.9), Vector3(0, 0, 4.2), sk, Vector3.ZERO, 2))
		D.LEECH:
			var sk := K.mat(Color("6a3a4a"), 0.3, 0.1)
			for i in 5: parts.append(K.ball(n, 0.32 - i * 0.04, Vector3(0, 0, -0.6 + i * 0.4), sk, Vector3(1, 0.8, 1.2), 2))
			K.cyl(n, 0.3, 0.2, 0.15, Vector3(0, 0, -0.95), bone, Vector3(-PI / 2, 0, 0), 2, 7)
		D.ECHO:
			var sail := K.mat(Color(0.55, 0.75, 0.7, 0.55), 0.3, 0, 0.0)
			for i in 3: K.cyl(n, 0.2, 1.7 - i * 0.35, 0.7, Vector3(0, 0.9 - i * 0.7, 0), sail, Vector3.ZERO, 2, 10)
			parts.append(K.ball(n, 0.45, Vector3(0, 0.2, 0), K.mat(Color("8affd8"), 0.3, 0, 2.5), Vector3.ONE, 2))
			for i in 6: K.box(n, Vector3(0.08, 3.0, 0.08), Vector3(cos(i * 1.05) * 0.8, -2.0, sin(i * 1.05) * 0.8), sail, Vector3.ZERO, 2)
		D.NOX:
			var sk := K.mat(Color("0b0b10"), 0.25, 0.3)
			K.ball(n, 1.1, Vector3(0, 0, -0.6), sk, Vector3(0.9, 0.7, 1.7), 2)
			for i in 5: K.ball(n, 0.8 - i * 0.13, Vector3(0, 0, 1.0 + i * 0.8), sk, Vector3(1, 0.7, 1.2), 2)
			for i in 6: K.cyl(n, 0.0, 0.09, 0.8, Vector3(-0.6 + i * 0.24, -0.35, -2.1), K.mat(Color("d8dce8"), 0.3), Vector3(PI if i % 2 else 0.0, 0, 0), 2, 4)
			for sx in [-1.0, 1.0]:
				parts.append(K.box(n, Vector3(2.8, 0.08, 1.3), Vector3(1.8 * sx, 0, 0.2), sk, Vector3(0, 0.5 * sx, 0), 2))
				K.ball(n, 0.06, Vector3(0.45 * sx, 0.35, -1.9), K.mat(Color("e8f0ff"), 0.3, 0, 1.5), Vector3.ONE, 2)
	n.set_meta("parts", parts)
	n.set_meta("ty", ty)
	return n

func apply(s: Sim, dt: float, eye: Vector3) -> void:
	t += dt
	quake = maxf(0.0, quake - dt)
	scan_t = maxf(0.0, scan_t - dt)
	snow.position = eye
	var ck := Vector2i(floori(eye.x / 64), floori(eye.z / 64))
	for q in ring:
		if not chunks.has(ck + q):
			_chunk(ck + q)
			break
	nt -= dt
	if nt <= 0.0:
		nt = 0.4
		for k in chunks.keys():
			if Vector2(k - ck).length() > R + 2.2:
				chunks[k].queue_free()
				chunks.erase(k)
		for i in w.poi.size():
			var d: float = w.poi[i].p.distance_to(eye)
			if d < 300.0 and not pois.has(i): _poi(i)
			elif d > 350.0 and pois.has(i):
				pois[i].queue_free()
				pois.erase(i)
				bcn.erase(w.poi[i].i if w.poi[i].k == "beacon" else "f%d" % i)
		var near := {}
		for i in w.nodes_near(eye, 120.0):
			near[i] = true
			if not s.gone(i) or w.nodes[i].k == "gen":
				if not nds.has(i): _node(i)
			elif nds.has(i):
				nds[i].queue_free()
				nds.erase(i)
		for i in nds.keys():
			if not near.has(i):
				nds[i].queue_free()
				nds.erase(i)
	for k in bcn:
		if k is int:
			var l: float = s.lit[k]
			bcn[k][0].emission_energy_multiplier = 0.2 + l * (5.0 if l >= 1.0 else 1.5 + sin(t * 20))
			bcn[k][1].light_energy = 0.8 + l * 6.0
		else: bcn[k].light_energy = 4.0 if s.P.fac.has(int(k.substr(1))) else 0.0
	for i in nds:
		if w.nodes[i].k == "salv": nds[i].rotation.y = t * 0.5
	trader.visible = s.trader_t > 0.0
	trader.position = s.trader
	for id in mobs.keys():
		if not s.mobs.has(id):
			mobs[id].queue_free()
			mobs.erase(id)
	var inv := transform.affine_inverse()
	for id in s.mobs:
		var m: Dictionary = s.mobs[id]
		if not mobs.has(id):
			mobs[id] = _mob(m.t)
			mobs[id].position = m.p
			if m.get("el", false): mobs[id].scale = Vector3.ONE * 1.5
		var n: Node3D = mobs[id]
		var k := 1.0 - exp(-dt * 12.0)
		if n.get_meta("in", false) != (m.st == 3):
			n.set_meta("in", m.st == 3)
			K.relayer(n, 1 if m.st == 3 else 2)
		var on: bool = m.st == 2 and m.t in D.LATCH
		if m.st == 3 or on: # 舱内的和吸在船壳上的都用船坐标，船开起来也不会拖影、插进船里
			var to: Vector3 = m.p if m.st == 3 else s.xf().affine_inverse() * m.p
			var lp: Vector3 = n.get_meta("lp", to if m.st == 3 else transform * n.position)
			lp = lp.lerp(to, k)
			n.set_meta("lp", lp)
			var bs := Basis(Vector3.UP, m.yaw if m.st == 3 else 0.0)
			if on and m.t in [D.TICK, D.CRAWL, D.LEECH]: # 肚皮贴着船壳
				var u := Vector3(lp.x, lp.y - 1.5, 0).normalized()
				bs = Basis(u.cross(Vector3.BACK), u, Vector3.BACK) if u != Vector3.ZERO else bs
			n.transform = inv * Transform3D(bs.scaled(Vector3.ONE * (1.5 if m.get("el", false) else 1.0)), lp)
		else:
			if n.has_meta("lp"):
				n.remove_meta("lp")
				n.rotation = Vector3(0, m.yaw, 0)
			n.position = n.position.lerp(m.p, k)
			n.rotation.y = lerp_angle(n.rotation.y, m.yaw, k)
			if m.t == D.WYRM: n.rotation.x = lerpf(n.rotation.x, 1.3 if m.st == 1 else 0.0, k)
			elif m.t == D.SQUID: n.rotation.x = lerpf(n.rotation.x, -1.25, k)
		var ps: Array = n.get_meta("parts")
		for i in ps.size():
			match int(m.t):
				D.MAW: ps[i].rotation.x = (0.2 - i * 0.4) + (0.35 * absf(sin(t * 5)) if m.st == 1 else 0.05) * (1 if i == 0 else -1)
				D.ZAP, D.BURR, D.COLO: ps[i].rotation.z = sin(t * 3 + i * PI) * 0.35
				D.INK: ps[i].rotation.x = -PI / 2 + sin(t * 3 + i) * 0.3
				D.TICK, D.DART: ps[i].rotation.y = sin(t * 11 + i) * 0.35
				D.NEST: ps[i].scale = Vector3.ONE * (1.0 + sin(t * 2.5 + i) * 0.15)
				D.RAM, D.TURT: ps[i].rotation.z = sin(t * (7 if m.t == D.RAM else 2) + i) * 0.45
				D.VEIL, D.BELL, D.SPIT: ps[i].rotation.x = sin(t * 1.8 + i) * 0.25
				D.NEEDLE, D.SHOAL: ps[i].rotation.y = sin(t * 12 + i) * 0.25
				D.RAY: ps[i].rotation.z = sin(t * 2.2) * 0.35 * (1 if i == 0 else -1)
				D.PUFF: ps[i].scale = Vector3.ONE * (1.0 + sin(t * 3 + id) * 0.12)
				D.LURE: ps[i].position.y = 2.9 + sin(t * 2) * 0.15
				D.CRAWL, D.GUARD: ps[i].rotation.y = sin(t * 9 + i * 2) * 0.35
				D.EEL, D.WYRM: ps[i].position.x = sin(t * 4 - i * 0.7) * (0.6 if m.t == D.EEL else 0.9)
				D.SHADE, D.SAW: ps[i].rotation.y = sin(t * 9) * 0.5
				D.BONE: ps[i].rotation.y = sin(t * 3) * 0.4
				D.WHALE: ps[i].rotation.z = sin(t * 0.9 + i * PI) * 0.22
				D.NOX: ps[i].rotation.z = sin(t * 4 + i * PI) * 0.4
				D.ECHO: ps[i].scale = Vector3.ONE * (1.0 + sin(t * 4) * 0.3)
				D.LEECH: ps[i].position.x = sin(t * 7 - i) * 0.12
				D.GULP:
					if i < 2: ps[i].rotation.x = (0.12 + (0.5 if m.st == 1 else 0.08 + 0.08 * sin(t))) * (1 if i == 0 else -1)
					else: ps[i].position.x = sin(t * 1.8 - i * 0.55) * 0.2 * (i - 2)
				D.SQUID: ps[i].rotation.z = -0.35 if m.st == 2 else sin(t * 1.5 + i) * 0.22 - 0.25
	for b in beams.duplicate():
		b[1] -= dt
		if b[1] <= 0.0:
			b[0].queue_free()
			beams.erase(b)
	for g in globs.duplicate():
		g[3] += dt / g[4]
		g[0].position = g[1].lerp(g[2], minf(1.0, g[3]))
		if g[3] >= 1.0:
			burst(g[2], Color("b8ff5a"), 14, 4)
			g[0].queue_free()
			globs.erase(g)

func glob(a: Vector3, b: Vector3, tm: float, bony := false) -> void:
	globs.append([K.ball(self, 0.28 if bony else 0.45, a, K.mat(Color("fff0d0") if bony else Color("b8ff5a"), 0.3, 0, 3), Vector3.ONE, 2), a, b, 0.0, maxf(0.1, tm)])
func flare(p: Vector3, id: String) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	var c := Color("ffe9b0") if id == "flare" else Color("ff7ad0")
	K.ball(n, 0.3, Vector3.ZERO, K.mat(c, 0.3, 0, 6), Vector3.ONE, 2)
	K.omni(n, Vector3.ZERO, c, 9 if id == "flare" else 3, 60 if id == "flare" else 25, 2)
	get_tree().create_timer(40.0 if id == "flare" else 25.0).timeout.connect(func(): if is_instance_valid(n): n.queue_free())
func beam(a: Vector3, b: Vector3, big: bool) -> void:
	var d := b - a
	if d.length() < 0.5: return
	var ww := 0.12 if big else 0.05
	var m := K.box(self, Vector3(ww, ww, d.length()), (a + b) / 2, K.mat(Color("ffe08a"), 0.3, 0, 5), Vector3.ZERO, 3)
	m.basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
	beams.append([m, 0.09])
func burst(p: Vector3, c: Color, n: int, spd: float) -> void:
	var q := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07 # 太大的话贴近镜头会糊住屏幕
	sm.height = 0.14
	sm.radial_segments = 6
	sm.rings = 3
	q.mesh = sm
	q.layers = 3
	q.material_override = K.mat(c, 0.4, 0, 1.5)
	q.amount = n
	q.one_shot = true
	q.explosiveness = 0.95
	q.lifetime = 1.4
	q.spread = 180
	q.gravity = Vector3(0, 1.0, 0)
	q.initial_velocity_min = spd * 0.3
	q.initial_velocity_max = spd
	q.position = p
	add_child(q)
	q.emitting = true
	get_tree().create_timer(2.0).timeout.connect(func(): if is_instance_valid(q): q.queue_free())
