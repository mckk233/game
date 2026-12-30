class_name ELaser
extends Ent
## 热能激光：可被折射方块转向、穿门、触发接收器/中继，灼伤玩家，烧毁炮塔
const HGT := 0.4
var ex: SigExpr
var origin: Vector3
var segs: Array = []
var on := false
var pool: Array = []
var dot: Array = []
var hits: Array = []
var hum := 0.0

func setup() -> void:
	ex = expr()
	var dv := Vector3(d.dir)
	origin = LevelData.center(d.cell) - dv * 0.95
	if d.dir.y == 0: origin.y = d.cell.y * 2.0 + float(d.get("h", HGT))
	if not w.visuals: return
	var b := MB.basis_to(dv)
	var m := MB.new()
	m.cyl(0.36, 0.30, 0.14, Vector3(0, 0.02, 0), Color(0.2, 0.22, 0.26))
	m.cyl(0.2, 0.12, 0.2, Vector3(0, 0.16, 0), Color(0.62, 0.65, 0.7))
	m.torus(0.13, 0.03, Vector3(0, 0.24, 0), Color(1, 0.25, 0.15), 1.0)
	var mi := m.inst(self)
	mi.transform = Transform3D(b, origin)

func tick(dt: float) -> void:
	on = ex.eval(w.sig)
	segs = []; hits = []
	if on:
		_cast(origin + Vector3(d.dir) * 0.25, Vector3(d.dir), [], 0)
		_burn(dt)

func _cast(from: Vector3, dir: Vector3, seen: Array, depth: int) -> void:
	var excl := []
	if not seen.is_empty(): excl.append(seen[-1].get_rid())
	var r := w.trace(from, dir, 120.0, World.SOLID | World.DOOR | World.OBJ | World.HELD, excl)
	segs.append_array(r.segs)
	hits.append(r.end)
	var c = r.hit.get("collider") if r.hit else null
	if c == null: return
	if c is PhysObj:
		c.lit_t = w.time
		if c.kind == "prism" and depth < 8 and not seen.has(c):
			segs[-1][1] = c.global_position
			hits.pop_back()
			_cast(c.global_position, c.prism_dir(), seen + [c], depth + 1)
		elif c.kind == "turret":
			c.burn = 0.25
	elif c.has_meta("lit"):
		c.get_meta("lit").lit_t = w.time

func _burn(dt: float) -> void:
	for e in w.ents:
		if e is ERelay:
			for s in segs:
				if Geometry3D.get_closest_point_to_segment(e.core, s[0], s[1]).distance_to(e.core) < 0.36:
					e.lit_t = w.time
	for p in w.players:
		if not p.is_local or not p.alive: continue
		for s in segs:
			var pr := Geometry3D.get_closest_points_between_segments(p.global_position + Vector3(0, 0.3, 0), p.global_position + Vector3(0, 1.4, 0), s[0], s[1])
			if pr[0].distance_to(pr[1]) < 0.4:
				var away: Vector3 = (pr[0] - pr[1]) * Vector3(1, 0, 1)
				if away.length() < 0.02: away = Vector3(s[1] - s[0]).cross(Vector3.UP)
				p.hurt(60.0 * dt, "laser")
				p.vel += away.normalized() * 25.0 * dt
				break

func frame(_dt: float) -> void:
	var mt := BeamMesh.mat("res://shaders/laser.gdshader", Color(1.0, 0.12, 0.08))
	while pool.size() < segs.size():
		var mi := MeshInstance3D.new()
		mi.mesh = BeamMesh.cross_mesh(); mi.material_override = mt
		add_child(mi); pool.append(mi)
	for i in pool.size():
		pool[i].visible = i < segs.size()
		if i < segs.size(): BeamMesh.place(pool[i], segs[i][0], segs[i][1], 0.09)
	while dot.size() < hits.size():
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(0.7, 0.7)
		mi.mesh = q; mi.material_override = BeamMesh.mat("res://shaders/glow.gdshader", Color(1.0, 0.35, 0.15))
		add_child(mi); dot.append(mi)
	for i in dot.size():
		dot[i].visible = i < hits.size()
		if i < hits.size(): dot[i].global_position = hits[i]
