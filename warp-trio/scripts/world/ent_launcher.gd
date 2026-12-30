class_name ELauncher
extends Ent
## 高能光球发射器 (主机模拟, w.orbs 同步)
const SPEED := 7.0
const LIFE := 10.0
var ex: SigExpr
var org: Vector3
var wait := 0.6
var vis: Node3D
var mat: ShaderMaterial

func setup() -> void:
	ex = expr()
	var dv := Vector3(d.dir)
	org = LevelData.center(d.cell) - dv * 0.9
	if not w.visuals: return
	var m := MB.new()
	m.cyl(0.5, 0.42, 0.2, Vector3.ZERO, Color(0.2, 0.22, 0.26))
	m.torus(0.34, 0.06, Vector3(0, 0.12, 0), Color(1.0, 0.75, 0.2), 0.8)
	m.inst(self).transform = Transform3D(MB.basis_to(dv), org)
	vis = Node3D.new(); add_child(vis)
	mat = MB.new_mat(Color(1.0, 0.8, 0.3), 1.0)
	MB.new().ball(0.2, Vector3.ZERO, Color.WHITE, 1.0).inst(vis, mat)
	var g := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.6, 1.6)
	g.mesh = q; g.material_override = BeamMesh.mat("res://shaders/glow.gdshader", Color(1.0, 0.65, 0.2)); vis.add_child(g)
	vis.visible = false

func tick(dt: float) -> void:
	if w.authority:
		if not w.orbs.has(id):
			if ex.eval(w.sig) and not _caught():
				wait -= dt
				if wait <= 0.0:
					w.orbs[id] = {"p": org + Vector3(d.dir) * 0.5, "v": Vector3(d.dir) * SPEED, "t": float(d.get("life", LIFE))}
					w.event.emit("orb", [org])
		else:
			_move(w.orbs[id], dt)
	if w.orbs.has(id):
		var o: Dictionary = w.orbs[id]
		if not w.authority: o.p += o.v * dt
		for p in w.players:
			if p.is_local and p.alive:
				var c := Geometry3D.get_closest_point_to_segment(o.p, p.global_position + Vector3(0, 0.3, 0), p.global_position + Vector3(0, 1.4, 0))
				if c.distance_to(o.p) < 0.5: p.hurt(1000.0, "orb")

func _caught() -> bool:
	for e in w.ents:
		if e is EOrbCatcher and e.src == id: return true
	return false

func _move(o: Dictionary, dt: float) -> void:
	o.t -= dt
	if o.t <= 0.0:
		w.orbs.erase(id); wait = 1.0
		w.event.emit("orb_die", [o.p]); return
	var left := SPEED * dt
	for i in 6:
		var dir: Vector3 = o.v.normalized()
		var hit := w.ray(o.p, o.p + dir * (left + 0.2), World.SOLID | World.GLASS | World.DOOR | World.BRIDGE | World.OBJ | World.GRATE)
		var pc := w.cross(o.p, o.p + dir * (left + 0.02) if not hit else hit.position + dir * 0.05)
		if pc and pc.point.distance_to(o.p) <= left + 0.21:
			var p: PortalGate = pc.p
			left -= pc.point.distance_to(o.p)
			o.p = p.link * pc.point + p.other.normal() * 0.02
			o.v = p.link.basis * o.v
			w.event.emit("pass", [o.p])
			if left <= 0.0: return
			continue
		if not hit:
			o.p += dir * left
			return
		if hit.collider.has_meta("orb"):
			var c: EOrbCatcher = hit.collider.get_meta("orb")
			if c.src == "":
				c.src = id
				w.orbs.erase(id)
				w.event.emit("orb_catch", [o.p])
				return
		var go: float = maxf(0.0, o.p.distance_to(hit.position) - 0.2)
		o.p += dir * minf(go, left)
		left -= go
		o.v = o.v.bounce(hit.normal).normalized() * SPEED
		if hit.collider is PhysObj and not hit.collider.freeze: hit.collider.apply_central_impulse(-hit.normal * 2.0)
		w.event.emit("bounce", [o.p])
		if left <= 0.0: return

func frame(dt: float) -> void:
	vis.visible = w.orbs.has(id)
	if vis.visible:
		var t: Vector3 = w.orbs[id].p + w.orbs[id].v * Engine.get_physics_interpolation_fraction() / 60.0
		vis.global_position = t
		var l: float = w.orbs[id].t
		vis.scale = Vector3.ONE * (1.0 + 0.15 * sin(w.time * 20.0)) * (1.0 if l > 2.0 else 0.6 + 0.2 * l)
		mat.set_shader_parameter("tint", Color(1.0, 0.8, 0.3) if l > 2.5 else Color(1.0, 0.3, 0.15))
