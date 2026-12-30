class_name EFlip
extends Ent
var ex: SigExpr
var on := false
var panels: Array = []
var amt := 0.0
var lamps: Array = []

func setup() -> void:
	ex = expr()
	for c in d.cells:
		w.flip_on[[c, -d.dir]] = false
	if not w.visuals: return
	var dv := Vector3(d.dir)
	for c in d.cells:
		var piv := Node3D.new()
		add_child(piv)
		piv.transform = Transform3D(MB.basis_z(dv), LevelData.center(c) - dv * 1.0)
		var m := MB.new()
		m.box(Vector3(1.96, 1.96, 0.05), Vector3(0, 0, 0.01), Color(0.26, 0.28, 0.32), 0.0, 0.02)
		m.box(Vector3(1.86, 1.86, 0.02), Vector3(0, 0, 0.03), Color(0.9, 0.92, 0.95), 0.12, 0.01)
		m.inst(piv).name = "white"
		var k := MB.new()
		k.box(Vector3(1.96, 1.96, 0.05), Vector3(0, 0, 0.01), Color(0.2, 0.21, 0.24), 0.0, 0.02)
		for i in 5:
			k.box(Vector3(2.2, 0.12, 0.012), Vector3(0, -0.8 + i * 0.4, 0.035), Color(0.55, 0.45, 0.12), 0.05, 0.002, Basis.IDENTITY)
		k.inst(piv).name = "black"
		panels.append(piv)
	var ls := Tags.leafs(w, ex)
	for i in ls.size():
		lamps.append(tag(ls[i], panels[0].transform * Vector3(-0.75 + i * 0.3, 0.75, 0.06), panels[0].transform.basis, 0.3))

func tick(dt: float) -> void:
	var v := ex.eval(w.sig)
	amt = move_toward(amt, 1.0 if v else 0.0, dt * 3.0)
	if v != on:
		on = v
		for c in d.cells:
			w.flip_on[[c, -d.dir]] = v
		w.event.emit("flip", [LevelData.center(d.cells[0])])
		w.validate_portals()

func frame(_dt: float) -> void:
	for p in panels:
		var a := smoothstep(0.0, 1.0, amt)
		p.get_node("white").visible = a > 0.5
		p.get_node("black").visible = a <= 0.5
		var s := absf(cos(a * PI))
		p.get_node("white").scale.y = maxf(s, 0.02)
		p.get_node("black").scale.y = maxf(s, 0.02)
	Lamp.update(w, lamps)
