class_name Avatar
extends Node3D
## 机器人外观(队友/传送门里看到的自己)
var p: Player
var body: Node3D
var head: Node3D
var gun: Node3D
var legs: Array = []
var ghost: Node3D
var gparts: Array = []
var phase := 0.0
var label: Label3D
var shown_yaw := 0.0
var lean := Vector3.ZERO
static var _m := {}

static func parts(who: int) -> Dictionary:
	if _m.has(who): return _m[who]
	var c: Color = Pal.BODY[who]
	var wht := Color(0.90, 0.92, 0.95); var dk := Color(0.26, 0.28, 0.33)
	var b := MB.new()
	b.ball(0.27, Vector3(0, 0.98, 0), wht, 0, Vector3(1.0, 1.15, 0.85), 20)
	b.torus(0.255, 0.045, Vector3(0, 0.98, 0), c, 0.45, Basis.IDENTITY, 24, 8)
	b.cyl(0.16, 0.13, 0.14, Vector3(0, 0.68, 0), dk)
	b.box(Vector3(0.24, 0.3, 0.14), Vector3(0, 1.02, 0.24), dk, 0, 0.04)
	b.box(Vector3(0.1, 0.12, 0.04), Vector3(0, 1.06, 0.32), c, 1.0, 0.01)
	b.cyl(0.07, 0.07, 0.12, Vector3(0, 1.32, 0), dk)
	for s in [-1.0, 1.0]:
		b.ball(0.085, Vector3(s * 0.3, 1.14, 0), dk, 0, Vector3.ONE, 12)
	var h := MB.new()
	h.ball(0.21, Vector3(0, 0.1, 0), wht, 0, Vector3(1.05, 0.88, 1.0), 20)
	h.ball(0.17, Vector3(0, 0.1, -0.075), Color(0.08, 0.09, 0.12), 0, Vector3(1.0, 0.72, 1.0), 16)
	for s in [-1.0, 1.0]:
		h.ball(0.042, Vector3(s * 0.075, 0.12, -0.225), c, 1.0, Vector3(1, 1.5, 0.6), 10)
	h.cyl(0.012, 0.012, 0.16, Vector3(0.12, 0.33, 0.03), dk, 0, Basis.IDENTITY, 6)
	h.ball(0.03, Vector3(0.12, 0.42, 0.03), c, 1.0, Vector3.ONE, 8)
	var l := MB.new()
	l.cyl(0.055, 0.07, 0.34, Vector3(0, -0.17, 0), dk)
	l.ball(0.07, Vector3(0, -0.34, 0), c, 0.2, Vector3.ONE, 10)
	l.cyl(0.06, 0.05, 0.26, Vector3(0, -0.46, 0), wht)
	l.box(Vector3(0.15, 0.08, 0.26), Vector3(0, -0.6, -0.04), dk, 0, 0.03)
	var r := {"body": b.mesh(), "head": h.mesh(), "leg": l.mesh(), "gun": gun_mesh(who)}
	_m[who] = r
	return r

static func gun_mesh(who: int) -> ArrayMesh:
	var g := MB.new()
	var wht := Color(0.92, 0.94, 0.97); var dk := Color(0.2, 0.22, 0.26)
	var c0: Color = Pal.GATE[who][0]; var c1: Color = Pal.GATE[who][1]
	var fz := MB.basis_to(Vector3.FORWARD)
	g.cyl(0.058, 0.078, 0.17, Vector3(0, 0, -0.045), wht, 0, fz, 18)
	g.cyl(0.066, 0.066, 0.035, Vector3(0, 0, 0.055), dk, 0, fz, 18)
	g.cyl(0.078, 0.05, 0.11, Vector3(0, 0, 0.125), Color(0.62, 0.66, 0.72), 0, fz, 18)
	g.box(Vector3(0.018, 0.012, 0.12), Vector3(0, 0.074, -0.04), c0, 0.8, 0.004)
	g.cyl(0.05, 0.05, 0.22, Vector3(0, 0, -0.22), dk, 0, fz, 14)
	g.torus(0.062, 0.014, Vector3(0, 0, -0.17), c0, 1.0, fz, 18, 6)
	g.torus(0.062, 0.014, Vector3(0, 0, -0.26), c1, 1.0, fz, 18, 6)
	g.ball(0.03, Vector3(0, 0, -0.33), Color(1, 1, 1), 0.9, Vector3.ONE, 8)
	for i in 3:
		var a := TAU * i / 3 + PI / 2
		g.box(Vector3(0.02, 0.02, 0.2), Vector3(cos(a) * 0.085, sin(a) * 0.085, -0.30), dk, 0, 0.006)
	g.box(Vector3(0.05, 0.12, 0.07), Vector3(0, -0.1, 0.09), dk, 0, 0.015)
	return g.mesh()

func _mk(parent: Node3D, m: Mesh, pos: Vector3, layer: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = MB.mat(); mi.position = pos
	mi.layers = layer
	parent.add_child(mi)
	return mi

func _rig(layer: int) -> Array:
	var root := Node3D.new()
	var pt := parts(p.who)
	var b := _mk(root, pt.body, Vector3.ZERO, layer)
	var h := _mk(root, pt.head, Vector3(0, 1.38, 0), layer)
	var l0 := _mk(root, pt.leg, Vector3(-0.11, 0.65, 0), layer)
	var l1 := _mk(root, pt.leg, Vector3(0.11, 0.65, 0), layer)
	var g := _mk(root, pt.gun, Vector3(0.24, 1.08, -0.22), layer)
	return [root, b, h, l0, l1, g]

func setup(pl: Player) -> void:
	p = pl
	var a := _rig(1); body = a[0]; add_child(body); gparts = a
	var g := _rig(1); ghost = g[0]; add_child(ghost); ghost.visible = false
	set_meta("ghost", g)
	label = Label3D.new()
	label.font = Tags.font(); label.font_size = 40; label.pixel_size = 0.0011
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.no_depth_test = true; label.fixed_size = true
	label.outline_size = 10; label.modulate = Pal.BODY[p.who].lerp(Color.WHITE, 0.35)
	label.layers = 1 << 7
	add_child(label)

func set_self(me: bool) -> void:
	## 自己的身体只在传送门视角中可见(层8)
	var l := (1 << 8) if me else 1
	for a in [gparts, get_meta("ghost")]:
		for i in range(1, 6): a[i].layers = l
	label.visible = not me

func update(dt: float, f: float) -> void:
	visible = p.alive
	if not p.alive: return
	var pos := p.global_position
	if p.is_local: pos = p.eye_prev.lerp(p.eye_now, f) - Vector3(0, Player.EYE, 0) if p.cam_off == Vector3.ZERO and not p.lag else p.global_position
	shown_yaw = lerp_angle(shown_yaw, p.yaw, minf(1.0, dt * 14.0)) if absf(angle_difference(shown_yaw, p.yaw)) < 1.5 else p.yaw
	var sp := Vector2(p.vel.x, p.vel.z).length()
	phase += sp * dt * 2.6
	_pose(gparts, Transform3D(Basis(Vector3.UP, shown_yaw), pos), sp)
	var show := false
	for g in p.w.portals:
		if not g.open: continue
		var l := g.inv * (pos + Vector3(0, 0.85, 0))
		if absf(l.z) < 1.1 and absf(l.x) < 0.9 and absf(l.y) < 1.4:
			_pose(get_meta("ghost"), g.link * Transform3D(Basis(Vector3.UP, shown_yaw), pos), sp)
			show = true; break
	ghost.visible = show
	label.global_position = pos + Vector3(0, 2.0, 0)

func _pose(a: Array, t: Transform3D, sp: float) -> void:
	a[0].global_transform = t
	var amp := clampf(sp / 6.0, 0.0, 1.0)
	var air := 0.0 if p.grounded else 1.0
	a[1].position.y = absf(sin(phase)) * 0.04 * amp
	a[2].position.y = 1.38 + absf(sin(phase)) * 0.03 * amp
	a[2].rotation.x = clampf(p.pitch, -1.0, 1.0) * 0.8
	a[3].rotation.x = sin(phase) * 0.75 * amp * (1.0 - air) + air * 0.5
	a[4].rotation.x = -sin(phase) * 0.75 * amp * (1.0 - air) - air * 0.25
	a[5].rotation.x = clampf(p.pitch, -1.2, 1.2)
	a[5].visible = true
