class_name EField
extends Ent
## fizz 净化场(清门/毁物/挡开门光弹)  death 激光栅(杀人不杀物)
var ex: SigExpr
var on := true
var bd: PhysicsBody3D
var mi: MeshInstance3D
var ctr: Vector3
var h := 1

func setup() -> void:
	ex = expr()
	h = d.get("h", 1)
	ctr = LevelData.center(d.cell) + Vector3(0, h - 1, 0)
	var rot := Basis(Vector3.UP, PI / 2) if d.axis == "x" else (Basis(Vector3.RIGHT, PI / 2) if d.axis == "y" else Basis.IDENTITY)
	if d.kind == "fizz":
		bd = body(World.FIELD, Vector3(2, 2.0 * h, 0.1), ctr, rot)
		bd.set_meta("field", true)
	if not w.visuals: return
	mi = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(2, 2.0 * h)
	mi.mesh = q
	mi.material_override = BeamMesh.mat("res://shaders/fizz.gdshader" if d.kind == "fizz" else "res://shaders/deathfield.gdshader", Color(0.35, 0.85, 1.0) if d.kind == "fizz" else Color(1.0, 0.15, 0.1))
	add_child(mi)
	mi.transform = Transform3D(rot, ctr)
	var m := MB.new()
	var cc := Color(0.2, 0.22, 0.26)
	if d.axis != "y":
		m.box(Vector3(0.1, 2.0 * h, 0.3), Vector3(-0.98, 0, 0), cc)
		m.box(Vector3(0.1, 2.0 * h, 0.3), Vector3(0.98, 0, 0), cc)
	m.inst(self).transform = Transform3D(rot, ctr)

func _in(p: Vector3, grow := 0.0) -> bool:
	var r := p - ctr
	var a := absf(r.x) if d.axis == "x" else (absf(r.y) if d.axis == "y" else absf(r.z))
	var l := absf(r.z) if d.axis == "x" else absf(r.x)
	var v := absf(r.y) if d.axis != "y" else absf(r.z)
	return a < 0.34 + grow and l < 1.05 and v < h + 0.05

func tick(_dt: float) -> void:
	var v := ex.eval(w.sig)
	if v != on:
		on = v
		w.event.emit("field", [on, ctr])
	if bd: bd.get_child(0).disabled = not on
	if not on: return
	for p in w.players:
		if p.is_local and p.alive and (_in(p.center()) or (d.axis == "y" and (_in(p.global_position) or _in(p.eye())))):
			if d.kind == "fizz": p.fizz()
			else: p.hurt(1000.0, "field")
	if d.kind == "fizz" and w.authority:
		for o in w.objs:
			if o.alive and _in(o.global_position): o.destroy("fizz")

func frame(_dt: float) -> void:
	mi.visible = on
