class_name EPlate
extends Ent
## 弹射板：把玩家/方块精确抛到目标点
var cool := {}
var arm: MeshInstance3D
var kick := 0.0

static func ballistic(a: Vector3, b: Vector3, apex: float) -> Array:
	var g := World.GRAV
	var h := maxf(a.y, b.y) + apex
	var vy := sqrt(2.0 * g * (h - a.y))
	var t := vy / g + sqrt(2.0 * (h - b.y) / g)
	var v := (b - a) / t; v.y = vy
	return [v, t]

func setup() -> void:
	position = d.pos
	if not w.visuals: return
	var dv: Vector3 = (d.target - d.pos) * Vector3(1, 0, 1)
	if dv.length() < 0.1: dv = Vector3.FORWARD
	var b := MB.basis_z(dv)
	var m := MB.new()
	m.box(Vector3(1.8, 0.05, 1.8), Vector3(0, 0.02, 0), Color(0.18, 0.2, 0.24))
	m.inst(self).basis = b
	var k := MB.new()
	k.box(Vector3(1.4, 0.06, 1.4), Vector3(0, 0.07, 0), Color(0.82, 0.85, 0.9), 0, 0.03)
	for i in 3:
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.5, 0.02, 0.1), Vector3(s * 0.16, 0.105, -0.35 + i * 0.35), Color(0.2, 0.75, 1.0), 1.0, 0.005, Basis(Vector3.UP, s * 0.7))
	arm = k.inst(self); arm.basis = b

func tick(dt: float) -> void:
	kick = move_toward(kick, 0.0, dt * 2.0)
	for k in cool.keys():
		cool[k] -= dt
		if cool[k] <= 0.0: cool.erase(k)
	for p in w.players:
		if not p.is_local or not p.alive or cool.has(p): continue
		var r: Vector3 = p.global_position - position
		if absf(r.y) < 0.3 and absf(r.x) < 0.8 and absf(r.z) < 0.8 and p.vel.y < 3.0:
			cool[p] = 0.4; kick = 1.0
			var s := ballistic(p.global_position, d.target + Vector3(0, 0.02, 0), d.apex)
			p.launch(s[0], s[1])
			w.event.emit("plate", [position])
	if w.authority:
		for o in w.objs:
			if not o.alive or o.holder >= 0 or cool.has(o): continue
			var r: Vector3 = o.global_position - position
			if r.y < 0.75 and r.y > 0.0 and absf(r.x) < 0.8 and absf(r.z) < 0.8:
				cool[o] = 0.4; kick = 1.0
				var s := ballistic(o.global_position, d.target + Vector3(0, 0.42, 0), d.apex)
				o.linear_velocity = s[0]; o.angular_velocity = Vector3.ZERO
				o.fly = s[1]
				w.event.emit("plate", [position])

func frame(_dt: float) -> void:
	arm.position.y = kick * 0.5
	arm.rotation.x = 0.0
