class_name MB
extends RefCounted
## 程序化网格构建器：把多个倒角方块/圆柱/球合并成一个 Mesh (顶点色 rgb + a=自发光)

static var _mat: ShaderMaterial
static var _shader: Shader

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/obj.gdshader")
	return _mat

static func new_mat(tint := Color.WHITE, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/obj.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("glow", glow)
	return m

func _tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, col: Color) -> void:
	# Godot 正面为顺时针
	var fn := (b - a).cross(d - a)
	if fn.dot(na + nb + nd) > 0.0:
		var t := b; b = d; d = t
		var tn := nb; nb = nd; nd = tn
	v.append(a); v.append(b); v.append(d)
	n.append(na); n.append(nb); n.append(nd)
	c.append(col); c.append(col); c.append(col)

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, col: Color) -> MB:
	_tri(a, b, d, nn, nn, nn, col); _tri(a, d, e, nn, nn, nn, col)
	return self

func box(size: Vector3, pos := Vector3.ZERO, col := Color.WHITE, emi := 0.0, bev := 0.03, rot := Basis.IDENTITY) -> MB:
	col.a = emi
	var h := size * 0.5
	bev = minf(bev, minf(h.x, minf(h.y, h.z)) * 0.9)
	var hi := h - Vector3.ONE * bev
	for ax in 3:
		var a1 := (ax + 1) % 3; var a2 := (ax + 2) % 3
		for s in [-1.0, 1.0]:
			var nn := Vector3.ZERO; nn[ax] = s
			var q := []
			for uv in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = s * h[ax]; p[a1] = uv[0] * hi[a1]; p[a2] = uv[1] * hi[a2]
				q.append(rot * p + pos)
			quad(q[0], q[1], q[2], q[3], rot * nn, col)
	if bev > 0.0:
		for ax in 3:
			var a1 := (ax + 1) % 3; var a2 := (ax + 2) % 3
			for s1 in [-1.0, 1.0]:
				for s2 in [-1.0, 1.0]:
					var nn := Vector3.ZERO; nn[a1] = s1; nn[a2] = s2; nn = nn.normalized()
					var q := []
					for t in [[-1, 0], [1, 0], [1, 1], [-1, 1]]:
						var p := Vector3.ZERO
						p[ax] = t[0] * hi[ax]
						p[a1] = s1 * (h[a1] if t[1] == 0 else hi[a1])
						p[a2] = s2 * (hi[a2] if t[1] == 0 else h[a2])
						q.append(rot * p + pos)
					quad(q[0], q[1], q[2], q[3], rot * nn, col)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var s := Vector3(sx, sy, sz)
					var nn := rot * s.normalized()
					_tri(rot * (s * Vector3(h.x, hi.y, hi.z)) + pos, rot * (s * Vector3(hi.x, h.y, hi.z)) + pos, rot * (s * Vector3(hi.x, hi.y, h.z)) + pos, nn, nn, nn, col)
	return self

func cyl(r0: float, r1: float, h: float, pos := Vector3.ZERO, col := Color.WHITE, emi := 0.0, rot := Basis.IDENTITY, seg := 20, caps := true) -> MB:
	## 沿 +Y，底半径 r0 顶半径 r1，中心在 pos
	col.a = emi
	var sl := (r0 - r1) / maxf(h, 0.001)
	for i in seg:
		var a := TAU * i / seg; var b := TAU * (i + 1) / seg
		var da := Vector3(cos(a), 0, sin(a)); var db := Vector3(cos(b), 0, sin(b))
		var na := rot * (da + Vector3(0, sl, 0)).normalized(); var nb := rot * (db + Vector3(0, sl, 0)).normalized()
		var p0 := rot * (da * r0 - Vector3(0, h * 0.5, 0)) + pos; var p1 := rot * (db * r0 - Vector3(0, h * 0.5, 0)) + pos
		var p2 := rot * (db * r1 + Vector3(0, h * 0.5, 0)) + pos; var p3 := rot * (da * r1 + Vector3(0, h * 0.5, 0)) + pos
		_tri(p0, p1, p2, na, nb, nb, col); _tri(p0, p2, p3, na, nb, na, col)
		if caps:
			var u := rot * Vector3.UP
			_tri(pos + u * h * 0.5, p3, p2, u, u, u, col)
			_tri(pos - u * h * 0.5, p0, p1, -u, -u, -u, col)
	return self

func torus(r: float, t: float, pos := Vector3.ZERO, col := Color.WHITE, emi := 0.0, rot := Basis.IDENTITY, seg := 28, ts := 8) -> MB:
	col.a = emi
	for i in seg:
		for j in ts:
			var q := []; var qn := []
			for k in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var a: float = TAU * (i + k[0]) / seg; var b: float = TAU * (j + k[1]) / ts
				var d := Vector3(cos(a), 0, sin(a))
				var nn := d * cos(b) + Vector3.UP * sin(b)
				q.append(rot * (d * r + nn * t) + pos); qn.append(rot * nn)
			_tri(q[0], q[1], q[2], qn[0], qn[1], qn[2], col); _tri(q[0], q[2], q[3], qn[0], qn[2], qn[3], col)
	return self

func ball(r: float, pos := Vector3.ZERO, col := Color.WHITE, emi := 0.0, scl := Vector3.ONE, seg := 16, y0 := -1.0, y1 := 1.0) -> MB:
	col.a = emi
	var rings := seg / 2
	var a0 := asin(y0); var a1 := asin(y1)
	for i in rings:
		for j in seg:
			var q := []; var qn := []
			for k in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var la := lerpf(a0, a1, float(i + k[1]) / rings); var lo: float = TAU * (j + k[0]) / seg
				var d := Vector3(cos(la) * cos(lo), sin(la), cos(la) * sin(lo))
				q.append(d * r * scl + pos); qn.append((d / scl).normalized())
			_tri(q[0], q[1], q[2], qn[0], qn[1], qn[2], col); _tri(q[0], q[2], q[3], qn[0], qn[2], qn[3], col)
	return self

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func inst(parent: Node3D, material: Material = null, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	mi.material_override = material if material else mat()
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func basis_to(dir: Vector3) -> Basis:
	## 让 +Y 指向 dir
	var y := dir.normalized()
	var x := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	return Basis(x, y, z)

static func basis_z(dir: Vector3, up := Vector3.UP) -> Basis:
	## 让 +Z 指向 dir
	var z := dir.normalized()
	if absf(z.dot(up)) > 0.99:
		up = Vector3.FORWARD if absf(z.y) > 0.9 else Vector3.UP
	var x := up.cross(z).normalized()
	return Basis(x, z.cross(x).normalized(), z)
