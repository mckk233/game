class_name PortalView
extends Node3D
## 传送门透视渲染。
## 每个视角槽 = SubViewport + 离轴视锥相机，近平面正好贴在出口门面上，因此无需斜裁剪；
## 只渲染门在屏幕上可见的那一小块矩形，近距离依然清晰。支持二级递归(门中门)。
const HW := 0.6
const HH := 1.0
const FARZ := 160.0
const LAYER0 := 10        # 主相机可见门面所在层(位)

var w: World
var slots: Array = []       # {vp, cam, busy, shape, scale}
var surf: Array = []        # surf[viewer][portal] = MeshInstance3D
var mats: Array = []
var nslot := 4
var base_h := 900
var recurse := true
static var _mesh: ArrayMesh

static func surf_mesh() -> ArrayMesh:
	if _mesh: return _mesh
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: float):
		for p in [a, b, c, a, c, d]:
			st.set_color(Color(k, 0, 0)); st.set_normal(Vector3.BACK); st.add_vertex(p)
	q.call(Vector3(-0.72, -1.14, 0.012), Vector3(0.72, -1.14, 0.012), Vector3(0.72, 1.14, 0.012), Vector3(-0.72, 1.14, 0.012), 0.0)
	# 凹进去的盒子，防止相机近平面切掉门面时露馅
	var x := 0.6; var y := 1.0; var z := -0.45; var f := -0.02
	q.call(Vector3(-x, -y, z), Vector3(x, -y, z), Vector3(x, y, z), Vector3(-x, y, z), 1.0)
	q.call(Vector3(-x, -y, f), Vector3(-x, -y, z), Vector3(-x, y, z), Vector3(-x, y, f), 1.0)
	q.call(Vector3(x, -y, f), Vector3(x, -y, z), Vector3(x, y, z), Vector3(x, y, f), 1.0)
	q.call(Vector3(-x, -y, f), Vector3(x, -y, f), Vector3(x, -y, z), Vector3(-x, -y, z), 1.0)
	q.call(Vector3(-x, y, f), Vector3(x, y, f), Vector3(x, y, z), Vector3(-x, y, z), 1.0)
	_mesh = st.commit()
	return _mesh

func setup(world: World, slots_n: int, height: int, rec: bool) -> void:
	w = world; nslot = slots_n; base_h = height; recurse = rec
	for i in nslot:
		var vp := SubViewport.new()
		vp.size = Vector2i(16, 16)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0
		vp.use_hdr_2d = false
		add_child(vp)
		var cam := Camera3D.new()
		cam.cull_mask = 1 | (1 << 8) | (1 << (LAYER0 + 1 + i))
		vp.add_child(cam)
		cam.current = true
		slots.append({"vp": vp, "cam": cam, "shape": -1})
	for v in nslot + 1:
		var row := []; var mr := []
		for p in w.portals:
			var mi := MeshInstance3D.new()
			mi.mesh = surf_mesh()
			mi.layers = 1 << (LAYER0 + v)
			var m := ShaderMaterial.new(); m.shader = load("res://shaders/portal.gdshader")
			m.set_shader_parameter("col", Pal.GATE[p.who][p.slot])
			if v > 0: pass
			mi.material_override = m
			mi.visible = false
			add_child(mi)
			row.append(mi); mr.append(m)
		surf.append(row); mats.append(mr)

func main_mask() -> int:
	return 1 | (1 << 7) | (1 << LAYER0)

func update(cam: Camera3D, aspect: float) -> void:
	for v in surf.size():
		for i in 6:
			var p := w.portals[i]; var mi: MeshInstance3D = surf[v][i]
			mi.visible = p.active
			if p.active:
				mi.global_transform = p.xf
				var m: ShaderMaterial = mats[v][i]
				m.set_shader_parameter("mode", 0.0)
				m.set_shader_parameter("grow", clampf(p.born * 4.5, 0.05, 1.0))
				m.set_shader_parameter("linked", 1.0 if p.open else 0.0)
	var used := {}
	var t := cam.global_transform
	var hh := tan(deg_to_rad(cam.fov) * 0.5); var hw := hh * aspect
	var corners := []
	for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		corners.append((t.basis * Vector3(c[0] * hw, c[1] * hh, -1.0)))
	var lv1 := _collect(t.origin, corners, null, true)
	var hi := nslot - 1; var lo := 0
	var second := []
	var n1 := nslot if not recurse else maxi(1, nslot - 1)
	for c in lv1:
		if hi < lo or n1 <= 0: break
		n1 -= 1
		var nx := _render(hi, 0, c)
		used[hi] = true
		if recurse:
			for k in _collect(nx.eye, nx.corners, c.p.other, false):
				k.viewer = hi + 1; k.area *= c.area; second.append(k)
		hi -= 1
	second.sort_custom(func(a, b): return a.area > b.area)
	for c in second:
		if hi < lo: break
		if c.area < 0.0002: break
		_render(lo, c.viewer, c)
		used[lo] = true
		lo += 1
	for i in nslot:
		slots[i].vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if used.has(i) else SubViewport.UPDATE_DISABLED

func _collect(eye: Vector3, corners: Array, skip: PortalGate, occ: bool) -> Array:
	## 找出视锥内可见的门，返回门面上的可见矩形
	var pl := []
	for i in 4:
		pl.append((corners[i] as Vector3).cross(corners[(i + 1) % 4]).normalized())
	var ctr: Vector3 = corners[0] + corners[1] + corners[2] + corners[3]
	for i in 4:
		if pl[i].dot(ctr) < 0.0: pl[i] = -pl[i]
	var out := []
	for p in w.portals:
		if not p.open or p == skip: continue
		var le := p.inv * eye
		if le.z <= 0.003: continue
		var poly := [Vector3(-HW, -HH, 0), Vector3(HW, -HH, 0), Vector3(HW, HH, 0), Vector3(-HW, HH, 0)]
		for k in 4:
			var ln: Vector3 = p.inv.basis * pl[k]
			var np := []
			for i in poly.size():
				var a: Vector3 = poly[i]; var b: Vector3 = poly[(i + 1) % poly.size()]
				var da := ln.dot(a - le); var db := ln.dot(b - le)
				if da >= 0.0: np.append(a)
				if (da >= 0.0) != (db >= 0.0): np.append(a.lerp(b, da / (da - db)))
			poly = np
			if poly.size() < 3: break
		if poly.size() < 3: continue
		if occ and not _visible(eye, p): continue
		var r := Rect2(poly[0].x, poly[0].y, 0, 0)
		for q in poly: r = r.expand(Vector2(q.x, q.y))
		if r.size.x < 0.004 or r.size.y < 0.004: continue
		var c := p.xf * Vector3(r.get_center().x, r.get_center().y, 0) - eye
		var d := maxf(c.length(), 0.05)
		var area := r.get_area() * absf(c.normalized().dot(p.normal())) / (d * d)
		out.append({"p": p, "rect": r, "eye": le, "area": area})
	out.sort_custom(func(a, b): return a.area > b.area)
	return out

func _visible(eye: Vector3, p: PortalGate) -> bool:
	if eye.distance_to(p.xf.origin) < 3.0: return true
	for o in [Vector3(0, 0, 0.05), Vector3(-0.55, 0.9, 0.05), Vector3(0.55, 0.9, 0.05), Vector3(-0.55, -0.9, 0.05), Vector3(0.55, -0.9, 0.05)]:
		if LevelMesh.los(w.data, eye, p.xf * o): return true
	return false

func _render(i: int, viewer: int, c: Dictionary) -> Dictionary:
	var s: Dictionary = slots[i]
	var p: PortalGate = c.p
	var r: Rect2 = c.rect.grow(0.01).intersection(Rect2(-0.63, -1.03, 1.26, 2.06))
	var px := sqrt(clampf(c.area * 1.6, 0.0, 1.0))       # 约占屏幕比例
	var asp := r.size.x / r.size.y
	# 形状: 0 竖 1 方 2 横 ; 分辨率档位
	var shape := 0 if asp < 0.8 else (1 if asp < 1.35 else 2)
	var lod := 0 if px > 0.42 else (1 if px > 0.2 else 2)
	if viewer > 0: lod = maxi(lod, 1)
	var key := shape * 4 + lod
	if key != s.shape:
		s.shape = key
		var h: float = base_h * [1.0, 0.62, 0.36][lod]
		var sz: Vector2 = [Vector2(0.62, 1.0), Vector2(0.85, 0.85), Vector2(1.18, 0.68)][shape] * h
		s.vp.size = Vector2i(maxi(32, int(sz.x)), maxi(32, int(sz.y)))
	var va: float = float(s.vp.size.x) / s.vp.size.y
	if asp < va: r = r.grow_individual((r.size.y * va - r.size.x) * 0.5, 0, (r.size.y * va - r.size.x) * 0.5, 0)
	else: r = r.grow_individual(0, (r.size.x / va - r.size.y) * 0.5, 0, (r.size.x / va - r.size.y) * 0.5)
	var e: Vector3 = c.eye
	var near := maxf(e.z - 0.004, 0.012)
	var k := near / e.z
	var ox := p.other.xf
	var cam: Camera3D = s.cam
	# 出口坐标系中：相机看向 +Z，右=-X
	cam.global_transform = Transform3D(Basis(-ox.basis.x, ox.basis.y, -ox.basis.z), ox * Vector3(-e.x, e.y, -e.z))
	var mid := r.get_center()
	cam.set_frustum(r.size.y * k, Vector2(mid.x - e.x, mid.y - e.y) * k, near, FARZ)
	surf[i + 1][w.portals.find(p.other)].visible = false   # 出口门面自身不能挡住视线
	var pi := w.portals.find(p)
	var m: ShaderMaterial = mats[viewer][pi]
	m.set_shader_parameter("mode", 1.0)
	m.set_shader_parameter("tex", s.vp.get_texture())
	m.set_shader_parameter("rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	m.set_shader_parameter("eye", e)
	var cs := []
	var cb := cam.global_transform.basis
	for q in [[r.position.x, r.position.y], [r.end.x, r.position.y], [r.end.x, r.end.y], [r.position.x, r.end.y]]:
		cs.append(cb * Vector3(q[0] - e.x, q[1] - e.y, -e.z))
	return {"eye": cam.global_transform.origin, "corners": cs}
