class_name EPlatform
extends Ent
## 移动平台：信号为真去 to，为假回起点；loop=持续往返
var ex: SigExpr
var t := 0.0
var bd: AnimatableBody3D
var a: Vector3
var b: Vector3
var lenn := 1.0
var pause := 0.0
var fwd := true
var sz: Vector2
var lamps: Array = []

func setup() -> void:
	ex = expr()
	sz = d.get("size", Vector2(1, 1))
	var o := Vector3(sz.x - 1, 0, sz.y - 1) - Vector3(0, 0.151, 0)
	a = d.pos + o; b = d.to + o
	lenn = maxf(a.distance_to(b), 0.01)
	bd = body(World.DOOR, Vector3(sz.x * 2.0 - 0.06, 0.3, sz.y * 2.0 - 0.06), a, Basis.IDENTITY, true)
	bd.sync_to_physics = true
	if not w.visuals: return
	var m := MB.new()
	m.box(Vector3(sz.x * 2.0 - 0.06, 0.24, sz.y * 2.0 - 0.06), Vector3(0, 0.03, 0), Color(0.3, 0.33, 0.38), 0, 0.05)
	m.box(Vector3(sz.x * 2.0 - 0.3, 0.02, sz.y * 2.0 - 0.3), Vector3(0, 0.145, 0), Color(0.8, 0.83, 0.88), 0, 0.005)
	m.box(Vector3(sz.x * 1.2, 0.1, sz.y * 1.2), Vector3(0, -0.13, 0), Color(0.3, 0.75, 1.0), 0.9, 0.02)
	m.inst(bd)
	var ls := Tags.leafs(w, ex)
	for i in ls.size():
		var l := tag(ls[i], Vector3((i - (ls.size() - 1) * 0.5) * 0.5, 0.165, 0), Basis(Vector3.RIGHT, -PI / 2), 0.45)
		l.reparent(bd, false)
		lamps.append(l)

func tick(dt: float) -> void:
	var v := ex.eval(w.sig)
	var sp: float = d.get("speed", 2.5) / lenn
	if d.get("loop", false):
		if v:
			if pause > 0.0: pause -= dt
			else:
				t = move_toward(t, 1.0 if fwd else 0.0, sp * dt)
				if t == (1.0 if fwd else 0.0):
					fwd = not fwd; pause = d.get("wait", 1.5)
	else:
		t = move_toward(t, 1.0 if v else 0.0, sp * dt)
	bd.position = a.lerp(b, t)

func frame(_dt: float) -> void:
	Lamp.update(w, lamps)

func save_state(): return [t, fwd, pause]
func load_state(s) -> void: t = s[0]; fwd = s[1]; pause = s[2]
