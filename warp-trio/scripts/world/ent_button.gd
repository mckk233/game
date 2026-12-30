class_name EButton
extends Ent
var down := false
var need := 1
var top: MeshInstance3D
var mt: ShaderMaterial
var lab: Label3D
var y := 0.0

func setup() -> void:
	w.reg_sig(id)
	need = d.get("need", 1)
	position = d.pos
	if not w.visuals: return
	var sq: bool = d.kind == "cube"
	var tint: Color = {"any": Color(1.0, 0.28, 0.2), "cube": Color(0.25, 0.6, 1.0), "ball": Color(1.0, 0.65, 0.15)}[d.kind]
	var b := MB.new()
	b.cyl(0.92, 0.82, 0.10, Vector3(0, 0.05, 0), Color(0.18, 0.2, 0.24), 0, Basis.IDENTITY, 28)
	b.torus(0.78, 0.045, Vector3(0, 0.1, 0), Color(0.6, 0.64, 0.7), 0.0)
	b.inst(self)
	var m := MB.new()
	if sq:
		m.box(Vector3(1.05, 0.12, 1.05), Vector3(0, 0.12, 0), Color.WHITE, 0.1, 0.04)
		m.box(Vector3(0.55, 0.02, 0.55), Vector3(0, 0.185, 0), Color(0.5, 0.5, 0.5), 0.3, 0.01)
	elif d.kind == "ball":
		m.cyl(0.62, 0.58, 0.12, Vector3(0, 0.12, 0), Color.WHITE, 0.1, Basis.IDENTITY, 28)
		m.torus(0.34, 0.04, Vector3(0, 0.18, 0), Color(0.5, 0.5, 0.5), 0.3)
	else:
		m.cyl(0.66, 0.6, 0.12, Vector3(0, 0.12, 0), Color.WHITE, 0.1, Basis.IDENTITY, 28)
	mt = MB.new_mat(tint)
	top = m.inst(self, mt)
	if need > 1:
		var l := tag(id, Vector3(0, 0.2, 0.42), Basis(Vector3.RIGHT, -PI / 2), 0.3)
		l.text = "x%d" % need
	lab = tag(id, Vector3(0, 0.195, 0), Basis(Vector3.RIGHT, -PI / 2), 0.62)

func tick(dt: float) -> void:
	if w.authority:
		var n := 0
		if d.kind == "any":
			for p in w.players:
				var r: Vector3 = p.global_position - position
				if p.alive and absf(r.y) < 0.35 and Vector2(r.x, r.z).length() < 0.85: n += 1
		for o in w.objs:
			if not o.alive: continue
			var r: Vector3 = o.global_position - position
			# 落向按钮的物体会被轻轻导向正中
			if o.holder < 0 and o.linear_velocity.y < -1.5 and r.y > 0.3 and r.y < 7.0 and absf(r.x) < 1.35 and absf(r.z) < 1.35:
				var k := minf(1.0, dt * 9.0)
				o.linear_velocity.x = lerpf(o.linear_velocity.x, -r.x * 4.5, k)
				o.linear_velocity.z = lerpf(o.linear_velocity.z, -r.z * 4.5, k)
			if r.y < -0.1 or r.y > 0.95 or absf(r.x) > 0.8 or absf(r.z) > 0.8: continue
			var is_ball: bool = o.kind == "ball"
			if d.kind == "any" or (d.kind == "ball" and is_ball) or (d.kind == "cube" and not is_ball and o.kind != "turret"): n += 1
		w.set_sig(id, n >= need)
	down = w.sig[id]
	y = move_toward(y, -0.08 if down else 0.0, dt * 0.6)

func frame(_dt: float) -> void:
	top.position.y = y
	mt.set_shader_parameter("glow", 0.9 if down else 0.0)
	lab.position.y = 0.197 + y
	lab.modulate = Color(0.1, 0.25, 0.12) if down else Color(1, 1, 1)
