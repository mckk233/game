class_name EFunnel
extends Ent
## 牵引光束：带着玩家/物体沿轴线漂移，可反转
const R := 0.95
const SPEED := 4.0
var ex: SigExpr
var rv: SigExpr
var on := false
var back := false
var segs: Array = []
var pool: Array = []
var mt: ShaderMaterial
var ring: MeshInstance3D

func setup() -> void:
	ex = expr(); rv = SigExpr.new(d.get("rev", ""))
	if not w.visuals: return
	mt = ShaderMaterial.new(); mt.shader = load("res://shaders/funnel.gdshader")
	var m := MB.new()
	m.torus(0.88, 0.09, Vector3(0, 0.05, 0), Color(0.24, 0.26, 0.3))
	m.torus(0.78, 0.03, Vector3(0, 0.1, 0), Color(0.4, 0.75, 1.0), 1.0)
	m.cyl(0.5, 0.2, 0.2, Vector3(0, 0.05, 0), Color(0.5, 0.53, 0.58))
	for i in 3:
		m.box(Vector3(0.12, 0.06, 0.8), Vector3(sin(TAU * i / 3) * 0.45, 0.1, cos(TAU * i / 3) * 0.45), Color(0.6, 0.63, 0.7), 0.0, 0.02, Basis(Vector3.UP, TAU * i / 3))
	ring = m.inst(self)
	ring.transform = Transform3D(MB.basis_to(Vector3(d.dir)), LevelData.center(d.cell) - Vector3(d.dir))

func tick(_dt: float) -> void:
	on = ex.eval(w.sig)
	back = rv.eval(w.sig, false)
	segs = []
	if not on: return
	var o := LevelData.center(d.cell) - Vector3(d.dir) * 0.97
	segs = w.trace(o, Vector3(d.dir), 120.0, World.SOLID | World.DOOR).segs
	for p in w.players:
		if p.is_local and p.alive:
			var f := at(p.center(), R)
			if f: p.funnel = f
	if w.authority:
		for b in w.objs:
			if b.alive and b.holder < 0:
				var f := at(b.global_position, R)
				if f: b.funnel = f

func at(p: Vector3, r: float) -> Dictionary:
	for s in segs:
		var a: Vector3 = s[0]; var b: Vector3 = s[1]
		var l := a.distance_to(b)
		if l < 0.05: continue
		var u := (b - a) / l
		var t := (p - a).dot(u)
		if t < -0.3 or t > l + 0.3: continue
		var c := a + u * t
		if c.distance_to(p) <= r:
			return {"v": u * (-SPEED if back else SPEED), "off": c - p, "axis": u}
	return {}

func frame(dt: float) -> void:
	mt.set_shader_parameter("col", Color(1.0, 0.55, 0.15) if back else Color(0.25, 0.6, 1.0))
	mt.set_shader_parameter("dirn", -1.0 if back else 1.0)
	if on: ring.rotate_object_local(Vector3.UP, dt * (-2.5 if back else 2.5))
	while pool.size() < segs.size():
		var mi := MeshInstance3D.new()
		mi.mesh = BeamMesh.tube_mesh(); mi.material_override = mt
		add_child(mi); pool.append(mi)
	for i in pool.size():
		pool[i].visible = i < segs.size()
		if i < segs.size():
			BeamMesh.place(pool[i], segs[i][0], segs[i][1], R)
