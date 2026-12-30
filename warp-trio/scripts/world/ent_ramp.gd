class_name ERamp
extends Ent
const L := 2.0 * 1.41421356
const T := 0.3
var bd: StaticBody3D
var key := ""

func plane() -> Transform3D:
	var h := Vector3(d.dir)
	var n := (h + Vector3.UP).normalized()
	var up := (Vector3.UP - h).normalized()
	return Transform3D(Basis(up.cross(n), up, n), LevelData.center(d.cell))

func setup() -> void:
	bd = StaticBody3D.new()
	bd.collision_layer = World.SOLID; bd.collision_mask = 0
	bd.set_meta("ramp", id)
	add_child(bd)
	bd.transform = plane()
	_shapes([AABB(Vector3(-1, -L / 2, -T), Vector3(2, L, T))])
	if not w.visuals: return
	var m := MB.new()
	m.box(Vector3(1.98, L, 0.12), Vector3(0, 0, -0.06), Color(0.9, 0.92, 0.95), 0.1, 0.03)
	m.box(Vector3(0.08, L, 0.14), Vector3(-0.95, 0, -0.06), Color(0.25, 0.27, 0.3), 0.0, 0.01)
	m.box(Vector3(0.08, L, 0.14), Vector3(0.95, 0, -0.06), Color(0.25, 0.27, 0.3), 0.0, 0.01)
	m.inst(bd)

func _shapes(a: Array) -> void:
	for c in bd.get_children():
		if c is CollisionShape3D: c.free()
	for b: AABB in a:
		var cs := CollisionShape3D.new(); var s := BoxShape3D.new()
		s.size = b.size; cs.shape = s; cs.position = b.get_center()
		bd.add_child(cs)

func refresh_hole() -> void:
	var open := false
	for p in w.portals:
		if p.open and p.ramp == id: open = true
	var k := str(open)
	if k == key: return
	key = k
	var full := AABB(Vector3(-1, -L / 2, -T), Vector3(2, L, T))
	_shapes(World._cut(full, AABB(Vector3(-0.6, -1.0, -T - 0.1), Vector3(1.2, 2.0, T + 0.2))) if open else [full])
