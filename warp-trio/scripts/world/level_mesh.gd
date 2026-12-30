class_name LevelMesh
extends RefCounted
## 生成关卡表面网格并烘焙光照/AO 到顶点色
var d: LevelData
var lights: Array = []        # [pos, 强度]
var cache := {}

const THEMES := [
	{"white": Color(0.88, 0.90, 0.93), "dark": Color(0.235, 0.255, 0.30), "light": Color(1.0, 0.98, 0.94), "amb": Color(0.52, 0.60, 0.72), "fog": Color(0.42, 0.49, 0.57)},
	{"white": Color(0.92, 0.90, 0.86), "dark": Color(0.27, 0.235, 0.225), "light": Color(1.0, 0.93, 0.82), "amb": Color(0.62, 0.56, 0.54), "fog": Color(0.52, 0.45, 0.42)},
	{"white": Color(0.85, 0.91, 0.93), "dark": Color(0.17, 0.25, 0.29), "light": Color(0.90, 0.99, 1.0), "amb": Color(0.44, 0.63, 0.74), "fog": Color(0.30, 0.48, 0.57)},
	{"white": Color(0.90, 0.89, 0.83), "dark": Color(0.28, 0.26, 0.20), "light": Color(1.0, 0.95, 0.80), "amb": Color(0.60, 0.59, 0.50), "fog": Color(0.50, 0.48, 0.38)},
	{"white": Color(0.88, 0.87, 0.94), "dark": Color(0.225, 0.21, 0.30), "light": Color(0.97, 0.94, 1.0), "amb": Color(0.56, 0.52, 0.74), "fog": Color(0.42, 0.38, 0.55)},
	{"white": Color(0.86, 0.92, 0.88), "dark": Color(0.19, 0.26, 0.235), "light": Color(0.95, 1.0, 0.94), "amb": Color(0.48, 0.64, 0.58), "fog": Color(0.36, 0.49, 0.44)},
]

static func build(w: World) -> void:
	var b := LevelMesh.new()
	b.d = w.data
	b._go(w)

func _go(w: World) -> void:
	var th: Dictionary = THEMES[d.theme % THEMES.size()]
	var fix := MB.new()
	for c: Vector3i in d.open:
		if d.mat_at(c, Vector3i.UP) == 0: continue
		if posmod(c.x, 3) == 1 and posmod(c.z, 3) == 1 or _isolated(c):
			var p := LevelData.center(c) + Vector3(0, 0.9, 0)
			lights.append([p, 1.0])
			if d.mat_at(c, Vector3i.UP) == 1 and not d.blocked_faces.has([c, Vector3i.UP]):
				fix.box(Vector3(1.3, 0.05, 0.5), p + Vector3(0, 0.08, 0), Color(0.3, 0.32, 0.35), 0, 0.01)
				fix.box(Vector3(1.18, 0.05, 0.38), p + Vector3(0, 0.06, 0), Color(1.0, 0.98, 0.95), 1.0, 0.01)
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var I := PackedInt32Array()
	for c: Vector3i in d.open:
		for dn in LevelData.DIRS:
			var dv: Vector3i = LevelData.DIRS[dn]
			var m := d.mat_at(c, dv)
			if m == 0 or w.flip_on.has([c, dv]): continue
			if d.goo.has(c) and dv.y < 0: continue
			_face(V, N, U, C, I, c, dv, m)
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new(); mi.mesh = am; mi.name = "Level"
	var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/level.gdshader")
	mt.set_shader_parameter("white_col", th.white); mt.set_shader_parameter("dark_col", th.dark)
	mt.set_shader_parameter("light_col", th.light); mt.set_shader_parameter("amb_col", th.amb); mt.set_shader_parameter("fog_col", th.fog)
	mi.material_override = mt
	w.add_child(mi)
	if not fix.v.is_empty(): fix.inst(w)
	_goo(w); _panes(w)

func _isolated(c: Vector3i) -> bool:
	## 小房间保证至少有灯
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var x := posmod(c.x + dx, 3) == 1 and posmod(c.z + dz, 3) == 1
			if x and d.open.has(c + Vector3i(dx, 0, dz)): return false
	return posmod(c.x + c.z, 2) == 0

func _face(V, N, U, C, I, c: Vector3i, dv: Vector3i, m: int) -> void:
	var n := Vector3(-dv)
	var ctr := LevelData.center(c) + Vector3(dv)
	var up := Vector3.UP if dv.y == 0 else Vector3.FORWARD
	var rt := up.cross(n)
	var rnd := fposmod(sin(c.x * 12.9898 + c.y * 78.233 + c.z * 37.719 + dv.x * 5.1 + dv.y * 3.7) * 43758.5453, 1.0)
	var i0: int = V.size()
	for j in 3:
		for i in 3:
			var p: Vector3 = ctr + rt * (i - 1) + up * (j - 1)
			V.append(p); N.append(n); U.append(Vector2(i * 0.5, 1.0 - j * 0.5))
			var l := _light(p, n)
			C.append(Color(l.x, l.y, 1.0 if m == 2 else 0.0, rnd))
	for j in 2:
		for i in 2:
			var a: int = i0 + j * 3 + i
			var q := [a, a + 1, a + 4, a + 3]
			# 沿较亮的对角线切分，避免 AO 走样
			if C[q[0]].g + C[q[2]].g > C[q[1]].g + C[q[3]].g:
				for k in [0, 2, 1, 0, 3, 2]: I.append(q[k])
			else:
				for k in [0, 3, 1, 1, 3, 2]: I.append(q[k])

func _light(p: Vector3, n: Vector3) -> Vector2:
	var key := [Vector3i((p * 2.0).round()), Vector3i(n)]
	if cache.has(key): return cache[key]
	# AO: 顶点周围 4 个切向半格
	var t1 := Vector3.RIGHT if absf(n.x) < 0.5 else Vector3.UP
	var t2 := n.cross(t1)
	var occ := 0; var ok: Array = []
	for s in [[1, 1], [1, -1], [-1, 1], [-1, -1]]:
		var q: Vector3 = p + n * 0.5 + t1 * 0.5 * s[0] + t2 * 0.5 * s[1]
		if d.open.has(Vector3i((q / 2.0).floor())): ok.append(q)
		else: occ += 1
	var ao: float = [1.0, 0.72, 0.5, 0.36, 0.3][occ]
	var li := 0.0
	if not ok.is_empty():
		var s := Vector3.ZERO
		for q in ok: s += q
		s = s / ok.size() * 0.5 + (p + n * 0.5) * 0.5
		if not d.open.has(Vector3i((s / 2.0).floor())): s = ok[0]
		for L in lights:
			var dv: Vector3 = L[0] - s
			var dist := dv.length()
			if dist > 15.0: continue
			var nd := n.dot(dv / maxf(dist, 0.01))
			nd = maxf(0.0, nd * 0.75 + 0.25)
			var f := nd / (1.0 + dist * dist * 0.055) * (1.0 - dist / 15.0)
			if f < 0.008: continue
			if _los(s, L[0]): li += f
	li = 1.0 - exp(-li * 1.15)
	var r := Vector2(clampf(li * 0.5, 0.0, 1.0), ao)
	cache[key] = r
	return r

func _los(a: Vector3, b: Vector3) -> bool:
	return los(d, a, b)

static func los(d: LevelData, a: Vector3, b: Vector3) -> bool:
	## 体素 DDA 视线
	var p := a / 2.0; var q := b / 2.0
	var c := Vector3i(p.floor()); var e := Vector3i(q.floor())
	var dv := q - p
	var st := Vector3i(signi(int(signf(dv.x))), signi(int(signf(dv.y))), signi(int(signf(dv.z))))
	var tm := Vector3.INF; var td := Vector3.INF
	for i in 3:
		if absf(dv[i]) > 1e-6:
			td[i] = absf(1.0 / dv[i])
			tm[i] = ((c[i] + 1 - p[i]) if dv[i] > 0 else (p[i] - c[i])) * td[i]
	for k in 60:
		if not d.open.has(c): return false
		if c == e: return true
		var ax := 0 if tm.x < tm.y and tm.x < tm.z else (1 if tm.y < tm.z else 2)
		if tm[ax] > 1.0: return true
		tm[ax] += td[ax]; c[ax] += st[ax]
	return true

func _goo(w: World) -> void:
	if d.goo.is_empty(): return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector3i in d.goo:
		var o := Vector3(c) * 2.0 + Vector3(0, 1.0, 0)
		for k in [Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(2, 0, 2), Vector3(0, 0, 0), Vector3(2, 0, 2), Vector3(0, 0, 2)]:
			st.set_normal(Vector3.UP); st.add_vertex(o + k)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/goo.gdshader")
	mi.material_override = mt
	w.add_child(mi)

func _panes(w: World) -> void:
	var fr := MB.new()
	for p in d.panes:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = p.size; mi.mesh = bm
		mi.position = p.center
		mi.material_override = BeamMesh.mat("res://shaders/glass.gdshader", Color(0.65, 0.85, 0.95)) if p.kind == "glass" else BeamMesh.mat("res://shaders/grate.gdshader", Color.WHITE)
		w.add_child(mi)
		var s: Vector3 = p.size
		var ax := [0, 1, 2].filter(func(i): return s[i] > 0.5)
		if ax.size() < 2: continue
		for k in 2:
			for sg in [-1.0, 1.0]:
				var fs := Vector3.ONE * 0.14; fs[ax[k]] = s[ax[k]]
				var fp: Vector3 = p.center; fp[ax[1 - k]] += sg * (s[ax[1 - k]] * 0.5 - 0.05)
				fr.box(fs, fp, Color(0.28, 0.3, 0.34), 0, 0.02)
	if not fr.v.is_empty(): fr.inst(w)
