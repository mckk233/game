class_name Shapes
## 程序化网格：倒角方块、开槽圆柱、旋转体

static var _c := {}

## 倒角方块，底面中心在原点
static func block(size: Vector3, bevel := 0.03) -> ArrayMesh:
	var key := "b%s%s" % [size, bevel]
	if _c.has(key):
		return _c[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var i := h - Vector3(b, b, b)
	var c := Vector3(0, h.y, 0)
	# 六个主面
	for ax in 3:
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = i[(ax + 1) % 3]
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = i[(ax + 2) % 3]
			_quad(st, c + n * h[ax] - u - v, c + n * h[ax] + u - v, c + n * h[ax] + u + v, c + n * h[ax] - u + v, n)
	# 十二条棱
	for ax in 3:
		var p := (ax + 1) % 3
		var q := (ax + 2) % 3
		for s in [-1.0, 1.0]:
			for t in [-1.0, 1.0]:
				var l := Vector3.ZERO
				l[ax] = i[ax]
				var a := Vector3.ZERO
				a[p] = s * h[p]
				a[q] = t * i[q]
				var d := Vector3.ZERO
				d[p] = s * i[p]
				d[q] = t * h[q]
				var n := Vector3.ZERO
				n[p] = s
				n[q] = t
				_quad(st, c + a - l, c + a + l, c + d + l, c + d - l, n.normalized())
	# 八个角
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				_tri(st, c + Vector3(sx * h.x, sy * i.y, sz * i.z), c + Vector3(sx * i.x, sy * h.y, sz * i.z), c + Vector3(sx * i.x, sy * i.y, sz * h.z), s.normalized())
	var m := st.commit()
	_c[key] = m
	return m

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	# Godot 以顺时针为正面
	var vs := [a, b, c] if (b - a).cross(c - a).dot(n) < 0 else [a, c, b]
	for v in vs:
		st.set_normal(n)
		st.set_uv(Vector2(v.x, v.y))
		st.add_vertex(v)

## 旋转体。pts: [半径, 高度]；flutes > 0 时按凹槽调制半径
static func lathe(pts: Array, seg := 32, flutes := 0, depth := 0.06) -> ArrayMesh:
	var key := "l%s%s%s" % [pts, seg, flutes]
	if _c.has(key):
		return _c[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if flutes == 0 else 1)
	for k in pts.size() - 1:
		for i in seg:
			var q := []
			for o in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var a: float = TAU * o[1] / seg
				var r: float = pts[o[0]][0]
				if flutes > 0:
					r *= 1.0 - depth * absf(cos(a * flutes * 0.5))
				q.append(Vector3(cos(a) * r, pts[o[0]][1], sin(a) * r))
			var mid := TAU * (i + 0.5) / seg
			var n := Vector3(cos(mid), 0, sin(mid))
			var dr: float = pts[k + 1][0] - pts[k][0]
			var dy: float = pts[k + 1][1] - pts[k][1]
			n = (n * dy - Vector3.UP * dr).normalized() if absf(dy) + absf(dr) > 0.0 else Vector3.UP
			_quad(st, q[0], q[1], q[2], q[3], n)
	st.index()
	if flutes == 0:
		st.generate_normals()
	var m := st.commit()
	_c[key] = m
	return m

static func column(h: float, r := 0.42) -> ArrayMesh:
	return lathe([[r, 0.0], [r * 0.98, h * 0.35], [r * 0.84, h]], 60, 20)

static func base(r := 0.42) -> ArrayMesh:
	return lathe([[0.0, 0.0], [r * 1.35, 0.0], [r * 1.38, 0.08], [r * 1.3, 0.14], [r * 1.12, 0.17], [r * 1.18, 0.22], [r * 1.12, 0.27], [r, 0.3], [0.0, 0.3]], 32)

static func capital(r := 0.36) -> ArrayMesh:
	return lathe([[0.0, 0.0], [r, 0.0], [r * 1.04, 0.05], [r, 0.09], [r * 1.5, 0.3], [r * 1.5, 0.34], [0.0, 0.34]], 32)

static func disc(r: float, h: float, bevel := 0.03) -> ArrayMesh:
	return lathe([[0.0, 0.0], [r, 0.0], [r, h - bevel], [r - bevel, h], [0.0, h]], 40)

static func ring(r0: float, r1: float, h: float) -> ArrayMesh:
	return lathe([[r0, 0.0], [r1, 0.0], [r1, h], [r0, h], [r0, 0.0]], 48)

static func cyl(r0: float, r1: float, h: float, seg := 16) -> ArrayMesh:
	return lathe([[0.0, 0.0], [r0, 0.0], [r1, h], [0.0, h]], seg)

static func ball(r: float) -> SphereMesh:
	var key := "s%s" % r
	if not _c.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2
		m.radial_segments = 24
		m.rings = 12
		_c[key] = m
	return _c[key]

static func capsule(r: float, h: float) -> CapsuleMesh:
	var key := "c%s,%s" % [r, h]
	if not _c.has(key):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 20
		m.rings = 6
		_c[key] = m
	return _c[key]

static func inst(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func multi(parent: Node3D, mesh: Mesh, mat: Material, xf: Array, shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
