extends RefCounted
# 程序化建模：把一堆基本形状合并成一个带顶点色的网格。颜色的 a 小于 1 表示自发光（越小越亮）
const C := preload("res://src/c.gd")
class Sc extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var x := Transform3D.IDENTITY
	func at(p: Vector3, rot := Vector3.ZERO, s := Vector3.ONE) -> Sc:
		x = Transform3D(Basis.from_euler(rot) * Basis.from_scale(s), p)
		return self
	func _p(p: Vector3, nn: Vector3, col: Color) -> void:
		v.append(x * p)
		n.append((x.basis.inverse().transposed() * nn).normalized())
		c.append(col)
	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color, col2 = null) -> Sc:
		var nn := (cc - a).cross(b - a).normalized()
		var i := v.size()
		var c2: Color = col if col2 == null else col2
		_p(a, nn, col); _p(b, nn, col); _p(cc, nn, c2); _p(d, nn, c2)
		ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
		return self
	func box(p: Vector3, s: Vector3, col: Color, top = null) -> Sc:
		var h := s * 0.5
		var t: Color = col.lightened(0.08) if top == null else top
		var a := p - h
		var b := p + h
		quad(Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), col)
		quad(Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), col)
		quad(Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), col)
		quad(Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), col)
		quad(Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), t)
		quad(Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), col.darkened(0.25))
		return self
	# 旋转体：prof 是 [半径, 高度] 列表，cols 可以是单色或与 prof 等长
	func lathe(p: Vector3, prof: Array, cols, seg := 12, sq := 1.0) -> Sc:
		var base := v.size()
		var m := prof.size()
		for i in m:
			var pr: Vector2 = prof[i]
			var d: Vector2 = (prof[mini(i + 1, m - 1)] - prof[maxi(i - 1, 0)])
			var nr := Vector2(d.y, -d.x).normalized()
			var col: Color = cols[i] if cols is Array else cols
			for j in seg + 1:
				var a := TAU * j / seg
				var dir := Vector3(cos(a), 0, sin(a) * sq)
				_p(p + dir * pr.x + Vector3(0, pr.y, 0), Vector3(cos(a) * nr.x, nr.y, sin(a) * nr.x), col)
		for i in m - 1:
			for j in seg:
				var k := base + i * (seg + 1) + j
				ix.append_array([k, k + 1, k + seg + 1, k + 1, k + seg + 2, k + seg + 1])
		return self
	func ball(p: Vector3, r: Vector3, col: Color, seg := 12, rings := 7, col2 = null) -> Sc:
		var base := v.size()
		for i in rings + 1:
			var b := PI * i / rings - PI / 2
			for j in seg + 1:
				var a := TAU * j / seg
				var d := Vector3(cos(b) * cos(a), sin(b), cos(b) * sin(a))
				_p(p + d * r, d / r, col if col2 == null else (col2 as Color).lerp(col, float(i) / rings))
		for i in rings:
			for j in seg:
				var k := base + i * (seg + 1) + j
				ix.append_array([k, k + 1, k + seg + 1, k + 1, k + seg + 2, k + seg + 1])
		return self
	func rod(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg := 8, cap := true) -> Sc:
		var ax := (b - a).normalized()
		var u := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.UP).normalized()
		var w := ax.cross(u)
		var base := v.size()
		for i in 2:
			for j in seg + 1:
				var t := TAU * j / seg
				var d := u * cos(t) + w * sin(t)
				_p((a if i == 0 else b) + d * (r0 if i == 0 else r1), d, col)
		for j in seg:
			var k := base + j
			ix.append_array([k, k + seg + 1, k + 1, k + 1, k + seg + 1, k + seg + 2])
		if cap:
			for e in 2:
				var ce := v.size()
				var nn := -ax if e == 0 else ax
				var o := a if e == 0 else b
				var r := r0 if e == 0 else r1
				if r < 0.004: continue
				_p(o, nn, col)
				for j in seg + 1:
					var t := TAU * j / seg
					_p(o + (u * cos(t) + w * sin(t)) * r, nn, col)
				for j in seg:
					if e == 0: ix.append_array([ce, ce + 1 + j, ce + 2 + j])
					else: ix.append_array([ce, ce + 2 + j, ce + 1 + j])
		return self
	func ring(p: Vector3, r: float, t: float, col: Color, ax := Vector3(0, 0, 1), seg := 16) -> Sc:
		var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := ax.cross(u)
		for j in seg:
			var a := TAU * j / seg
			var b := TAU * (j + 1) / seg
			rod(p + (u * cos(a) + w * sin(a)) * r, p + (u * cos(b) + w * sin(b)) * r, t, t, col, 5, false)
		return self
	# 任意平面多边形挤出（正面朝 +z）
	func poly(pts: Array, z0: float, z1: float, col: Color, side = null) -> Sc:
		var pp := PackedVector2Array(pts)
		if Geometry2D.is_polygon_clockwise(pp): pp.reverse()
		var tr := Geometry2D.triangulate_polygon(pp)
		var b := v.size()
		for q in pp: _p(Vector3(q.x, q.y, z1), Vector3(0, 0, 1), col)
		for i in range(0, tr.size(), 3): 
			var a1: Vector2 = pp[tr[i]]; var a2: Vector2 = pp[tr[i + 1]]; var a3: Vector2 = pp[tr[i + 2]]
			if (a2 - a1).cross(a3 - a1) > 0: ix.append_array([b + tr[i], b + tr[i + 2], b + tr[i + 1]])
			else: ix.append_array([b + tr[i], b + tr[i + 1], b + tr[i + 2]])
		var sc: Color = col.darkened(0.2) if side == null else side
		for i in pp.size():
			var q := pp[i]
			var r := pp[(i + 1) % pp.size()]
			quad(Vector3(q.x, q.y, z0), Vector3(q.x, q.y, z1), Vector3(r.x, r.y, z1), Vector3(r.x, r.y, z0), sc)
		return self
	func done() -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty(): return m
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = ix
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

static var cache := {}
static var mats := {}
static func toon(tint := Color.WHITE, flat_ := false) -> ShaderMaterial:
	var k := "t%s%s" % [tint.to_html(), flat_]
	if mats.has(k): return mats[k]
	var m := ShaderMaterial.new()
	m.shader = load("res://src/toon.gdshader")
	m.set_shader_parameter("tint", tint)
	mats[k] = m
	return m
static func own_toon(tint := Color.WHITE) -> ShaderMaterial: # 需要单独闪白、变色时用
	var m := ShaderMaterial.new()
	m.shader = load("res://src/toon.gdshader")
	m.set_shader_parameter("tint", tint)
	return m
static func add_mat(col: Color, tex := "glow") -> StandardMaterial3D: # 叠加发光贴片
	var k := "a%s%s" % [col.to_html(), tex]
	if mats.has(k): return mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = col
	m.albedo_texture = load("res://assets/fx/%s.png" % tex)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.disable_fog = true
	mats[k] = m
	return m
static func mix_mat(col: Color, tex := "") -> StandardMaterial3D: # 普通半透明
	var k := "m%s%s" % [col.to_html(), tex]
	if mats.has(k): return mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	if tex != "": m.albedo_texture = load("res://assets/fx/%s.png" % tex)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats[k] = m
	return m
static func mesh(key: String, f: Callable) -> ArrayMesh:
	if not cache.has(key):
		var s := Sc.new()
		f.call(s)
		cache[key] = s.done()
	return cache[key]
static func inst(p: Node3D, m: Mesh, pos := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat if mat else toon()
	i.position = pos
	p.add_child(i)
	return i
static func glow(p: Node3D, pos: Vector3, size: float, col: Color, tex := "glow") -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var i := MeshInstance3D.new()
	i.mesh = q
	i.material_override = add_mat(col, tex)
	i.position = pos
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(i)
	return i
