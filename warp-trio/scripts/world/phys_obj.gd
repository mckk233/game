class_name PhysObj
extends RigidBody3D
## 可搬运物体 cube/comp/prism/ball/turret
const HALF := 0.4
var w: World
var id := ""
var idx := 0
var kind := "cube"
var ex: SigExpr
var home := Vector3.ZERO
var yaw0 := 0.0
var holder := -1
var alive := true
var dead_t := 0.0
var coat := 0
var lit_t := -9.0
var burn := 0.0
var burnt := 0.0
var fly := 0.0
var funnel := {}
var prev := Vector3.ZERO
var pvel := Vector3.ZERO
var broken := false          # 炮塔已失效
var tip := 0.0
var target := -1
var aim_t := 0.0
var fire_cd := 0.0
var local_sim := 0.0         # 客机: 松手后短暂本地预测
var net_xf := Transform3D.IDENTITY
var net_has := false
var vis: Node3D
var ghost: Node3D
var tele := 0                # 穿门计数(插值用)
var laser: MeshInstance3D
var coatm: ShaderMaterial

func _ready() -> void:
	collision_layer = World.OBJ
	collision_mask = World.SOLID | World.GLASS | World.GRATE | World.OBJ | World.BRIDGE | World.DOOR
	continuous_cd = true
	can_sleep = false
	gravity_scale = 0.0
	custom_integrator = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE; angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0; angular_damp = 1.0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	mass = 5.0
	var cs := CollisionShape3D.new()
	if kind == "ball":
		var s := SphereShape3D.new(); s.radius = HALF; cs.shape = s
		linear_damp = 0.35; angular_damp = 0.5
	elif kind == "turret":
		var s := CylinderShape3D.new(); s.radius = 0.26; s.height = 1.2; cs.shape = s
		cs.position = Vector3(0, 0.6, 0)
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = Vector3(0, 0.35, 0)
	else:
		var s := BoxShape3D.new(); s.size = Vector3.ONE * HALF * 2.0; s.margin = 0.02; cs.shape = s
	if kind == "prism":
		axis_lock_angular_x = true; axis_lock_angular_z = true
	add_child(cs)
	_mat()
	if w.visuals:
		vis = ObjVis.make(kind); add_child(vis)
		ghost = ObjVis.make(kind); add_child(ghost); ghost.top_level = true; ghost.visible = false
		if kind == "turret":
			laser = MeshInstance3D.new(); laser.mesh = BeamMesh.cross_mesh()
			laser.material_override = BeamMesh.mat("res://shaders/laser.gdshader", Color(1.0, 0.1, 0.1))
			add_child(laser); laser.top_level = true

func _mat() -> void:
	var m := PhysicsMaterial.new()
	m.friction = 0.02 if coat == 2 else (0.6 if kind != "ball" else 0.8)
	m.bounce = 0.0
	physics_material_override = m

func set_coat(k: int) -> void:
	if coat == k: return
	coat = k; _mat()
	if vis: ObjVis.coat(vis, k)

func mid() -> Vector3:
	return global_position + (global_basis.y * 0.6 if kind == "turret" else Vector3.ZERO)

func prism_dir() -> Vector3:
	var f := -global_basis.z
	return f.normalized()

func reset(first := false) -> void:
	alive = ex.eval(w.sig) if first else true
	broken = false; burnt = 0.0; tip = 0.0; holder = -1; coat = 0; tele += 1
	_mat()
	if vis: ObjVis.coat(vis, 0)
	freeze = not w.authority or not alive
	_put(Transform3D(Basis(Vector3.UP, yaw0), home if alive else home - Vector3(0, 200, 0)))
	linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO
	prev = mid()

func _put(t: Transform3D) -> void:
	global_transform = t
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)

func destroy(why: String) -> void:
	## 主机
	if not alive: return
	alive = false
	dead_t = 1.2 if kind != "turret" else 1e9
	if holder >= 0: w.players[holder].holding = null
	holder = -1
	w.event.emit("obj_die", [idx, global_position, why])
	freeze = true
	_put(Transform3D(Basis.IDENTITY, home - Vector3(0, 200, 0)))
	prev = mid()

func hold_pose(t: Transform3D) -> void:
	freeze = true
	_put(t)

func tick(dt: float) -> void:
	if not w.authority:
		_client(dt); return
	if not alive:
		if ex.eval(w.sig):
			dead_t -= dt
			if dead_t <= 0.0:
				reset(); w.event.emit("obj_spawn", [idx, home])
		return
	collision_layer = World.HELD if holder >= 0 else World.OBJ
	var m := mid()
	if holder >= 0:
		var p = w.players[holder]
		hold_pose(p.hold_xf)
		prev = mid()
		if kind == "turret": _turret(dt)
		_burncheck(dt)
		return
	if freeze: freeze = false
	# 穿门
	var pc := w.cross(prev, m, 0.08)
	if pc:
		var g: PortalGate = pc.p
		_teleport(g, m)
		m = mid()
	prev = m
	# 力
	var v := linear_velocity
	if funnel:
		var f := funnel
		v = v.lerp(f.v + f.off * 4.0, minf(1.0, dt * 6.0))
		if kind != "prism": angular_velocity = angular_velocity.lerp(Vector3(0.3, 0.5, 0.2), dt * 2.0)
		funnel = {}
	else:
		v.y -= World.GRAV * dt
	fly = maxf(fly - dt, 0.0)
	# 凝胶地面弹跳
	if pvel.y < -3.0 and v.y > pvel.y + 2.0:
		var gr := w.ray(m, m - Vector3(0, 0.75, 0), World.SOLID)
		if gr and (w.gel_at(gr.position, gr.normal) == 1 or coat == 1):
			v = Vector3(pvel.x, maxf(-pvel.y * 0.97, 8.0 if coat != 1 else 5.0), pvel.z)
			w.event.emit("boing", [m])
	if v.length() > 34.0: v = v.normalized() * 34.0
	linear_velocity = v
	pvel = v
	if w.in_goo(m) or m.y < -20.0:
		destroy("goo"); return
	if kind == "turret": _turret(dt)
	_burncheck(dt)

func _burncheck(dt: float) -> void:
	if kind == "turret" and burn > 0.0:
		burn -= dt; burnt += dt
		if burnt > 0.7: destroy("burn")

func _teleport(g: PortalGate, m: Vector3) -> void:
	var nm := g.link * m
	var l: Vector3 = g.other.inv * nm
	var lim := Vector2(PortalGate.HW - HALF - 0.02, PortalGate.HH - HALF - 0.02)
	if kind == "turret": lim = Vector2(0.3, 0.35)
	l.x = clampf(l.x, -lim.x, lim.x); l.y = clampf(l.y, -lim.y, lim.y); l.z = maxf(l.z, 0.02)
	nm = g.other.xf * l
	var v := g.link.basis * linear_velocity
	var n := g.other.normal()
	var vn := v.dot(n)
	var need := 5.0 if n.y > 0.7 else 1.5
	if vn < need: v += n * (need - vn)
	var b := (g.link.basis * global_basis).orthonormalized()
	if kind == "prism":
		var f := g.link.basis * -global_basis.z
		if Vector2(f.x, f.z).length() > 0.3: b = Basis(Vector3.UP, atan2(-f.x, -f.z))
		else: b = global_basis
	var o := nm - (b.y * 0.6 if kind == "turret" else Vector3.ZERO)
	_put(Transform3D(b, o))
	linear_velocity = v
	angular_velocity = g.link.basis * angular_velocity
	pvel = v
	tele += 1
	w.event.emit("pass", [nm])

# -------- 炮塔 --------
func _turret(dt: float) -> void:
	if broken: target = -1; return
	if holder < 0 and global_basis.y.y < 0.75:
		tip += dt
		if tip > 0.35:
			broken = true; target = -1
			w.event.emit("turret_off", [idx, global_position])
			return
	else: tip = 0.0
	_aim(dt)

func _aim(dt: float) -> void:
	var eye := global_position + global_basis.y * 0.85
	var fw := -global_basis.z
	var best := -1; var bd := 26.0
	if holder < 0 and not broken and alive:
		for p in w.players:
			if not p.alive: continue
			var to: Vector3 = p.global_position + Vector3(0, 1.0, 0) - eye
			var l := to.length()
			if l > bd or to.normalized().dot(fw) < 0.62: continue
			var hit := w.ray(eye, eye + to, World.SOLID | World.DOOR | World.OBJ | World.HELD | World.BRIDGE, [get_rid()])
			if hit: continue
			bd = l; best = p.who
	if best != target:
		target = best; aim_t = 0.0
		if best >= 0: w.event.emit("turret_see", [idx, eye])
	if target >= 0:
		aim_t += dt
		if aim_t > 0.6:
			fire_cd -= dt
			if fire_cd <= 0.0:
				fire_cd = 0.12
				var p = w.players[target]
				w.event.emit("shot", [eye, p.global_position + Vector3(0, 1.0, 0)])
				if p.is_local:
					p.hurt(7.0, "turret")
					p.vel += (p.global_position - global_position).normalized() * Vector3(0.5, 0, 0.5)

# -------- 客机 --------
func _client(dt: float) -> void:
	if not alive: return
	collision_layer = World.HELD if holder >= 0 else World.OBJ
	if holder >= 0:
		hold_pose(w.players[holder].hold_xf)
		local_sim = 0.0
	elif local_sim > 0.0:
		local_sim -= dt
		if freeze: freeze = false
		var pc := w.cross(prev, mid(), 0.08)
		if pc: _teleport(pc.p, mid())
		linear_velocity.y -= World.GRAV * dt
		if local_sim <= 0.0: freeze = true
	elif net_has:
		var t := net_xf
		if global_position.distance_to(t.origin) < 2.5:
			t = Transform3D(Basis(global_basis.get_rotation_quaternion().slerp(net_xf.basis.get_rotation_quaternion(), 0.45)), global_position.lerp(net_xf.origin, 0.45))
		hold_pose(t)
	prev = mid()
	if kind == "turret" and not broken: _aim(dt)

func _process(dt: float) -> void:
	if vis == null: return
	ObjVis.update(vis, self, dt)
	# 穿门残影
	var show := false
	if alive:
		for p in w.portals:
			if not p.open: continue
			var l: Vector3 = p.inv * mid()
			if absf(l.z) < 0.75 and absf(l.x) < 0.9 and absf(l.y) < 1.3:
				ghost.global_transform = p.link * vis.global_transform
				show = true; break
	ghost.visible = show
	if laser:
		laser.visible = alive and not broken and holder < 0
		if laser.visible:
			var eye := global_position + global_basis.y * 0.85 - global_basis.z * 0.2
			var e := eye - global_basis.z * 24.0
			if target >= 0: e = w.players[target].global_position + Vector3(0, 1.1, 0)
			BeamMesh.place(laser, eye, e, 0.02)
