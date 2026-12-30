class_name EBridge
extends Ent
## 硬光桥：可行走、挡子弹/激光以外的物体，穿门延伸
const WID := 1.9
var ex: SigExpr
var on := false
var key := ""
var bodies: Array = []
var parts: Array = []       # [a,b,up]
var cd := 0

func setup() -> void:
	ex = expr()
	if not w.visuals: return
	var dv := Vector3(d.dir)
	var m := MB.new()
	m.box(Vector3(2.0, 0.22, 0.16), Vector3(0, 0, 0.0), Color(0.2, 0.22, 0.26))
	m.box(Vector3(1.86, 0.08, 0.18), Vector3(0, 0, 0.02), Color(0.3, 0.8, 1.0), 1.0, 0.01)
	var mi := m.inst(self)
	mi.transform = Transform3D(MB.basis_z(dv, _up()), _org() - dv * 0.02)

func _up() -> Vector3:
	if d.dir.y == 0: return Vector3.UP
	return Vector3(d.get("up", Vector3i(0, 0, 1)))

func _org() -> Vector3:
	var o := LevelData.center(d.cell) - Vector3(d.dir) * 0.95
	if d.dir.y == 0: o.y = d.cell.y * 2.0 + float(d.get("h", 0.06))
	return o

func tick(_dt: float) -> void:
	on = ex.eval(w.sig)
	cd -= 1
	if cd > 0 and on: return
	cd = 3
	var np := []
	if on:
		var r := w.trace(_org(), Vector3(d.dir), 120.0, World.SOLID | World.DOOR)
		# 重新走一遍门，得到每段的 up
		var up := _up()
		for i in r.segs.size():
			np.append([r.segs[i][0], r.segs[i][1], up])
			if i < r.segs.size() - 1:
				var dd: Vector3 = (r.segs[i][1] - r.segs[i][0]).normalized()
				var c := w.cross(r.segs[i][0], r.segs[i][1] + dd * 0.05)
				if c: up = (c.p.link.basis * up).normalized()
	var k := str(np)
	if k == key: return
	key = k; parts = np
	for b in bodies: b.queue_free()
	bodies = []
	for p in np:
		var a: Vector3 = p[0]; var b: Vector3 = p[1]
		var l := a.distance_to(b)
		if l < 0.05: continue
		var bs := MB.basis_z((b - a) / l, p[2])
		var bd := body(World.BRIDGE, Vector3(WID, 0.08, l), (a + b) * 0.5, bs)
		bodies.append(bd)
		if w.visuals:
			var mi := MeshInstance3D.new()
			var q := BoxMesh.new(); q.size = Vector3(WID, 0.05, l)
			mi.mesh = q
			mi.material_override = BeamMesh.mat("res://shaders/bridge.gdshader", Color(0.25, 0.75, 1.0))
			mi.set_meta("len", l)
			bd.add_child(mi)
