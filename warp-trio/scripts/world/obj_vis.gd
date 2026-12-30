class_name ObjVis
extends RefCounted
## 物体外观
static var _cache := {}

static func _mesh(k: String) -> ArrayMesh:
	if _cache.has(k): return _cache[k]
	var m := MB.new()
	var dark := Color(0.30, 0.33, 0.38); var lite := Color(0.84, 0.87, 0.91)
	match k:
		"cube", "comp":
			var ac := Color(0.25, 0.75, 1.0) if k == "cube" else Color(1.0, 0.45, 0.7)
			m.box(Vector3.ONE * 0.70, Vector3.ZERO, dark, 0, 0.02)
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					for sz in [-1, 1]:
						m.box(Vector3.ONE * 0.29, Vector3(sx, sy, sz) * 0.255, lite, 0, 0.05)
			for ax in 3:
				for s in [-1.0, 1.0]:
					var nn := Vector3.ZERO; nn[ax] = s
					m.cyl(0.17, 0.17, 0.03, nn * 0.36, Color(0.18, 0.2, 0.24), 0, MB.basis_to(nn), 20)
					m.torus(0.13, 0.02, nn * 0.375, ac, 1.0, MB.basis_to(nn), 20, 6)
					if k == "comp":
						m.ball(0.06, nn * 0.37, ac, 1.0, Vector3.ONE, 8)
		"prism":
			m.box(Vector3.ONE * 0.62, Vector3.ZERO, Color(0.55, 0.72, 0.85), 0.25, 0.04)
			for a in 3:
				for s1 in [-1.0, 1.0]:
					for s2 in [-1.0, 1.0]:
						var sz := Vector3.ONE * 0.11; sz[a] = 0.8
						var p := Vector3.ZERO; p[(a + 1) % 3] = s1 * 0.345; p[(a + 2) % 3] = s2 * 0.345
						m.box(sz, p, Color(0.32, 0.35, 0.4), 0, 0.02)
			# 出光口(-Z)
			m.cyl(0.24, 0.2, 0.08, Vector3(0, 0, -0.36), Color(0.2, 0.22, 0.26), 0, MB.basis_to(Vector3.FORWARD))
			m.torus(0.17, 0.03, Vector3(0, 0, -0.40), Color(1.0, 0.35, 0.2), 1.0, MB.basis_to(Vector3.FORWARD))
			for i in 3:
				m.box(Vector3(0.10, 0.015, 0.10), Vector3(0, 0.352 + 0.03, -0.05 - i * 0.12), Color(1.0, 0.4, 0.25), 1.0, 0.0, Basis(Vector3.UP, PI / 4))
			for s in [-1.0, 1.0]:
				m.cyl(0.18, 0.18, 0.03, Vector3(s * 0.33, 0, 0), Color(0.75, 0.9, 1.0), 0.5, MB.basis_to(Vector3(s, 0, 0)))
			m.cyl(0.18, 0.18, 0.03, Vector3(0, 0, 0.33), Color(0.75, 0.9, 1.0), 0.5, MB.basis_to(Vector3(0, 0, 1)))
		"ball":
			m.ball(0.39, Vector3.ZERO, lite, 0, Vector3.ONE, 20)
			for r in [Basis.IDENTITY, Basis(Vector3.RIGHT, PI / 2), Basis(Vector3.BACK, PI / 2)]:
				m.torus(0.385, 0.025, Vector3.ZERO, Color(1.0, 0.65, 0.15), 0.6, r, 28, 6)
		"turret":
			m.ball(0.27, Vector3(0, 0.72, 0), Color(0.93, 0.95, 0.98), 0, Vector3(0.85, 1.75, 0.85), 20)
			m.cyl(0.10, 0.10, 0.06, Vector3(0, 0.85, -0.21), Color(0.1, 0.1, 0.12), 0, MB.basis_to(Vector3.FORWARD))
			for a in [[0.0, 0.3], [2.2, 0.3], [-2.2, 0.3]]:
				var dv := Vector3(sin(a[0]), 0, cos(a[0]))
				m.box(Vector3(0.05, 0.62, 0.05), Vector3(0, 0.28, 0) + dv * 0.16, Color(0.25, 0.27, 0.3), 0, 0.01, Basis(dv.cross(Vector3.UP), 0.35))
			for s in [-1.0, 1.0]:
				m.box(Vector3(0.09, 0.42, 0.24), Vector3(s * 0.25, 0.74, 0), Color(0.82, 0.85, 0.9), 0, 0.03)
				m.cyl(0.03, 0.03, 0.2, Vector3(s * 0.25, 0.78, -0.16), Color(0.15, 0.15, 0.18), 0, MB.basis_to(Vector3.FORWARD), 8)
				m.cyl(0.03, 0.03, 0.2, Vector3(s * 0.25, 0.68, -0.16), Color(0.15, 0.15, 0.18), 0, MB.basis_to(Vector3.FORWARD), 8)
	_cache[k] = m.mesh()
	return _cache[k]

static func make(kind: String) -> Node3D:
	var r := Node3D.new()
	var mi := MeshInstance3D.new(); mi.name = "m"
	mi.mesh = _mesh(kind); mi.material_override = MB.new_mat()
	r.add_child(mi)
	if kind == "turret":
		var e := MB.new().ball(0.07, Vector3(0, 0.85, -0.23), Color.WHITE, 1.0, Vector3.ONE, 10).inst(r, MB.new_mat(Color(1, 0.15, 0.1), 1.0))
		e.name = "eye"
	return r

static func coat(v: Node3D, k: int) -> void:
	v.get_node("m").material_override.set_shader_parameter("tint", Color.WHITE if k == 0 else Pal.GEL[k].lerp(Color.WHITE, 0.25))

static func update(v: Node3D, o: PhysObj, _dt: float) -> void:
	v.visible = o.alive
	var hot: bool = o.w.time - o.lit_t < 0.1
	if o.kind == "prism":
		v.get_node("m").material_override.set_shader_parameter("glow", 0.25 if hot else 0.0)
	if o.kind == "turret":
		v.get_node("eye").visible = not o.broken
		v.get_node("m").material_override.set_shader_parameter("flash", o.burnt * 0.5)
