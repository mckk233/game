extends RefCounted
# 建模小工具
static var cache := {}
static func mat(c: Color, rough := 0.7, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var k := "%s/%s/%s/%s" % [c.to_html(), rough, metal, glow]
	if cache.has(k): return cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	cache[k] = m
	return m
static func add(p: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot := Vector3.ZERO, layer := 1) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.position = pos
	i.rotation = rot
	i.layers = layer
	p.add_child(i)
	return i
static func box(p: Node3D, s: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO, layer := 1) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return add(p, b, pos, m, rot, layer)
static func cyl(p: Node3D, r1: float, r2: float, hh: float, pos: Vector3, m: Material, rot := Vector3.ZERO, layer := 1, seg := 12) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r2
	c.height = hh
	c.radial_segments = seg
	c.rings = 1
	return add(p, c, pos, m, rot, layer)
static func ball(p: Node3D, r: float, pos: Vector3, m: Material, scl := Vector3.ONE, layer := 1) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 14
	s.rings = 8
	var i := add(p, s, pos, m, Vector3.ZERO, layer)
	i.scale = scl
	return i
static func omni(p: Node3D, pos: Vector3, c: Color, e: float, r: float, mask: int) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.light_cull_mask = mask | (16 if mask & 2 else 0) # 16 是自己船的外壳
	p.add_child(l)
	return l
static func spot(p: Node3D, pos: Vector3, rot: Vector3, c: Color, e: float, r: float, ang: float, mask: int) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = pos
	l.rotation = rot
	l.light_color = c
	l.light_energy = e
	l.spot_range = r
	l.spot_angle = ang
	l.light_cull_mask = mask | (16 if mask & 2 else 0) # 16 是自己船的外壳
	p.add_child(l)
	return l
# 灯光照进浑水里的光柱
static var cone_mat: ShaderMaterial
static func cone(p: Node3D, pos: Vector3, rot: Vector3, length: float, r: float, layer := 2) -> MeshInstance3D:
	if cone_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\nvarying float k;\nvoid vertex() { k = UV.y * 2.0; }\nvoid fragment() { float e = abs(dot(normalize(NORMAL), normalize(VIEW))); ALBEDO = vec3(1.0, 0.9, 0.68); ALPHA = 0.11 * pow(max(0.0, 1.0 - k), 1.6) * e * e; }"
		cone_mat = ShaderMaterial.new()
		cone_mat.shader = sh
	var h := Node3D.new()
	h.position = pos
	h.rotation = rot
	p.add_child(h)
	var c := CylinderMesh.new()
	c.top_radius = 0.25
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 20
	c.rings = 6
	c.cap_top = false
	c.cap_bottom = false
	return add(h, c, Vector3(0, 0, -length * 0.5), cone_mat, Vector3(PI / 2, 0, 0), layer)
# 炮手顺着灯光看出去的一圈柔光：朝空旷海水看时也知道灯亮着
static func haze(p: Node3D, dist: float, r: float) -> MeshInstance3D:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;\nvoid fragment() { float d = length(UV - 0.5) * 2.0; ALBEDO = vec3(1.0, 0.9, 0.68); ALPHA = 0.16 * pow(max(0.0, 1.0 - d), 1.3); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	var q := QuadMesh.new()
	q.size = Vector2(r, r) * 2.0
	return add(p, q, Vector3(0, 0, -dist), m, Vector3.ZERO, 2)
# 换可见层：1 舱内，2 海里。舱内的补光照不到海里
static func relayer(n: Node, layer: int) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false): c.layers = layer
