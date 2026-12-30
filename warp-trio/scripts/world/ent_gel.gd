class_name EGel
extends Ent
## 凝胶喷口 blue弹跳 orange加速 white可开门 water清洗
const KN := {"blue": 1, "orange": 2, "white": 3, "water": 4}
var ex: SigExpr
var on := false
var kind := 1
var blobs: Array = []     # [pos, vel, age]
var cd := 0.0
var mm: MultiMeshInstance3D
var org: Vector3

func setup() -> void:
	ex = expr(); kind = KN[d.kind]
	var dv := Vector3(d.dir)
	org = LevelData.center(d.cell) - dv * 0.7
	if not w.visuals: return
	var m := MB.new()
	m.cyl(0.42, 0.46, 0.5, Vector3(0, -0.1, 0), Color(0.75, 0.78, 0.82))
	m.cyl(0.46, 0.46, 0.12, Vector3(0, 0.16, 0), Color(0.22, 0.24, 0.28))
	var c: Color = Pal.GEL[kind]
	m.torus(0.40, 0.05, Vector3(0, 0.2, 0), c, 0.7)
	m.cyl(0.34, 0.34, 0.04, Vector3(0, 0.2, 0), c, 0.6)
	m.inst(self).transform = Transform3D(MB.basis_to(dv), org)
	mm = MultiMeshInstance3D.new()
	mm.multimesh = MultiMesh.new()
	mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mm.multimesh.mesh = MB.new().ball(0.17, Vector3.ZERO, Color.WHITE, 0.15, Vector3.ONE, 10).mesh()
	mm.multimesh.instance_count = 60
	mm.material_override = MB.new_mat(c)
	mm.custom_aabb = AABB(Vector3(-100, -50, -100), Vector3(200, 100, 200))
	add_child(mm)

func tick(dt: float) -> void:
	on = ex.eval(w.sig)
	cd -= dt
	if on and cd <= 0.0 and blobs.size() < 58:
		cd = 0.13
		var dv := Vector3(d.dir)
		blobs.append([org + dv * 0.35, dv * float(d.get("speed", 4.0)), 0.0])
	var i := 0
	while i < blobs.size():
		if _step(blobs[i], dt): blobs.remove_at(i)
		else: i += 1

func _step(b: Array, dt: float) -> bool:
	b[2] += dt
	if b[2] > 9.0: return true
	var fl := {}
	for e in w.ents:
		if e is EFunnel and e.on:
			fl = e.at(b[0], EFunnel.R)
			if fl: break
	if fl:
		b[1] = b[1].lerp(fl.v * 1.4 + fl.off * 3.0, minf(1.0, dt * 8.0))
	else:
		b[1].y = maxf(b[1].y - World.GRAV * dt, -30.0)
	var to: Vector3 = b[0] + b[1] * dt
	var hit := w.ray(b[0], to, World.SOLID | World.GLASS | World.DOOR | World.OBJ | World.BRIDGE)
	var pc := w.cross(b[0], hit.position + b[1].normalized() * 0.05 if hit else to, 0.05)
	if pc:
		var p: PortalGate = pc.p
		b[0] = p.link * pc.point + p.other.normal() * 0.05
		b[1] = p.link.basis * b[1]
		return false
	if hit:
		if w.authority:
			if hit.collider is PhysObj: hit.collider.set_coat(0 if kind == 4 else kind)
			elif hit.collider == w.bodies[World.SOLID]: w.splat(hit.position, hit.normal, kind)
		if randf() < 0.25: w.event.emit("splat", [hit.position, kind])
		return true
	b[0] = to
	return w.in_goo(to)

func frame(_dt: float) -> void:
	var n := mini(blobs.size(), 60)
	mm.multimesh.visible_instance_count = n
	var f := Engine.get_physics_interpolation_fraction() / 60.0
	for i in n:
		var v: Vector3 = blobs[i][1]
		var s := 0.8 + 0.4 * absf(sin(blobs[i][2] * 9.0 + i))
		var bs := MB.basis_to(v if v.length() > 0.1 else Vector3.DOWN)
		mm.multimesh.set_instance_transform(i, Transform3D(Basis(bs.x * s, bs.y * (1.0 + v.length() * 0.03), bs.z * s), blobs[i][0] + v * f))
