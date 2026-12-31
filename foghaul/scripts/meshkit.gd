class_name MK
## 用基本体拼装网格：颜色写入顶点色，alpha<1 表示自发光强度
static var _mat: ShaderMaterial
static var _cache := {}
const SH := "shader_type spatial;
uniform float flash=0.0; uniform vec4 tint:source_color=vec4(1.0);
void vertex(){}
void fragment(){ vec3 c=pow(COLOR.rgb,vec3(2.2))*tint.rgb; ALBEDO=c; ROUGHNESS=0.75; SPECULAR=0.35; EMISSION=c*((1.0-COLOR.a)*4.0+0.14)+vec3(1.0,0.25,0.1)*flash; }"

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		var s := Shader.new()
		s.code = SH
		_mat.shader = s
	return _mat

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
		var i := v.size()
		var nn := (e - a).cross(b - a).normalized()
		v.append_array([a, b, d, e])
		n.append_array([nn, nn, nn, nn])
		c.append_array([col, col, col, col])
		ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	func box(p: Vector3, s: Vector3, col: Color, r := Vector3.ZERO) -> void:
		var b := Basis.from_euler(r * PI / 180.0)
		var h := s * 0.5
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var w := nn.cross(u)
				var o := nn * h
				var uu := u * h
				var ww := w * h
				quad(p + b * (o - uu - ww), p + b * (o - uu + ww), p + b * (o + uu + ww), p + b * (o + uu - ww), col)
	func rings(p: Vector3, prof: Array, col: Color, b: Basis, seg := 10) -> void:
		# prof: [[r,y],...] 旋转体
		var m := prof.size()
		for k in m - 1:
			var r0: float = prof[k][0]
			var y0: float = prof[k][1]
			var r1: float = prof[k + 1][0]
			var y1: float = prof[k + 1][1]
			if is_equal_approx(r0, r1) and is_equal_approx(y0, y1):
				continue
			var sl := Vector2(y1 - y0, r0 - r1).normalized()
			var i := v.size()
			for j in seg + 1:
				var a := TAU * j / seg
				var d := Vector3(cos(a), 0, sin(a))
				v.append(p + b * (d * r0 + Vector3(0, y0, 0)))
				v.append(p + b * (d * r1 + Vector3(0, y1, 0)))
				var nn := b * (d * sl.x + Vector3(0, sl.y, 0))
				n.append(nn)
				n.append(nn)
				c.append(col)
				c.append(col)
			for j in seg:
				var q := i + j * 2
				ix.append_array([q, q + 2, q + 1, q + 1, q + 2, q + 3])
	func cyl(p: Vector3, r0: float, r1: float, h: float, col: Color, r := Vector3.ZERO, seg := 10) -> void:
		rings(p, [[0.0, -h / 2], [r0, -h / 2], [r1, h / 2], [0.0, h / 2]], col, Basis.from_euler(r * PI / 180.0), seg)
	func sph(p: Vector3, r: Vector3, col: Color, seg := 10) -> void:
		var pr := []
		for k in 7:
			pr.append([sin(PI * k / 6.0), -cos(PI * k / 6.0)])
		rings(p, pr, col, Basis.from_scale(r), seg)
	func tor(p: Vector3, R: float, rr: float, col: Color, r := Vector3.ZERO) -> void:
		var pr := []
		for k in 7:
			pr.append([R + rr * cos(TAU * k / 6.0), rr * sin(TAU * k / 6.0)])
		rings(p, pr, col, Basis.from_euler(r * PI / 180.0), 14)
	func recipe(parts: Array) -> void:
		for q in parts:
			var rot: Vector3 = Vector3.ZERO
			match q[0]:
				"b":
					box(q[1], q[2], Color(q[3]), q[4] if q.size() > 4 else rot)
				"c":
					cyl(q[1], q[2], q[3], q[4], Color(q[5]), q[6] if q.size() > 6 else rot)
				"s":
					sph(q[1], q[2], Color(q[3]))
				"l":
					rings(q[1], q[2], Color(q[3]), Basis.IDENTITY, 12)
				"t":
					tor(q[1], q[2], q[3], Color(q[4]), q[5] if q.size() > 5 else rot)
	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = ix
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(0, MK.mat())
		return am

static func from(parts: Array, key := "") -> ArrayMesh:
	if key != "" and _cache.has(key):
		return _cache[key]
	var b := Buf.new()
	b.recipe(parts)
	var m := b.mesh()
	if key != "":
		_cache[key] = m
	return m

static func inst(parts: Array, key := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = from(parts, key)
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
