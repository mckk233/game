class_name ECrusher
extends Ent
## 碾压机：周期落下
var ex: SigExpr
var ph := 0.0
var bd: AnimatableBody3D
var top: float
var drop: float
var y := 0.0
var rod: MeshInstance3D

func setup() -> void:
	ex = expr()
	ph = float(d.get("phase", 0.0))
	drop = float(d.get("drop", 2)) * 2.0 - 0.9
	top = d.pos.y + float(d.get("drop", 2)) * 2.0 - 0.45
	bd = body(World.DOOR, Vector3(1.9, 0.8, 1.9), Vector3(d.pos.x, top, d.pos.z), Basis.IDENTITY, true)
	bd.sync_to_physics = true
	if not w.visuals: return
	var m := MB.new()
	m.box(Vector3(1.9, 0.55, 1.9), Vector3(0, 0.12, 0), Color(0.4, 0.42, 0.46), 0, 0.06)
	m.box(Vector3(1.94, 0.12, 1.94), Vector3(0, 0.05, 0), Color(0.95, 0.7, 0.1), 0.2, 0.02)
	for i in 5:
		for j in 5:
			m.cyl(0.12, 0.0, 0.26, Vector3(-0.72 + i * 0.36, -0.28, -0.72 + j * 0.36), Color(0.7, 0.72, 0.76), 0, Basis(Vector3.RIGHT, PI), 6, false)
	m.inst(bd)
	rod = MB.new().cyl(0.25, 0.25, 1.0, Vector3(0, 0.5, 0), Color(0.6, 0.62, 0.66)).inst(self)

func tick(dt: float) -> void:
	var per: float = d.get("period", 3.0)
	if ex.eval(w.sig): ph = fmod(ph + dt / per, 1.0)
	elif ph > 0.0: ph = minf(ph + dt / per, 1.0); ph = 0.0 if ph >= 1.0 else ph
	var py := y
	# 0~.12 砸下  .12~.3 停  .3~.75 抬起  其余等待
	if ph < 0.12: y = pow(ph / 0.12, 2.0)
	elif ph < 0.3: y = 1.0
	elif ph < 0.75: y = 1.0 - (ph - 0.3) / 0.45
	else: y = 0.0
	if y == 1.0 and py < 1.0: w.event.emit("slam", [d.pos])
	bd.position.y = top - drop * y
	if y > py + 0.0001:
		for p in w.players:
			if p.is_local and p.alive:
				var r: Vector3 = p.global_position - d.pos
				if absf(r.x) < 1.15 and absf(r.z) < 1.15 and p.global_position.y + 1.7 > bd.position.y - 0.5 and p.global_position.y < bd.position.y:
					p.hurt(1000.0, "crush")

func frame(_dt: float) -> void:
	rod.position = Vector3(d.pos.x, bd.position.y, d.pos.z)
	rod.scale.y = maxf(top + 0.45 - bd.position.y, 0.05)

func save_state(): return ph
func load_state(s) -> void: ph = s
