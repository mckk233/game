class_name BeamMesh
extends RefCounted
## 复用的光束网格(交叉面片)，沿 +Z 单位长度
static var _cross: ArrayMesh
static var _tube: ArrayMesh
static var _mats := {}

static func cross_mesh() -> ArrayMesh:
	if _cross: return _cross
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := PI * k / 3.0
		var s := Vector3(cos(a), sin(a), 0)
		var q := [[-s, Vector2(0, 0)], [s, Vector2(1, 0)], [s + Vector3(0, 0, 1), Vector2(1, 1)], [-s + Vector3(0, 0, 1), Vector2(0, 1)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[i][1]); st.add_vertex(q[i][0])
	_cross = st.commit()
	return _cross

static func tube_mesh(seg := 24) -> ArrayMesh:
	if _tube: return _tube
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var q := []
		for k in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 1]]:
			var a: float = TAU * k[0] / seg
			q.append([Vector3(cos(a), sin(a), k[1]), Vector2(float(k[0]) / seg, k[1])])
		for j in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(q[j][0].x, q[j][0].y, 0))
			st.set_uv(q[j][1]); st.add_vertex(q[j][0])
	_tube = st.commit()
	return _tube

static func mat(path: String, col: Color) -> ShaderMaterial:
	var k := path + str(col)
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		m.set_shader_parameter("col", col)
		_mats[k] = m
	return _mats[k]

static func place(mi: MeshInstance3D, a: Vector3, b: Vector3, r: float) -> void:
	var dd := b - a
	var l := maxf(dd.length(), 0.001)
	var bs := MB.basis_z(dd / l)
	mi.global_transform = Transform3D(Basis(bs.x * r, bs.y * r, bs.z * l), a)
