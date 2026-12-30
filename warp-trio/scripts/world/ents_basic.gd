class_name EDoor
extends Ent
var ex: SigExpr
var amt := 0.0
var col: PhysicsBody3D
var leaf: Array = []
var lamps: Array = []
var on := false

func setup() -> void:
	ex = expr()
	var ax: bool = d.axis == "x"
	var rot := Basis(Vector3.UP, PI / 2) if ax else Basis.IDENTITY
	transform = Transform3D(rot, d.pos + Vector3.UP)
	col = body(World.DOOR, Vector3(2, 2, 0.3), Vector3.ZERO)
	if not w.visuals: return
	var fr := MB.new()
	fr.box(Vector3(0.12, 2, 0.5), Vector3(-0.96, 0, 0), Color(0.16, 0.18, 0.22))
	fr.box(Vector3(0.12, 2, 0.5), Vector3(0.96, 0, 0), Color(0.16, 0.18, 0.22))
	fr.box(Vector3(2, 0.24, 0.52), Vector3(0, 0.9, 0), Color(0.16, 0.18, 0.22))
	fr.inst(self)
	for s in [-1.0, 1.0]:
		var m := MB.new()
		m.box(Vector3(0.9, 1.8, 0.16), Vector3(s * 0.45, -0.08, 0), Color(0.72, 0.76, 0.8), 0.0, 0.05)
		m.box(Vector3(0.10, 1.5, 0.18), Vector3(s * 0.10, -0.08, 0), Color(0.95, 0.65, 0.15), 0.5, 0.02)
		m.box(Vector3(0.5, 0.06, 0.18), Vector3(s * 0.52, 0.35, 0), Color(0.35, 0.38, 0.42))
		m.box(Vector3(0.5, 0.06, 0.18), Vector3(s * 0.52, -0.5, 0), Color(0.35, 0.38, 0.42))
		leaf.append(m.inst(self))
	var ls := Tags.leafs(w, ex)
	for i in ls.size():
		var x := (i - (ls.size() - 1) * 0.5) * 0.28
		for s in [1.0, -1.0]:
			lamps.append(tag(ls[i], Vector3(x * s, 0.9, 0.27 * s), Basis(Vector3.UP, 0.0 if s > 0 else PI), 0.26))

func tick(dt: float) -> void:
	var t := ex.eval(w.sig)
	if t != on:
		on = t
		w.event.emit("door", [t, global_position])
	amt = move_toward(amt, 1.0 if t else 0.0, dt * 2.5)
	col.get_child(0).disabled = amt > 0.4

func frame(_dt: float) -> void:
	var e := smoothstep(0.0, 1.0, amt)
	leaf[0].position.x = -e * 0.86
	leaf[1].position.x = e * 0.86
	leaf[0].visible = amt < 0.99
	leaf[1].visible = amt < 0.99
	Lamp.update(w, lamps)
