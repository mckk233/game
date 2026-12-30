extends Node3D
# 画面：地形网格、远景、灯光、粒子、镜头。lite=true 时全部跳过（自动测试用）
const C := preload("res://src/c.gd")
const Art := preload("res://src/art.gd")
# 各章配色：地面贴图、地面色、草皮色、砖贴图、砖色、天空上中下、雾、环境光、主光色、主光强、远景色上下、深处色
const TH := [
	{"g": "brick", "gc": "8a6a78", "cap": "c86a4a", "b": "block", "bc": "9a7a80", "sky": ["0b1030", "2c2458", "a0525a"], "fog": "3a2a54", "amb": "6a6aa8", "sun": "a8b4ff", "se": 0.9, "l1": ["2a2352", "4a3462"], "l2": ["1a1838", "33264e"], "deep": "0c0a1c", "win": "ffb860", "stars": 1.0, "moon": "ffeecb"},
	{"g": "earth", "gc": "5a7860", "cap": "7fc060", "b": "rock", "bc": "6a8474", "sky": ["06181e", "10404a", "4a8a7a"], "fog": "1c4a4c", "amb": "4a8a80", "sun": "b0ffe0", "se": 0.85, "l1": ["1a4c50", "2c6a62"], "l2": ["0c2c30", "164644"], "deep": "04100f", "win": "000000", "stars": 0.5, "moon": "d8fff0"},
	{"g": "block", "gc": "8a7458", "cap": "b09468", "b": "block", "bc": "94805e", "sky": ["080604", "1c140c", "3c2a18"], "fog": "2a1e14", "amb": "7a6448", "sun": "ffd8a0", "se": 0.6, "l1": ["2c2116", "463420"], "l2": ["1a130c", "2c2014"], "deep": "070503", "win": "000000", "stars": 0.0, "moon": "00000000", "wall": "6a5638"},
	{"g": "rock", "gc": "5878a0", "cap": "6ac0c8", "b": "block", "bc": "6080a8", "sky": ["040c22", "0c2c56", "2a7a94"], "fog": "123c5c", "amb": "4a7ab0", "sun": "a0d8ff", "se": 0.85, "l1": ["143a60", "1f5a7a"], "l2": ["0a2140", "123858"], "deep": "030a16", "win": "000000", "stars": 0.8, "moon": "c8f0ff"},
	{"g": "rock", "gc": "8a9cc0", "cap": "f0f6ff", "b": "block", "bc": "8c9cc0", "sky": ["080e2c", "20386c", "7a92c4"], "fog": "4a6294", "amb": "7a92c8", "sun": "d8e8ff", "se": 1.0, "l1": ["34508a", "6884b8"], "l2": ["1e3260", "3e588c"], "deep": "0a1024", "win": "000000", "stars": 1.0, "moon": "f0f6ff", "aur": 0.55},
	{"g": "rock", "gc": "7c4c40", "cap": "b05a34", "b": "brick", "bc": "9c5a44", "sky": ["100404", "3a100a", "a83c14"], "fog": "4a180e", "amb": "a05a48", "sun": "ffb080", "se": 0.7, "l1": ["42140c", "7a2a12"], "l2": ["240a08", "461408"], "deep": "120302", "win": "000000", "stars": 0.0, "moon": "00000000", "wall": "6a3426"},
	{"g": "block", "gc": "c8b490", "cap": "f0dca0", "b": "block", "bc": "c4b498", "sky": ["241c4c", "8a5a8c", "ffc890"], "fog": "a07a90", "amb": "a894c0", "sun": "fff0d0", "se": 1.1, "l1": ["b88aa8", "f0c0a8"], "l2": ["7a5a8c", "b888a0"], "deep": "1c1630", "win": "ffe0a0", "stars": 0.8, "moon": "fff4d8"}]
var w
var lite := false
var L
var th: Dictionary
var cam := Camera3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var sky: MeshInstance3D
var layers := []
var lamps := []      # [pos, color, energy]
var pool: Array = []
var pool_t := []
var shk := 0.0
var cpos := Vector2.ZERO
var zoom := 17.5
var par := []        # 粒子 [x,y,z,vx,vy,life,max,size,col,grav]
var mm: MultiMesh
var deb := []
var mmd: MultiMesh
var lines := {}      # 名字 -> MeshInstance3D(ImmediateMesh)
var marks := []      # 临时节点 [node, 剩余时间, 函数]
var amb: CPUParticles3D
var hookmark: Node3D
var usemark: Node3D
var quality := 2
var look := Vector2.ZERO
var fix = null           # 菜单背景用：[镜头偏移, 距离]
var t := 0.0
var nums: Array = []

func start(l) -> void:
	L = l
	th = TH[L.theme]
	if lite: return
	_env()
	_sky()
	_mesh()
	_props()
	add_child(cam)
	cam.fov = 38
	cam.near = 1.0
	cam.far = 160
	cpos = L.spawn + Vector2(3, 2)
	cam.current = true
	for i in 6:
		var o := OmniLight3D.new()
		o.omni_range = 8.5
		o.omni_attenuation = 1.1
		o.light_energy = 0
		o.position = Vector3(-99, 0, 0)
		add_child(o)
		pool.append(o)
		pool_t.append(-1)
	mm = _mmake(true)
	mmd = _mmake(false)
	for n in ["ink", "rope0", "rope1", "rope2", "beam", "traj", "lev"]:
		var i := MeshInstance3D.new()
		i.mesh = ImmediateMesh.new()
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.disable_fog = true
		if not n.begins_with("rope"): mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		i.material_override = mt
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(i)
		lines[n] = i
	hookmark = Node3D.new()
	add_child(hookmark)
	Art.glow(hookmark, Vector3(0, 0, 0.4), 1.5, C.HCOL[1], "ring")
	usemark = Node3D.new()
	add_child(usemark)
	Art.glow(usemark, Vector3(0, 0, 0.6), 0.9, C.GOLD, "ring")
	_ambient()
	set_quality(quality)
func set_quality(q: int) -> void:
	quality = q
	if lite or pool.is_empty(): return
	env.glow_enabled = q >= 1
	get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][q]
	get_viewport().msaa_3d = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED
	amb.amount = [14, 30, 50][q]
func _env() -> void:
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(th.fog)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(th.amb)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(th.fog)
	env.fog_density = 0.011
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	we.environment = env
	add_child(we)
	sun.rotation = Vector3(-0.9, -0.55, 0)
	sun.light_color = Color(th.sun)
	sun.light_energy = th.se
	add_child(sun)
func _sky() -> void:
	sky = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(170, 76)
	sky.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://src/sky.gdshader")
	m.set_shader_parameter("a", Color(th.sky[0]))
	m.set_shader_parameter("b", Color(th.sky[1]))
	m.set_shader_parameter("c", Color(th.sky[2]))
	m.set_shader_parameter("moon", Color(th.moon))
	m.set_shader_parameter("stars", th.stars)
	m.set_shader_parameter("aurora", th.get("aur", 0.0))
	m.render_priority = -10
	sky.material_override = m
	add_child(sky)
	for i in 2:
		var s := MeshInstance3D.new()
		var qq := QuadMesh.new()
		qq.size = Vector2([120, 84][i], [30, 23][i])
		s.mesh = qq
		var mt := ShaderMaterial.new()
		mt.shader = load("res://src/bg.gdshader")
		mt.set_shader_parameter("tex", load("res://assets/bg/t%d%s.png" % [L.theme, ["a", "b"][i]]))
		mt.set_shader_parameter("c_top", Color(th[["l1", "l2"][i]][0]))
		mt.set_shader_parameter("c_bot", Color(th[["l1", "l2"][i]][1]).lerp(Color(th.fog), 0.35))
		mt.set_shader_parameter("win", Color(th.win) if th.win != "000000" else Color(0, 0, 0, 0))
		mt.set_shader_parameter("rep", Vector2([2.0, 1.83][i], 1))
		mt.render_priority = -8 + i
		s.material_override = mt
		add_child(s)
		layers.append(s)

# ---------- 地形 ----------
func _tmat(tex: String, col: Color, scl := 0.25, gl := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/terrain.gdshader")
	m.set_shader_parameter("side_tex", load("res://assets/tex/%s.png" % tex))
	m.set_shader_parameter("side_nm", load("res://assets/tex/%s_n.png" % tex))
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("deep", Color(th.deep))
	m.set_shader_parameter("scl", scl)
	m.set_shader_parameter("glowy", gl)
	return m
func _mesh() -> void:
	var cells: Dictionary = L.cells
	# 顶点到空气的距离，用来做深处渐暗
	var dist := {}
	var front := []
	for c in cells:
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var v: Vector2i = c + o
			if dist.has(v): continue
			for q in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
				if not cells.has(v + q):
					dist[v] = 0
					front.append(v)
					break
	for k in range(1, 6):
		var nx := []
		for v in front:
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var u: Vector2i = v + o
				if dist.has(u): continue
				if cells.has(u) or cells.has(u - Vector2i(1, 1)):
					dist[u] = k
					nx.append(u)
		front = nx
	var AO := [1.0, 0.6, 0.32, 0.16, 0.07, 0.0]
	var ao := func(v: Vector2i) -> Color: return Color(AO[mini(dist.get(v, 5), 5)], 0, 0)
	var mats := {1: _tmat(th.g, Color(th.gc)), 2: _tmat(th.b, Color(th.bc)), 3: _tmat("wood", Color("a87a50")), 4: _tmat("ice", Color("b0d0f0"), 0.2, 0.12)}
	var chunks := {}
	var cap := Color(th.cap)
	for c in cells:
		var mt: int = cells[c]
		if L.theme == 0 and mt == 1: mt = 1
		var key := Vector2i(floori(c.x / 20.0), mt)
		if not chunks.has(key): chunks[key] = Art.Sc.new()
		var s = chunks[key]
		var x0 := float(c.x)
		var y0 := float(c.y)
		var j := func(vx: int, vy: int) -> Vector2: # 轻微抖动，看着不像格子
			if mt == 2: return Vector2(vx, vy)
			var h := sin(vx * 12.99 + vy * 78.2) * 43758.5
			return Vector2(vx + (fposmod(h, 1.0) - 0.5) * 0.12, vy + (0.0 if not cells.has(Vector2i(vx, vy)) or not cells.has(Vector2i(vx - 1, vy)) else (fposmod(h * 7.3, 1.0) - 0.5) * 0.12))
		var p00: Vector2 = j.call(c.x, c.y)
		var p10: Vector2 = j.call(c.x + 1, c.y)
		var p01: Vector2 = j.call(c.x, c.y + 1)
		var p11: Vector2 = j.call(c.x + 1, c.y + 1)
		var a00: Color = ao.call(c)
		var a10: Color = ao.call(c + Vector2i(1, 0))
		var a01: Color = ao.call(c + Vector2i(0, 1))
		var a11: Color = ao.call(c + Vector2i(1, 1))
		_q(s, [Vector3(p00.x, p00.y, 1), Vector3(p01.x, p01.y, 1), Vector3(p11.x, p11.y, 1), Vector3(p10.x, p10.y, 1)], Vector3(0, 0, 1), [a00, a01, a11, a10])
		var one := Color(1, 0, 0)
		if not cells.has(c + Vector2i(0, 1)): _q(s, [Vector3(p01.x, p01.y, 1), Vector3(p01.x, p01.y, -2.6), Vector3(p11.x, p11.y, -2.6), Vector3(p11.x, p11.y, 1)], Vector3.UP, [one, one, one, one])
		if not cells.has(c + Vector2i(-1, 0)): _q(s, [Vector3(p00.x, p00.y, -2.6), Vector3(p01.x, p01.y, -2.6), Vector3(p01.x, p01.y, 1), Vector3(p00.x, p00.y, 1)], Vector3.LEFT, [a00, a01, a01, a00])
		if not cells.has(c + Vector2i(1, 0)): _q(s, [Vector3(p10.x, p10.y, 1), Vector3(p11.x, p11.y, 1), Vector3(p11.x, p11.y, -2.6), Vector3(p10.x, p10.y, -2.6)], Vector3.RIGHT, [a10, a11, a11, a10])
		if not cells.has(c + Vector2i(0, -1)): _q(s, [Vector3(p00.x, p00.y, -2.6), Vector3(p00.x, p00.y, 1), Vector3(p10.x, p10.y, 1), Vector3(p10.x, p10.y, -2.6)], Vector3.DOWN, [a00, a00, a10, a10])
		# 顶边的草、雪、瓦
		if not cells.has(c + Vector2i(0, 1)) and mt == 1:
			var ck := Vector2i(floori(c.x / 20.0), 99)
			if not chunks.has(ck): chunks[ck] = Art.Sc.new()
			var g = chunks[ck]
			if L.theme == 0:
				g.box(Vector3(x0 + 0.5, y0 + 1.0, -0.8), Vector3(1.0, 0.12, 3.84), cap.darkened(0.35), cap.darkened(0.25))
				for q in 2: g.rod(Vector3(x0 + 0.25 + q * 0.5, y0 + 0.98, 1.0), Vector3(x0 + 0.25 + q * 0.5, y0 + 0.98, 1.16), 0.13, 0.13, cap.darkened(0.1 + 0.15 * q), 7)
			else:
				var n := 5
				for q in n:
					var hh := fposmod(sin((x0 * n + q) * 91.7) * 4375.5, 1.0)
					var ln := (0.14 + hh * 0.3) if L.theme in [1, 4, 3] else (0.08 + hh * 0.12)
					var xa := x0 + float(q) / n
					var col := cap.darkened(0.12 + hh * 0.2)
					var i: int = g.v.size()
					var top := lerpf(p01.y, p11.y, (q + 0.5) / n) + 0.05
					for vv in [Vector3(xa - 0.03, top, 1.05), Vector3(xa + 1.0 / n + 0.03, top, 1.05), Vector3(xa + 0.5 / n, top - ln, 1.03)]: g._p(vv, Vector3(0, 0.4, 0.9), col)
					g.ix.append_array([i, i + 1, i + 2])
				_q(g, [Vector3(p01.x, p01.y + 0.05, 1.05), Vector3(p01.x, p01.y + 0.05, -2.6), Vector3(p11.x, p11.y + 0.05, -2.6), Vector3(p11.x, p11.y + 0.05, 1.05)], Vector3.UP, [cap, cap.darkened(0.3), cap.darkened(0.3), cap])
	for sl in L.slopes:
		var key := Vector2i(floori(sl[0] / 20.0), 1)
		if not chunks.has(key): chunks[key] = Art.Sc.new()
		var lo: float = minf(sl[1], sl[3]) - 0.5
		var one := Color(1, 0, 0)
		var n := int(sl[2] - sl[0])
		var ck := Vector2i(floori(sl[0] / 20.0), 99)
		if not chunks.has(ck): chunks[ck] = Art.Sc.new()
		for i in n:
			var xa: float = sl[0] + i
			var ya := lerpf(sl[1], sl[3], float(i) / n)
			var yb := lerpf(sl[1], sl[3], float(i + 1) / n)
			var dn := Color(0.5, 0, 0)
			_q(chunks[key], [Vector3(xa, lo, 1), Vector3(xa, ya, 1), Vector3(xa + 1, yb, 1), Vector3(xa + 1, lo, 1)], Vector3(0, 0, 1), [dn, one, one, dn])
			_q(chunks[ck], [Vector3(xa, ya + 0.03, 1.05), Vector3(xa, ya + 0.03, -2.6), Vector3(xa + 1, yb + 0.03, -2.6), Vector3(xa + 1, yb + 0.03, 1.05)], Vector3.UP, [cap, cap.darkened(0.3), cap.darkened(0.3), cap])
			_q(chunks[ck], [Vector3(xa, ya - 0.18, 1.04), Vector3(xa, ya + 0.03, 1.05), Vector3(xa + 1, yb + 0.03, 1.05), Vector3(xa + 1, yb - 0.18, 1.04)], Vector3(0, 0, 1), [cap, cap, cap, cap])
	for k in chunks:
		var i := MeshInstance3D.new()
		i.mesh = chunks[k].done()
		i.material_override = mats[k.y] if k.y != 99 else Art.toon()
		add_child(i)
func _q(s, p: Array, n: Vector3, c: Array) -> void:
	var i: int = s.v.size()
	for k in 4:
		s.v.append(p[k])
		s.n.append(n)
		s.c.append(c[k])
	s.ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

# ---------- 布景 ----------
func _props() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77 + w.idx * 13
	var s = Art.Sc.new()
	var start_x := 0
	var x := -4.0
	var width: float = L.x + 4
	while x < width:
		var xi := clampi(int(x), 0, L.x - 1)
		var top := -999
		for y in range(int(L.prof[xi]) + 3, int(L.prof[xi]) - 6, -1):
			if L.cells.has(Vector2i(int(floor(x)), y)): top = y + 1; break
		if top > -900 and L.cells.has(Vector2i(int(floor(x + 0.5)), top - 1)) and not L.cells.has(Vector2i(int(floor(x)), top + 1)):
			_prop(s, r, Vector3(x, top, -1.75 - r.randf() * 0.5))
			if r.randf() < 0.5: _tuft(s, r, Vector3(x + r.randf_range(-0.5, 0.5), top, 0.82))
		_mid(s, r, x, float(L.prof[xi]))
		x += r.randf_range(1.6, 3.4)
		if x - start_x > 22:
			Art.inst(self, s.done())
			s = Art.Sc.new()
			start_x = int(x)
	Art.inst(self, s.done())
	if th.has("wall"): _wall(r)
func _wall(r) -> void: # 室内背墙和柱子
	var m := _tmat(th.b, Color(th.wall), 0.22)
	var i := 0
	while i < L.x:
		var lo := 999
		var hi := -999
		for q in 24:
			if i + q < L.x:
				lo = mini(lo, L.prof[i + q])
				hi = maxi(hi, L.prof[i + q])
		var s = Art.Sc.new()
		var a := Color(0.62, 0, 0)
		var b := Color(0.22, 0, 0)
		for y in range(lo - 9, hi + 17, 3):
			for q in range(0, 24, 3): _q(s, [Vector3(i + q, y, -3.6), Vector3(i + q, y + 3, -3.6), Vector3(i + q + 3, y + 3, -3.6), Vector3(i + q + 3, y, -3.6)], Vector3(0, 0, 1), [a, a if y < hi + 9 else b, a if y < hi + 9 else b, a])
		var im := MeshInstance3D.new()
		im.mesh = s.done()
		im.material_override = m
		add_child(im)
		var p = Art.Sc.new()
		var c := Color(th.bc)
		for q in [3, 11, 19]:
			p.box(Vector3(i + q, (lo + hi) / 2.0 + 3, -3.2), Vector3(1.1, hi - lo + 26, 0.9), c.darkened(0.35))
			p.box(Vector3(i + q, hi + 7.5, -3.1), Vector3(1.7, 0.6, 1.2), c.darkened(0.2))
			if r.randf() < 0.6:
				p.lathe(Vector3(i + q, L.prof[mini(i + q, L.x - 1)] + 3.2, -2.5), [Vector2(0.08, 0), Vector2(0.3, 0.2)], C.GOLD.darkened(0.4), 8)
				flame(Vector3(i + q, L.prof[mini(i + q, L.x - 1)] + 3.4, -2.5), 0.9)
				lamp(Vector3(i + q, L.prof[mini(i + q, L.x - 1)] + 3.7, -1.2), Color("ffa860"), 0.7)
		p.box(Vector3(i + 12, hi + 8.2, -3.2), Vector3(24, 0.7, 0.8), c.darkened(0.3))
		Art.inst(self, p.done())
		i += 24
func _tuft(s, r, p: Vector3) -> void:
	var c := Color(th.cap)
	if L.theme in [1, 3, 4]:
		for i in 4: s.at(p + Vector3(r.randf_range(-0.25, 0.25), 0, 0), Vector3(0, 0, r.randf_range(-0.5, 0.5))).rod(Vector3.ZERO, Vector3(0, r.randf_range(0.2, 0.42), 0), 0.045, 0.0, c.darkened(r.randf() * 0.3), 4, false)
	elif L.theme in [2, 5]: s.at(p, Vector3(r.randf(), r.randf() * 3, 0)).box(Vector3.ZERO, Vector3.ONE * r.randf_range(0.12, 0.26), Color(th.gc).darkened(0.2))
	s.at(Vector3.ZERO)
func _prop(s, r, p: Vector3) -> void:
	var k: int = r.randi() % 7
	s.at(p, Vector3(0, r.randf_range(-0.3, 0.3), 0))
	match L.theme:
		0:
			match k:
				0, 1: _lantern_post(s, p)
				2:
					for i in 2: s.lathe(Vector3(i * 0.75, 0, 0.1 * i), [Vector2(0, 0), Vector2(0.28, 0), Vector2(0.38, 0.35), Vector2(0.32, 0.75), Vector2(0.22, 0.85), Vector2(0.2, 0.8), Vector2(0, 0.78)], Color("6a4a3a") if i else Color("7a5a48"), 10)
				3:
					s.box(Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.8), Color("7a5238"))
					s.box(Vector3(0.2, 0.95, 0), Vector3(0.6, 0.5, 0.6), Color("8a6244"))
				4:
					for q in [-1, 1]: s.rod(Vector3(q * 1.2, 0, 0), Vector3(q * 1.2, 2.5, 0), 0.07, 0.07, Color("5a3a2a"), 6)
					s.poly([Vector2(-1.6, 2.4), Vector2(1.6, 2.4), Vector2(1.35, 2.95), Vector2(-1.35, 2.95)], -0.6, 0.6, Color("a83a34"))
					s.box(Vector3(0, 0.9, 0), Vector3(2.2, 0.1, 0.9), Color("7a5238"))
				5: for q in 4: s.box(Vector3(q * 0.7 - 1, 0.55, 0), Vector3(0.09, 1.1, 0.09), Color("5a3a2a")); s.box(Vector3(0, 0.85, 0), Vector3(2.6, 0.08, 0.07), Color("6a4632")); s.box(Vector3(0, 0.45, 0), Vector3(2.6, 0.08, 0.07), Color("6a4632"))
				_: pass
		1:
			if k < 4: _bamboo(s, r, r.randf_range(7, 13))
			elif k == 4: _rocks(s, r, Color("5a7a6c"))
			else:
				for i in 7: s.at(p + Vector3(0, 0.1, 0), Vector3(0, i * 0.9, 0.7 + 0.1 * (i % 2))).ball(Vector3(0, 0.5, 0), Vector3(0.12, 0.5, 0.03), Color("4a9a58").darkened(r.randf() * 0.3), 6, 4)
		2:
			match k:
				0, 1: # 石俑
					s.lathe(Vector3.ZERO, [Vector2(0.4, 0), Vector2(0.36, 0.6), Vector2(0.3, 1.1), Vector2(0.38, 1.5), Vector2(0.15, 1.75), Vector2(0, 1.76)], Color("8a7458"), 10, 0.8)
					s.ball(Vector3(0, 1.98, 0), Vector3(0.21, 0.25, 0.21), Color("94805e"), 9, 6)
					s.ball(Vector3(0.05, 2.25, 0), Vector3(0.1, 0.1, 0.1), Color("7a6448"), 6, 4)
				2: s.lathe(Vector3.ZERO, [Vector2(0.2, 0), Vector2(0.45, 0.4), Vector2(0.4, 0.8), Vector2(0.2, 1.0), Vector2(0.28, 1.15), Vector2(0, 1.12)], Color("6a8a7a"), 11)
				3: _rocks(s, r, Color("7a6448"))
				_: pass
		3:
			match k:
				0, 1:
					for i in 5:
						var h: float = r.randf_range(0.8, 2.0)
						s.at(p + Vector3(r.randf_range(-0.6, 0.6), 0, r.randf_range(-0.3, 0.3)), Vector3(0, 0, r.randf_range(-0.15, 0.15))).rod(Vector3.ZERO, Vector3(0, h, 0), 0.03, 0.02, Color("4a8a7a"), 5)
						s.ball(Vector3(0, h, 0), Vector3(0.09, 0.2, 0.09), Color("c86a90") if i % 2 else Color("7a5a48"), 6, 5)
				2, 3: # 发光水晶
					for i in 4: s.at(p, Vector3(0.2 * i, i, (i - 1.5) * 0.35)).rod(Vector3.ZERO, Vector3(0, r.randf_range(0.6, 1.5), 0), 0.16, 0.0, Color(0.35, 0.8, 1.0, 0.55), 5)
					lamp(p + Vector3(0, 1, 1.0), Color("60b8ff"), 0.55)
				4: _rocks(s, r, Color("4a6a90"))
				_: pass
		4:
			if k < 3: _pine(s, r.randf_range(3.0, 6.5))
			elif k == 3:
				_rocks(s, r, Color("7a8ab0"))
				s.ball(Vector3(0, 0.55, 0), Vector3(0.6, 0.2, 0.5), Color("f4f8ff"), 9, 5)
			elif k == 4: s.ball(Vector3.ZERO, Vector3(1.3, 0.45, 0.6), Color("e8f0ff"), 11, 5)
			elif k == 5: _lantern_post(s, p)
		5:
			match k:
				0: # 小窑
					s.lathe(Vector3.ZERO, [Vector2(1.1, 0), Vector2(1.15, 0.6), Vector2(0.85, 1.4), Vector2(0.35, 1.9), Vector2(0.35, 2.4)], Color("8a4c3a"), 12, 0.8)
					s.ball(Vector3(0, 0.5, 0.8), Vector3(0.4, 0.45, 0.2), Color(1.0, 0.45, 0.12, 0.1), 9, 6)
					lamp(p + Vector3(0, 0.8, 1.6), Color("ff7a30"), 0.9)
				1, 2:
					for i in 3: s.lathe(Vector3(i * 0.55 - 0.5, 0, 0.15 * (i % 2)), [Vector2(0.12, 0), Vector2(0.25, 0.2), Vector2(0.2, 0.45), Vector2(0.1, 0.55), Vector2(0.14, 0.65)], [Color("b8583a"), Color("5a8a90"), Color("c89a5a")][(i + k) % 3], 9)
				3: _rocks(s, r, Color("6a3a30"))
				4: for i in 4: s.box(Vector3(0, 0.12 + i * 0.24, 0), Vector3(1.5 - 0.3 * (i % 2), 0.22, 0.7), Color("a85a40").darkened(0.1 * (i % 2)))
				_: pass
		6:
			match k:
				0, 1:
					s.lathe(Vector3.ZERO, [Vector2(0.55, 0), Vector2(0.55, 0.3), Vector2(0.35, 0.4), Vector2(0.32, 4.6), Vector2(0.5, 4.8), Vector2(0.5, 5.0)], [Color("d8c8a8"), Color("d8c8a8"), Color("e8dcc4"), Color("e8dcc4"), C.GOLD, C.GOLD], 12)
				2, 3: _lantern_post(s, p)
				4:
					for i in 5: s.at(p + Vector3(i * 0.3 - 0.6, 0.0, 0)).ball(Vector3(0, 0.2 + 0.1 * (i % 2), 0), Vector3(0.5, 0.3, 0.35), Color(1, 0.95, 0.95, 0.85), 9, 5)
				_: pass
	s.at(Vector3.ZERO)
func _lantern_post(s, p: Vector3) -> void:
	s.rod(Vector3.ZERO, Vector3(0, 2.9, 0), 0.08, 0.06, Color("5a3a2a"), 7)
	s.rod(Vector3(-0.05, 2.75, 0), Vector3(0.75, 2.85, 0.1), 0.045, 0.04, Color("5a3a2a"), 6)
	s.lathe(Vector3(0.65, 2.0, 0.1), [Vector2(0.1, 0), Vector2(0.27, 0.12), Vector2(0.32, 0.33), Vector2(0.27, 0.55), Vector2(0.1, 0.66)], [Color("8a2a1c"), Color(1, 0.4, 0.16, 0.25), Color(1, 0.55, 0.24, 0.12), Color(1, 0.4, 0.16, 0.25), Color("8a2a1c")], 11)
	for i in 3: s.rod(Vector3(0.6 + i * 0.05, 2.0, 0.1), Vector3(0.6 + i * 0.05, 1.75, 0.1), 0.012, 0.012, C.GOLD, 3)
	halo(p + Vector3(0.65, 2.3, 0.3), 2.6, Color(1, 0.55, 0.25, 0.35))
	lamp(p + Vector3(0.65, 2.3, 1.2), Color("ff9850"), 1.0)
func _bamboo(s, r, h: float) -> void:
	var c := Color("6aa05a").lerp(Color("3a7a5a"), r.randf())
	var lean: float = r.randf_range(-0.12, 0.12)
	var y := 0.0
	var px := 0.0
	while y < h:
		var nx := px + lean * 0.9
		s.rod(Vector3(px, y, 0), Vector3(nx, y + 0.88, 0), 0.1, 0.095, c, 7, false)
		s.rod(Vector3(nx, y + 0.86, 0), Vector3(nx, y + 0.93, 0), 0.115, 0.115, c.lightened(0.25), 7, false)
		if y > 2.6 and r.randf() < 0.75:
			for i in 4:
				var a: float = r.randf_range(-0.6, 0.5)
				var d := 1.0 if r.randf() < 0.5 else -1.0
				s.poly([Vector2(nx, y + 0.9), Vector2(nx + d * 0.45, y + 0.98 + a * 0.4), Vector2(nx + d * 0.95, y + 0.8 + a), Vector2(nx + d * 0.42, y + 0.84 + a * 0.4)], 0.1 * i, 0.1 * i + 0.015, c.lightened(0.05 + 0.06 * i))
		px = nx
		y += 0.9
func _pine(s, h: float) -> void:
	s.rod(Vector3.ZERO, Vector3(0, h * 0.5, 0), 0.14, 0.1, Color("4a3a3a"), 6)
	for i in 5:
		var y := h * (0.18 + i * 0.155)
		var rr := h * 0.24 * (1.0 - i * 0.17)
		s.lathe(Vector3(0, y, 0), [Vector2(rr, 0), Vector2(rr * 0.55, h * 0.11), Vector2(0, h * 0.25)], [Color("2f5a60"), Color("c8dcf0"), Color("f4f8ff")], 9)
func _rocks(s, r, c: Color) -> void:
	for i in 3:
		var q: float = r.randf_range(0.25, 0.6)
		s.ball(Vector3(i * 0.55 - 0.5, q * 0.4, r.randf_range(-0.2, 0.2)), Vector3(q, q * 0.8, q), c.darkened(0.1 * i), 6, 4)
func _mid(s, r, x: float, g: float) -> void: # 中景，z -5 到 -12
	var z: float = r.randf_range(-11, -5.5)
	s.at(Vector3(x, g - 3, z))
	match L.theme:
		0:
			if r.randf() < 0.42:
				var ww: float = r.randf_range(2.4, 4.2)
				var hh: float = r.randf_range(4.0, 8.0)
				var c := Color("3a2c4a").lerp(Color("4a3448"), r.randf())
				s.box(Vector3(0, hh / 2, 0), Vector3(ww, hh, 2.0), c)
				s.poly([Vector2(-ww * 0.68, hh), Vector2(-ww * 0.6, hh + 0.12), Vector2(-ww * 0.35, hh + 1.1), Vector2(ww * 0.35, hh + 1.1), Vector2(ww * 0.6, hh + 0.12), Vector2(ww * 0.68, hh)], -1.6, 1.6, Color("2c2438"))
				for i in int(ww): for j in int(hh / 2) - 1:
					if r.randf() < 0.62: s.box(Vector3(-ww / 2 + 0.6 + i, 3.2 + j * 1.5, 1.02), Vector3(0.5, 0.7, 0.04), Color(1.0, 0.68, 0.32, 0.55))
			if r.randf() < 0.3: # 灯笼串
				for i in 7:
					var q := Vector3(i * 0.9 - 3, 9.4 - 0.5 * sin(i / 6.0 * PI), 1)
					s.lathe(q, [Vector2(0.06, 0), Vector2(0.2, 0.1), Vector2(0.2, 0.32), Vector2(0.06, 0.42)], Color(1, 0.38, 0.18, 0.3), 7)
		1: if r.randf() < 0.95: _bamboo(s, r, r.randf_range(12, 17))
		3:
			if r.randf() < 0.4:
				var h: float = r.randf_range(3, 8)
				s.lathe(Vector3.ZERO, [Vector2(1.4, 0), Vector2(0.8, h * 0.5), Vector2(0.5, h * 0.8), Vector2(0, h)], Color("22446a"), 7)
				if r.randf() < 0.5: s.ball(Vector3(0.6, h * 0.45, 0.8), Vector3(0.2, 0.3, 0.2), Color(0.4, 0.85, 1.0, 0.3), 6, 4)
		4: if r.randf() < 0.6: _pine(s, r.randf_range(6, 11))
		6: if r.randf() < 0.4: s.ball(Vector3(0, r.randf_range(0, 7), 0), Vector3(r.randf_range(1.5, 3.4), 0.7, 1.0), Color(1.0, 0.88, 0.9, 0.9), 10, 5)
	s.at(Vector3.ZERO)
func _ambient() -> void:
	amb = CPUParticles3D.new()
	amb.lifetime = 7.0
	amb.preprocess = 7.0
	amb.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	amb.emission_box_extents = Vector3(17, 9, 3.5)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.14
	amb.mesh = q
	amb.direction = Vector3(-1, -0.2, 0)
	amb.gravity = Vector3.ZERO
	amb.spread = 40
	var col := Color(1, 0.7, 0.35, 0.8)
	amb.initial_velocity_min = 0.2
	amb.initial_velocity_max = 0.8
	amb.scale_amount_min = 0.5
	amb.scale_amount_max = 1.3
	match L.theme:
		1: col = Color(0.7, 1.0, 0.4, 0.9)
		2: col = Color(1, 0.85, 0.6, 0.35)
		3: col = Color(0.5, 0.85, 1.0, 0.7)
		4:
			col = Color(1, 1, 1, 0.8)
			amb.direction = Vector3(-0.6, -1, 0)
			amb.initial_velocity_min = 1.2
			amb.initial_velocity_max = 2.6
		5:
			col = Color(1, 0.5, 0.15, 1.0)
			amb.direction = Vector3(0.2, 1, 0)
			amb.initial_velocity_max = 1.8
		6: col = Color(1, 0.9, 0.7, 0.7)
	amb.material_override = Art.add_mat(col, "glow")
	amb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(amb)

# ---------- 给物件用的小部件 ----------
func _stub(p := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	return n
func halo(p: Vector3, size: float, c: Color) -> Node3D:
	if lite: return _stub(p)
	return Art.glow(self, p, size, c)
func lamp(p: Vector3, c: Color, e: float) -> void:
	if not lite: lamps.append([p, c, e])
func flame(p: Vector3, size: float) -> Node3D:
	if lite: return _stub(p)
	var n := _stub(p)
	var i := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.9, size * 1.35)
	q.center_offset = Vector3(0, size * 0.42, 0)
	i.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://src/flame.gdshader")
	m.set_shader_parameter("seed", fposmod(p.x * 3.7 + p.y, 20.0))
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(i)
	Art.glow(n, Vector3(0, size * 0.3, 0.05), size * 3.0, Color(1, 0.5, 0.2, 0.3))
	return n
func liquid(k: String, x: float, y: float, W: float, H: float) -> Node3D:
	var n := _stub(Vector3(x, y, 0))
	if lite: return n
	var m := ShaderMaterial.new()
	m.shader = load("res://src/liquid.gdshader")
	var cc: Array = {"water": [Color("7fd8ff"), Color("1a4a80"), 0.0, 0.42], "ink": [Color("6a5aa8"), Color("0a0814"), 0.0, 0.9], "lava": [Color("ffb040"), Color("b02008"), 0.7, 1.0]}[k]
	m.set_shader_parameter("c1", cc[0])
	m.set_shader_parameter("c2", cc[1])
	m.set_shader_parameter("glow", cc[2])
	m.set_shader_parameter("alpha", cc[3])
	for z in [0.95, -1.2]:
		var i := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_Z
		pm.size = Vector2(W, H + 0.3)
		pm.subdivide_width = int(W * 2)
		i.mesh = pm
		i.position = Vector3(0, (H - 0.3) / 2, z)
		i.material_override = m
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(i)
	var s = Art.Sc.new()
	s.quad(Vector3(-W / 2, H, 0.95), Vector3(-W / 2, H, -2.6), Vector3(W / 2, H, -2.6), Vector3(W / 2, H, 0.95), Color(cc[0], 1.0))
	var tp := Art.inst(n, s.done(), Vector3.ZERO, Art.mix_mat(Color((cc[0] as Color).darkened(0.25), minf(1.0, cc[3] + 0.1))))
	tp.position.y = -0.02
	if k == "lava":
		for q in int(W / 5) + 1: lamp(Vector3(x - W / 2 + 2.5 + q * 5, y + H + 0.6, 0.8), Color("ff6a28"), 1.0)
	return n
func windfx(r: Rect2, d: Vector2) -> Node3D:
	var n := _stub(Vector3(r.get_center().x, r.get_center().y, 0))
	if lite: return n
	var p := CPUParticles3D.new()
	p.amount = 16
	p.lifetime = (r.size.y if d.y != 0 else r.size.x) / 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(r.size.x / 2 if d.y != 0 else 0.2, 0.2 if d.y != 0 else r.size.y / 2, 0.8)
	p.position = Vector3(-d.x * r.size.x / 2, -d.y * r.size.y / 2, 0)
	p.direction = Vector3(d.x, d.y, 0)
	p.spread = 3
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 7
	p.initial_velocity_max = 9
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 1.6) if d.y != 0 else Vector2(1.6, 0.07)
	p.mesh = q
	p.material_override = Art.mix_mat(Color(0.85, 0.95, 1.0, 0.28), "glow")
	n.add_child(p)
	return n
func shadow_wall() -> Node3D:
	var n := _stub()
	if lite: return n
	var s = Art.Sc.new()
	for i in 26:
		var y := -6 + i * 0.85
		s.ball(Vector3(-1.4 + 0.9 * sin(i * 2.1), y, 0.4 * cos(i * 1.3)), Vector3(1.5, 0.9, 0.9), Color("1a1030"), 8, 5)
		s.rod(Vector3(-0.8, y, 0), Vector3(0.7 + 0.5 * sin(i * 3.7), y + 0.4 * cos(i), 0.3), 0.3, 0.0, Color("2a1a4a"), 5)
		if i % 4 == 0: s.ball(Vector3(-0.3 + 0.3 * sin(i), y, 0.9), Vector3(0.13, 0.07, 0.05), Color(1, 0.3, 0.3, 0.03), 6, 4)
	s.box(Vector3(-12, 4, 0), Vector3(21, 24, 1.2), Color("0e0818"))
	Art.inst(n, s.done())
	return n

# ---------- 粒子和特效 ----------
func _mmake(add_: bool) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	var q: Mesh
	if add_:
		q = QuadMesh.new()
		q.size = Vector2.ONE
	else:
		q = BoxMesh.new()
		q.size = Vector3.ONE
	m.mesh = q
	m.instance_count = 260 if add_ else 90
	m.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = m
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.vertex_color_is_srgb = true
	if add_:
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.albedo_texture = load("res://assets/fx/glow.png")
		mt.disable_fog = true
	i.material_override = mt
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-50, -200, -50), Vector3(600, 600, 100))
	add_child(i)
	return m
func part(p: Vector2, v: Vector2, life: float, size: float, c: Color, grav := 0.0, z := 0.5) -> void:
	if lite or par.size() >= 255: return
	par.append([p.x, p.y, z, v.x, v.y, life, life, size, c, grav])
func burst(p: Vector2, c: Color, n: int) -> void:
	if lite: return
	for i in n:
		var a := randf() * TAU
		var s := randf_range(1.0, 5.0)
		part(p, Vector2(cos(a), sin(a)) * s, randf_range(0.3, 0.75), randf_range(0.15, 0.42), c, 4.0, randf_range(0, 0.9))
func spark(p: Vector2, n: int, c: Color) -> void:
	for i in n: part(p, Vector2(randf_range(-1, 1), randf_range(1, 3)), 0.5, 0.18, c, 5.0)
func dust(p: Vector2, n: int) -> void:
	for i in n: part(p + Vector2(randf_range(-0.4, 0.4), 0.1), Vector2(randf_range(-2, 2), randf_range(0.2, 1.2)), randf_range(0.3, 0.6), randf_range(0.4, 0.9), Color(0.55, 0.5, 0.5, 0.35), 0.0)
func debris(p: Vector2, c: Color, n: int) -> void:
	if lite: return
	for i in n:
		if deb.size() >= 88: return
		deb.append([p.x + randf_range(-0.4, 0.4), p.y, randf_range(-0.5, 0.9), randf_range(-4, 4), randf_range(1, 6), 1.1, 1.1, randf_range(0.1, 0.28), c, 18.0])
func ringfx(p: Vector2, c: Color) -> void:
	if lite: return
	var g := Art.glow(self, C.v3(p, 0.6), 1.0, Color(c, 0.9), "ring")
	marks.append([g, 0.45, func(n, k): n.scale = Vector3.ONE * (1 + (1 - k) * 3.2); n.transparency = 1 - k, 0.45])
func boom(p: Vector2, r: float) -> void:
	if lite: return
	burst(p, Color("ffb050"), 34)
	for i in 10: part(p, Vector2(randf_range(-3, 3), randf_range(-1, 4)), 0.9, randf_range(1.0, 2.0), Color(0.4, 0.3, 0.3, 0.4), -1.0)
	var g := Art.glow(self, C.v3(p, 0.7), r * 2.6, Color(1, 0.75, 0.4, 1))
	marks.append([g, 0.3, func(n, k): n.scale = Vector3.ONE * (1.4 - k * 0.7); n.transparency = 1 - k, 0.3])
	ringfx(p, Color("ffc070"))
func warn(p: Vector2, d: float) -> void:
	if lite: return
	var g := Art.glow(self, Vector3(p.x, p.y + 0.15, 0.9), 2.0, Color(1, 0.25, 0.15, 0.9))
	g.scale.y = 0.35
	marks.append([g, d, func(n, k): n.transparency = 0.5 + 0.5 * sin(k * 30), d])
func pillar(p: Vector2) -> void:
	if lite: return
	for i in 4:
		var f := flame(Vector3(p.x, p.y + i * 1.0, 0.1 * i), 2.4)
		marks.append([f, 0.55, func(n, k): n.scale = Vector3(1, 0.4 + minf(1, (1 - k) * 5), 1), 0.55])
	burst(p + Vector2(0, 1), Color("ff9040"), 16)
func splash(p: Vector2) -> void:
	if lite: return
	for i in 22: part(p + Vector2(randf_range(-0.7, 0.7), 0.1), Vector2(randf_range(-3, 3), randf_range(3, 9)), 0.8, 0.3, Color("8ab8ff"), 16.0)
func alert(p: Vector2) -> void:
	if lite: return
	var g := Art.glow(self, C.v3(p, 0.8), 1.3, Color(1, 0.3, 0.2, 1), "star")
	marks.append([g, 0.5, func(n, k): n.scale = Vector3.ONE * (0.6 + 0.8 * sin(k * PI)), 0.5])
func num(p: Vector2, n: int) -> void:
	if lite or w.m == null: return
	w.m.dmg_num(p, n)
func shake(a: float) -> void: shk = maxf(shk, a)
func shot(k: String, fire: bool, by: int) -> Node3D:
	if lite: return _stub()
	var n := _stub(Vector3(0, -99, 0))
	match k:
		"arrow", "farrow", "bolt":
			Art.inst(n, Art.mesh("sh_arrow%s" % (k == "bolt"), func(s):
				s.rod(Vector3(-0.75, 0, 0), Vector3(0.05, 0, 0), 0.03, 0.03, Color("d8c8a0") if k != "bolt" else Color("a85040"), 5)
				s.rod(Vector3(0.05, 0, 0), Vector3(0.24, 0, 0), 0.075, 0.0, Color("e8f0ff") if k != "bolt" else Color(1, 0.5, 0.3, 0.3), 5)
				for a in 3: s.at(Vector3(-0.68, 0, 0), Vector3(a * TAU / 3, 0, 0)).box(Vector3(0, 0.07, 0), Vector3(0.2, 0.12, 0.015), Color("ff6f7d") if k == "arrow" else Color("5a4a7a"))))
			if by >= 0: Art.glow(n, Vector3(-0.1, 0, 0.1), 0.7, Color(1, 0.6, 0.6, 0.3))
		"orb": Art.glow(n, Vector3(0, 0, 0.2), 1.3, Color(0.6, 1.0, 0.5, 0.9)); Art.inst(n, Art.mesh("orb", func(s): s.ball(Vector3.ZERO, Vector3.ONE * 0.17, Color(0.7, 1.0, 0.6, 0.05), 8, 6)))
		"fire": n.add_child(_detach(flame(Vector3.ZERO, 1.0)))
		"rock": Art.inst(n, Art.mesh("rockp", func(s): s.ball(Vector3.ZERO, Vector3(0.42, 0.38, 0.4), Color("8a94b0"), 7, 5)))
		"icicle": Art.inst(n, Art.mesh("icic", func(s): s.rod(Vector3(-0.7, 0, 0), Vector3(0.5, 0, 0), 0.24, 0.0, Color(0.75, 0.92, 1.0, 0.75), 6)))
		"wave":
			Art.inst(n, Art.mesh("wavep", func(s): for i in 5: s.rod(Vector3((i - 2) * 0.16, -0.1, 0.1 * (i % 2)), Vector3((i - 2) * 0.2, 0.55 + 0.35 * (i % 2), 0), 0.12, 0.0, Color(1.0, 0.7, 0.4, 0.5), 5)))
			Art.glow(n, Vector3(0, 0.3, 0.3), 1.6, Color(1, 0.6, 0.3, 0.5))
	if fire: ignite({"vis": n})
	return n
func _detach(n: Node) -> Node:
	n.get_parent().remove_child(n)
	return n
func ignite(q: Dictionary) -> void:
	if lite: return
	var f := _detach(flame(Vector3.ZERO, 0.7)) as Node3D
	f.top_level = false
	q.vis.add_child(f)
func move_shot(q: Dictionary) -> void:
	if lite: return
	var n: Node3D = q.vis
	n.position = C.v3(q.p, 0.1)
	if q.k in ["arrow", "farrow", "bolt", "icicle"]:
		n.rotation.z = (q.v as Vector2).angle()
		if q.fire:
			part(q.p, Vector2.ZERO, 0.3, 0.4, Color(1, 0.5, 0.2, 0.7), -2.0)
			for c in n.get_children(): if c.get_child_count() > 0: c.rotation.z = -n.rotation.z
	elif q.k == "rock": n.rotation.z += 0.12
func end_shot(q: Dictionary, p: Vector2) -> void:
	var n: Node3D = q.vis
	if lite or not q.k in ["arrow", "farrow", "bolt"]:
		if not lite: burst(p, Color("ffd0a0"), 6)
		n.queue_free()
		return
	n.position = C.v3(p - (q.v as Vector2).normalized() * 0.1, 0.1)
	marks.append([n, 1.2, func(_n, _k): pass, 1.2])
	spark(p, 3, Color("ffe0b0"))

# ---------- 每帧 ----------
func world_at(s: Vector2) -> Vector2: # 屏幕点 -> 玩法平面
	var o := cam.project_ray_origin(s)
	var d := cam.project_ray_normal(s)
	if absf(d.z) < 0.001: return Vector2.ZERO
	var k := -o.z / d.z
	return Vector2(o.x + d.x * k, o.y + d.y * k)
func screen_at(p: Vector2) -> Vector2: return cam.unproject_position(C.v3(p)) if cam.position.z > 1.0 else Vector2(-999, -999)
func _process(dt: float) -> void:
	if lite or L == null or w.me == null: return
	t += dt
	var h = w.me
	var tp: Vector2 = h.pos()
	var lead := Vector2(h.face * 1.6 + h.v.x * 0.16, 1.9 + clampf(h.v.y * 0.06, -1.6, 0.6))
	var z := 17.5
	for e in w.ents.values():
		if e.t == "arena" and e.st == 1:
			var cx := (float(e.d.x0) + float(e.d.x1)) / 2.0
			lead.x = lerpf(0, cx - tp.x, 0.45)
			z = 20.5
			if e.d.get("boss", "") == "kite": # 它在天上飞，镜头抬高拉远
				z = 24.0
				lead.y += 1.6
	if fix != null:
		lead = fix[0] - Vector2(2.0, 0) + Vector2(sin(t * 0.12) * 0.5, 0)
		z = fix[1]
	look = look.lerp(lead, C.damp(2.6, dt))
	zoom = lerpf(zoom, z, C.damp(1.5, dt))
	var want := tp + look
	if cpos.distance_to(want) > 22: cpos = want
	cpos = cpos.lerp(want, C.damp(7, dt))
	shk = move_toward(shk, 0, dt * 1.6)
	var sh := Vector2(sin(t * 61), cos(t * 53)) * shk * 0.35
	cam.position = Vector3(cpos.x + sh.x, cpos.y + 1.1 + sh.y, zoom)
	cam.rotation = Vector3(-0.062, 0, 0)
	var vs := get_viewport().get_visible_rect().size
	var asp := vs.x / vs.y
	sky.position = Vector3(cpos.x, cpos.y - 2, -90)
	var sw := 76.0 * maxf(asp, 1.7) * 1.08
	(sky.mesh as QuadMesh).size = Vector2(sw, 80)
	(sky.material_override as ShaderMaterial).set_shader_parameter("asp", sw / 80.0)
	for i in 2:
		var l: MeshInstance3D = layers[i]
		var zz: float = [-62.0, -30.0][i]
		l.position = Vector3(cpos.x, lerpf(cpos.y, 0.0, [0.12, 0.3][i]) + [2.2, 0.4][i], zz)
		(l.material_override as ShaderMaterial).set_shader_parameter("off", Vector2(cpos.x * [0.0016, 0.0062][i], 0))
	amb.position = Vector3(cpos.x, cpos.y, 0)
	_lamps(dt)
	_parts(dt)
	_draw_lines()
	for i in range(marks.size() - 1, -1, -1):
		var m: Array = marks[i]
		m[1] -= dt
		if m[1] <= 0 or not is_instance_valid(m[0]):
			if is_instance_valid(m[0]): m[0].queue_free()
			marks.remove_at(i)
		else: m[2].call(m[0], m[1] / m[3])
	hookmark.visible = h.hero == 1 and not h.dead and not h.hook_c.is_empty()
	if hookmark.visible:
		hookmark.position = C.v3(h.hook_c.p, 0.2)
		hookmark.scale = Vector3.ONE * (0.75 + 0.12 * sin(t * 7))
	usemark.visible = h.use_e != null and not h.dead
	if usemark.visible:
		usemark.position = C.v3(h.use_e.pos + Vector2(0, 0.8 if h.use_e.t == "lever" else 0.0), 0.3)
		usemark.scale = Vector3.ONE * (1.4 + 0.2 * sin(t * 6))
func _lamps(dt: float) -> void: # 只点亮离镜头最近的几盏灯
	var n: int = [2, 4, 6][quality]
	if int(t * 60) % 12 == 0:
		var idxs := []
		for i in lamps.size():
			var d: float = Vector2(lamps[i][0].x - cpos.x, lamps[i][0].y - cpos.y).length()
			if d < 17: idxs.append([d, i])
		idxs.sort()
		var want := {}
		for q in idxs.slice(0, n): want[q[1]] = 1
		for i in 6:
			if pool_t[i] >= 0 and not want.has(pool_t[i]): pool_t[i] = -2
			elif pool_t[i] >= 0: want.erase(pool_t[i])
		for q in want:
			for i in 6:
				if pool_t[i] < 0 and pool[i].light_energy < 0.03 and i < n:
					pool_t[i] = q
					pool[i].position = lamps[q][0]
					pool[i].light_color = lamps[q][1]
					break
	for i in 6:
		var e := 0.0
		if pool_t[i] >= 0: e = lamps[pool_t[i]][2] * 3.4 * (1.0 + 0.07 * sin(t * 9 + i * 2) + 0.04 * sin(t * 23 + i))
		pool[i].light_energy = move_toward(pool[i].light_energy, e, dt * 14)
		pool[i].visible = pool[i].light_energy > 0.01
func _parts(dt: float) -> void:
	for a in [[par, mm], [deb, mmd]]:
		var l: Array = a[0]
		var m: MultiMesh = a[1]
		var n := 0
		for i in range(l.size() - 1, -1, -1):
			var q: Array = l[i]
			q[5] -= dt
			if q[5] <= 0:
				l.remove_at(i)
				continue
			q[4] -= q[9] * dt
			q[0] += q[3] * dt
			q[1] += q[4] * dt
		for q in l:
			var k: float = q[5] / q[6]
			var s: float = q[7] * (0.35 + 0.65 * k)
			var b := Basis.from_scale(Vector3.ONE * s)
			if m == mmd: b = Basis.from_euler(Vector3(q[5] * 7, q[5] * 5, 0)) * b
			m.set_instance_transform(n, Transform3D(b, Vector3(q[0], q[1], q[2])))
			m.set_instance_color(n, Color(q[8], q[8].a * minf(1, k * 1.6)) if m == mm else q[8])
			n += 1
		m.visible_instance_count = n
func _line(n: String, pts: Array, wd: float, c0: Color, c1 = null) -> void:
	var im: ImmediateMesh = lines[n].mesh
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var a: Vector2 = pts[maxi(0, i - 1)]
		var b: Vector2 = pts[mini(pts.size() - 1, i + 1)]
		var nn := (b - a).normalized().orthogonal() * wd
		var c: Color = c0 if c1 == null else c0.lerp(c1, float(i) / maxf(1, pts.size() - 1))
		im.surface_set_color(c)
		im.surface_add_vertex(C.v3(pts[i] + nn, 0.35))
		im.surface_set_color(c)
		im.surface_add_vertex(C.v3(pts[i] - nn, 0.35))
	im.surface_end()
func _draw_lines() -> void:
	for n in lines: (lines[n].mesh as ImmediateMesh).clear_surfaces()
	var h = w.me
	if h.stroke.size() > 1:
		_line("ink", Array(h.stroke), 0.09, Color(0.4, 0.85, 1.0, 0.9))
		_line("ink", Array(h.stroke), 0.22, Color(0.2, 0.5, 1.0, 0.25))
	for o in w.heroes.values():
		if o.off or o.dead: continue
		if o.hook:
			var a: Vector2 = o.mid() + Vector2(o.face * 0.1, 0.35)
			_line("rope%d" % (o.slot % 3), [a, o.hook_p], 0.035, Color("e8cf98"))
		if o.lev >= 0:
			var e = w.ents.get(o.lev)
			if e:
				var a: Vector2 = o.mid() + Vector2(o.face * 0.4, 0.5)
				var pts := []
				for i in 13:
					var k := i / 12.0
					pts.append(a.lerp(e.pos, k) + Vector2(0, sin(k * PI) * 0.5 + 0.08 * sin(t * 12 + i)))
				_line("lev", pts, 0.05, Color(0.4, 0.9, 1.0, 0.8), Color(0.2, 0.5, 1.0, 0.3))
				part(e.pos + Vector2(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7)), Vector2(0, 0.6), 0.4, 0.2, C.HCOL[0])
	if h.hero == 1 and h.draw_ > 0 and h.local:
		var p: Vector2 = h.mid() + h.aim * 0.5
		var v: Vector2 = h.aim * lerpf(15.0, 27.0, clampf(h.draw_ * 1.15, 0, 1))
		var pts := []
		for i in 26:
			pts.append(p)
			p += v * 0.022
			v.y -= 12.0 * 0.022
			if w.solid_at(p): break
		if pts.size() > 1: _line("traj", pts, 0.035, Color(1, 0.75, 0.6, 0.85), Color(1, 0.5, 0.4, 0.0))
	for b in w.beams:
		if b.size() > 1:
			_line("beam", b, 0.1, Color(1, 0.95, 0.7, 0.95))
			_line("beam", b, 0.3, Color(1, 0.8, 0.4, 0.25))
