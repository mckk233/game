class_name Player
extends CharacterBody3D
## 角色：移动/跳跃/传送/弹射/凝胶/牵引/持物。本机角色由本机模拟，远端角色由插值驱动。
const R := 0.35
const H := 1.7
const EYE := 1.55
const MID := 0.85
const RUN := 5.5
const RUN_GEL := 13.0
const JUMP := 5.66
const BOUNCE := 11.8

var w: World
var who := 0
var is_local := true
var in_move := Vector2.ZERO      # x右 y前
var in_jump := false             # 按住
var jump_edge := false
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var vel := Vector3.ZERO
var grounded := false
var coyote := 0.0
var jbuf := 0.0
var fly_t := 0.0                 # 弹射板飞行时间(期间无操控)
var funnel := {}
var in_funnel := false
var hp := 100.0
var hurt_t := 9.0
var alive := true
var dead_t := 0.0
var respawn_at := Vector3.ZERO
var face_n := 0               # 出生后第 2 帧自动面朝开阔处
var cps := {}
var holding: PhysObj
var hold_xf := Transform3D.IDENTITY
var hold_yaw := 0.0
var hold_d := 1.5
var hold_rot := 0.0              # 持物时手动旋转(45度一档)
var on_gel := 0
var step_phase := 0.0
var tele := 0
var fizz_cd := 0.0
var deaths := 0
# 摄像机
var cam_off := Vector3.ZERO
var lag := false
var lag_inv := Transform3D.IDENTITY
var lag_gate: PortalGate
var eye_prev := Vector3.ZERO
var eye_now := Vector3.ZERO
var b_prev := Quaternion.IDENTITY
# 远端
var net := {}
var avatar: Node3D

func _ready() -> void:
	collision_layer = World.PLAYER
	collision_mask = World.SOLID | World.GLASS | World.GRATE | World.OBJ | World.BRIDGE | World.DOOR
	var cs := CollisionShape3D.new(); var s := CapsuleShape3D.new()
	s.radius = R; s.height = H; cs.shape = s; cs.position = Vector3(0, H / 2, 0)
	add_child(cs)
	floor_max_angle = deg_to_rad(44.0)
	floor_snap_length = 0.15
	safe_margin = 0.01
	max_slides = 6
	wall_min_slide_angle = 0.0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_UPWARD_VELOCITY

func center() -> Vector3: return global_position + Vector3(0, MID, 0)
func eye() -> Vector3: return global_position + Vector3(0, EYE, 0)
func view_basis() -> Basis: return Basis.from_euler(Vector3(pitch, yaw, roll))
func view_dir() -> Vector3: return -Basis.from_euler(Vector3(pitch, yaw, 0)).z

func spawn(p: Vector3, face := 0.0) -> void:
	global_position = p + Vector3(0, 0.02, 0)
	vel = Vector3.ZERO; velocity = Vector3.ZERO
	yaw = face; pitch = 0.0; roll = 0.0; cam_off = Vector3.ZERO; lag = false
	eye_now = eye(); eye_prev = eye_now; b_prev = view_basis().get_rotation_quaternion()
	fly_t = 0.0; hp = 100.0; alive = true; tele += 1

func _face_open() -> void:
	var best := -1.0; var ex := Vector3.ZERO
	for e in w.ents:
		if e is EExit: ex = (e.d.pos - global_position) * Vector3(1, 0, 1)
	for i in 16:
		var a := TAU * i / 16.0 - PI; var s := 0.0
		for k in [[-0.42, 0.6], [-0.2, 0.9], [0.0, 1.2], [0.2, 0.9], [0.42, 0.6]]:
			var d := Vector3(-sin(a + k[0]), 0, -cos(a + k[0]))
			var h := w.ray(eye(), eye() + d * 22.0, World.SOLID | World.DOOR)
			s += k[1] * (22.0 if h.is_empty() else eye().distance_to(h.position))
		s += 14.0 * Vector3(-sin(a), 0, -cos(a)).dot(ex.normalized())
		if s > best: best = s; yaw = a
	b_prev = view_basis().get_rotation_quaternion()

func hurt(n: float, why: String) -> void:
	if not alive or not is_local: return
	hp -= n; hurt_t = 0.0
	if hp <= 0.0: die(why)
	else: w.event.emit("hurt", [who, n])

func die(why: String) -> void:
	if not alive: return
	alive = false; dead_t = 1.3; hp = 0.0; deaths += 1
	if holding: drop(true)
	vel = Vector3.ZERO
	w.event.emit("die", [who, global_position, why])

func fizz() -> void:
	## 净化场
	if holding: w.event.emit("req_fizz_obj", [who, holding.idx])
	if fizz_cd <= 0.0 and (w.portal(who, 0).active or w.portal(who, 1).active):
		fizz_cd = 0.4
		w.event.emit("req_clear", [who]); w.event.emit("fizz_self", [who])

func launch(v: Vector3, t: float) -> void:
	vel = v; fly_t = t * 0.92; grounded = false; coyote = 0.0
	position.y += 0.05

# ==================== 本机模拟 ====================
func tick(dt: float) -> void:
	eye_prev = eye_now
	b_prev = view_basis().get_rotation_quaternion()
	fizz_cd -= dt
	if not is_local:
		_remote(dt); return
	if not alive:
		dead_t -= dt
		if dead_t <= 0.0:
			spawn(respawn_at, yaw)
			w.event.emit("respawn", [who, global_position])
		return
	face_n += 1
	if face_n == 2 and yaw == 0.0 and pitch == 0.0: _face_open()
	hurt_t += dt
	if hurt_t > 2.0: hp = minf(100.0, hp + 40.0 * dt)
	_move(dt)
	cam_off *= exp(-9.0 * dt)
	if cam_off.length() < 0.004: cam_off = Vector3.ZERO
	roll *= exp(-7.0 * dt)
	if absf(roll) < 0.003: roll = 0.0
	eye_now = eye() + cam_off
	if w.in_goo(global_position + Vector3(0, 0.1, 0)): die("goo"); return
	if global_position.y < -25.0: die("void"); return
	_hold(dt)

func _wish() -> Vector3:
	var m := in_move.limit_length(1.0)
	return Basis(Vector3.UP, yaw) * Vector3(m.x, 0, -m.y)

func _move(dt: float) -> void:
	var wish := _wish()
	if jump_edge: jbuf = 0.13
	jump_edge = false
	jbuf -= dt; fly_t = maxf(fly_t - dt, 0.0)
	in_funnel = not funnel.is_empty()
	var hv := Vector3(vel.x, 0, vel.z)
	if in_funnel:
		var ax: Vector3 = funnel.axis
		var lat := wish * 3.4
		lat -= ax * lat.dot(ax)
		var tgt: Vector3 = funnel.v + (lat if wish.length() > 0.2 else funnel.off * 4.0)
		vel = vel.lerp(tgt, minf(1.0, dt * 7.0))
		funnel = {}; fly_t = 0.0; grounded = false
	else:
		if grounded and vel.y <= 0.01:
			var cap := RUN_GEL if on_gel == 2 else RUN
			var tgt := wish * cap
			var acc := 60.0
			if on_gel == 2: acc = 22.0
			elif hv.length() > RUN + 0.5: acc = 5.0 if on_gel == 1 else 30.0
			hv = hv.move_toward(tgt, acc * dt)
			vel.x = hv.x; vel.z = hv.z; vel.y = 0.0
			coyote = 0.1
		else:
			coyote -= dt
			if fly_t <= 0.0: _air(wish, hv, dt)
			vel.y -= World.GRAV * dt
		if jbuf > 0.0 and coyote > 0.0:
			jbuf = 0.0; coyote = 0.0; grounded = false
			vel.y = BOUNCE if on_gel == 1 else JUMP
			var pv := get_platform_velocity()
			vel.y += maxf(pv.y, 0.0)
			w.event.emit("boing" if on_gel == 1 else "jump", [global_position])
	if vel.length() > 34.0: vel = vel.normalized() * 34.0
	_funnel_assist(dt)
	var c0 := center()
	var pre := vel
	velocity = vel
	floor_snap_length = 0.15 if grounded and vel.y <= 0.01 else 0.0
	var from := global_position
	move_and_slide()
	if grounded and wish.length() > 0.3 and (global_position - from).length() < 0.004: _unstick(wish, dt)
	# 传送
	var c1 := center()
	var pc := w.cross(c0, c1, 0.06)
	if not pc and vel.length() > 0.1:
		# 高速时可能撞到洞底，按预期位移再判断一次
		pc = w.cross(c0, c0 + pre * dt, 0.0) if (c1 - c0).length() < pre.length() * dt * 0.6 else {}
	if pc:
		_teleport(pc.p, c1 if (pc.p.inv * c1).z <= 0.0 else pc.point - pc.p.normal() * 0.01, pre)
		return
	var was := grounded
	grounded = is_on_floor()
	vel = velocity
	on_gel = 0
	if grounded:
		var hit := w.ray(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, 0.3, 0), World.SOLID)
		if hit: on_gel = w.gel_at(hit.position, hit.normal)
		if not was:
			fly_t = 0.0
			if on_gel == 1 and pre.y < -6.0 and (in_jump or pre.y < -12.2):
				vel = Vector3(pre.x, maxf(-pre.y * (1.0 if in_jump else 0.8), BOUNCE), pre.z)
				grounded = false
				w.event.emit("boing", [global_position])
			elif pre.y < -4.0: w.event.emit("land", [global_position, -pre.y])
		else:
			step_phase += Vector2(vel.x, vel.z).length() * dt
			if step_phase > 2.3:
				step_phase = 0.0
				w.event.emit("step", [global_position])
	else:
		# 蓝胶墙面反弹
		for i in get_slide_collision_count():
			var k := get_slide_collision(i)
			var n := k.get_normal()
			if absf(n.y) > 0.3: continue
			fly_t = 0.0
			if pre.dot(n) < -2.5 and w.gel_at(k.get_position(), n) == 1:
				var into := -pre.dot(n)
				vel = pre + n * (into + maxf(into, 8.0))
				vel.y = maxf(pre.y, 7.5)
				w.event.emit("boing", [k.get_position()])
				break

func _unstick(wish: Vector3, dt: float) -> void:
	## 胶囊偶尔会卡在墙与地的夹缝里：略微抬高后按坐标轴分别滑动
	var up := Vector3(0, 0.02, 0)
	for ax: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		var m := ax * wish.dot(ax) * RUN * dt
		if m.length() < 0.012: continue
		var xf := global_transform; xf.origin += up
		if not test_move(xf, m): global_position += m + up * 0.4

func _air(wish: Vector3, hv: Vector3, dt: float) -> void:
	var sp := hv.length()
	if sp <= RUN + 0.3:
		hv = hv.move_toward(wish * RUN if wish.length() > 0.1 else hv * 0.985, 22.0 * dt if wish.length() > 0.1 else 10.0 * dt)
	elif wish.length() > 0.1:
		var u := hv / sp
		var side := wish - u * wish.dot(u)
		hv += side * 9.0 * dt
		var al := wish.dot(u)
		if al < 0.0: hv += u * al * 11.0 * dt
	vel.x = hv.x; vel.z = hv.z

func _funnel_assist(dt: float) -> void:
	## 坠向地面传送门时轻微吸附到中心
	if grounded or vel.y > -5.0: return
	for p in w.portals:
		if not p.open or p.xf.basis.z.y < 0.9: continue
		var r := p.xf.origin - global_position
		if r.y > 0.2 or r.y < -24.0: continue
		var h := Vector3(r.x, 0, r.z)
		if h.length() > 1.5: continue
		if in_move.length() > 0.3 and _wish().dot(h.normalized()) < 0.0 and h.length() > 0.5: continue
		var t := maxf(-r.y / -vel.y, 0.05)
		var want := h / t
		var hv := Vector3(vel.x, 0, vel.z).lerp(want, minf(1.0, dt * 10.0))
		if want.length() < 14.0:
			vel.x = hv.x; vel.z = hv.z
		return

static func _ext(axis: Vector3) -> float:
	var u := absf(axis.y)
	return R * sqrt(maxf(0.0, 1.0 - u * u)) + MID * u

func _teleport(g: PortalGate, c: Vector3, v0: Vector3) -> void:
	var o := g.other
	var n := o.normal()
	var cam_b := view_basis()
	var nc := g.link * c
	var l: Vector3 = o.inv * nc
	var lx := maxf(PortalGate.HW - _ext(o.xf.basis.x) - 0.03, 0.0)
	var ly := maxf(PortalGate.HH - _ext(o.xf.basis.y) - 0.03, 0.0)
	if o.ramp != "": lx = 0.2; ly = 0.2
	l.x = clampf(l.x, -lx, lx); l.y = clampf(l.y, -ly, ly); l.z = clampf(l.z, 0.02, 0.5)
	nc = o.xf * l
	var v := g.link.basis * v0
	var vn := v.dot(n)
	var need := 6.2 if n.y > 0.8 else (4.5 if n.y > 0.4 else 1.2)
	if vn < need: v += n * (need - vn)
	var old_eye := eye_now
	var old_prev := eye_prev
	global_position = nc - Vector3(0, MID, 0)
	vel = v; velocity = v
	grounded = false; coyote = 0.0
	fly_t = 0.0
	# 视角变换
	var b := (g.link.basis * cam_b).orthonormalized()
	var f := -b.z
	pitch = asin(clampf(f.y, -0.9999, 0.9999))
	if absf(f.y) < 0.995: yaw = atan2(-f.x, -f.z)
	else:
		var u := b.y * (-signf(f.y))
		yaw = atan2(-u.x, -u.z)
	var b0 := Basis.from_euler(Vector3(pitch, yaw, 0))
	var rel := b0.inverse() * b
	roll = atan2(rel.x.y, rel.x.x)
	pitch = clampf(pitch, -1.54, 1.54)
	b_prev = (g.link.basis * Basis(b_prev)).orthonormalized().get_rotation_quaternion()
	cam_off = g.link * (old_eye + v0 / 60.0 * 0.0) - eye()
	eye_prev = g.link * old_prev
	eye_now = eye() + cam_off
	lag = true; lag_gate = o; lag_inv = g.link.affine_inverse()
	tele += 1
	hold_yaw = yaw
	w.event.emit("pass", [nc])
	if holding: _hold(0.0)

func cam_pose(f: float) -> Transform3D:
	## 渲染用摄像机：穿门瞬间仍从入口一侧渲染，直到视点真正越过平面
	var e := eye_prev.lerp(eye_now, f)
	var q := b_prev.slerp(view_basis().get_rotation_quaternion(), f)
	var b := Basis(q) if absf(roll) > 0.001 else view_basis()
	var t := Transform3D(b, e)
	if lag:
		if (lag_gate.inv * e).z < 0.0 and lag_gate.open:
			return lag_inv * t
		if (lag_gate.inv * eye_prev).z >= 0.0 or not lag_gate.open: lag = false
	return t

# ==================== 持物 ====================
func _hold(_dt: float) -> void:
	if holding == null: return
	if not holding.alive or holding.holder != who:
		holding = null; return
	var dir := Basis.from_euler(Vector3(clampf(pitch, -1.1, 0.9), yaw, 0)) * Vector3.FORWARD
	var from := eye() - Vector3(0, 0.3, 0)
	var r := _cast(from, dir, hold_d)
	var yb := Basis(Vector3.UP, yaw)
	var xf: Transform3D = r.xf
	var b := yb
	if xf != Transform3D.IDENTITY:
		var ff := xf.basis * (yb * Vector3.FORWARD)
		if Vector2(ff.x, ff.z).length() > 0.3: b = Basis(Vector3.UP, atan2(-ff.x, -ff.z))
	hold_yaw = b.get_euler().y + hold_rot
	if holding.kind == "prism": hold_yaw = _snap(r.p, hold_yaw)
	var p: Vector3 = r.p
	if holding.kind == "turret": p.y -= 0.6
	hold_xf = Transform3D(Basis(Vector3.UP, hold_yaw), p)

func _cast(from: Vector3, dir: Vector3, dist: float) -> Dictionary:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new(); s.radius = 0.36; q.shape = s
	q.collision_mask = World.SOLID | World.GLASS | World.GRATE | World.OBJ | World.DOOR | World.BRIDGE
	q.exclude = [get_rid(), holding.get_rid()]
	var ss := get_world_3d().direct_space_state
	var xf := Transform3D.IDENTITY
	var left := dist
	for i in 3:
		var pc := w.cross(from, from + dir * left)
		var go: float = left if not pc else from.distance_to(pc.point)
		q.transform = Transform3D(Basis.IDENTITY, from); q.motion = dir * go
		var fr := ss.cast_motion(q)
		if not pc or fr[0] < 0.999:
			var p := from + dir * go * fr[0]
			# 不要陷进地里
			var dn := w.ray(p, p - Vector3(0, 0.42, 0), World.SOLID | World.GLASS | World.DOOR | World.BRIDGE | World.OBJ, [holding.get_rid()])
			if dn: p.y = dn.position.y + 0.42
			return {"p": p, "xf": xf}
		var g: PortalGate = pc.p
		left -= go
		from = g.link * pc.point + g.other.normal() * 0.02
		dir = g.link.basis * dir
		xf = g.link * xf
	return {"p": from, "xf": xf}

func _snap(p: Vector3, y: float) -> float:
	## 折射方块对准辅助：6 度内自动吸附到接收器/中继/另一折射方块/炮塔/传送门
	var best := deg_to_rad(6.0)
	var out := y
	var fw := Basis(Vector3.UP, y) * Vector3.FORWARD
	var cand: Array = []
	for e in w.ents:
		if e is ECatcher or e is ERelay: cand.append(e.core)
	for o in w.objs:
		if o != holding and o.alive and o.kind in ["prism", "turret"]: cand.append(o.mid())
	for g in w.portals:
		if g.open and absf(g.xf.basis.z.y) < 0.3: cand.append(g.xf.origin)
	for i in 4:
		cand.append(p + Basis(Vector3.UP, i * PI / 2) * Vector3.FORWARD * 10.0)
	for c: Vector3 in cand:
		var dv := c - p
		var dy := dv.y; dv.y = 0.0
		if dv.length() < 1.0 or absf(dy) > 1.3: continue
		var a := fw.signed_angle_to(dv.normalized(), Vector3.UP)
		if absf(a) < best:
			best = absf(a); out = y + a
	return out

func drop(_quiet := false) -> void:
	if holding == null: return
	var v := view_dir()
	w.event.emit("req_release", [who, holding.idx, hold_xf, vel * 0.8 + (v * 2.5 if not _quiet and pitch > -0.35 else Vector3.ZERO)])

func find_grab() -> PhysObj:
	## 准星附近可抓取物(可隔着传送门)
	var best: PhysObj = null
	var bs := 0.55
	var e := eye(); var dir := view_dir()
	var tr := w.trace(e, dir, 3.2, World.SOLID | World.DOOR | World.GLASS | World.GRATE)
	var via := [[e, dir, 3.2]]
	if tr.segs.size() > 1:
		via.append([tr.segs[1][0], (tr.xf.basis * dir).normalized(), 3.2 - e.distance_to(tr.segs[0][1])])
	for s in via:
		for o in w.objs:
			if not o.alive or o.holder >= 0: continue
			var dv: Vector3 = o.mid() - s[0]
			var l := dv.length()
			if l > s[2] + 0.4: continue
			var near: float = 1.0 if l < 1.2 else 0.0
			var sc: float = 1.0 - dv.normalized().dot(s[1]) - near * 0.2
			if sc < bs and sc < 0.35:
				if w.ray(s[0], o.mid(), World.SOLID | World.DOOR | World.GLASS | World.GRATE): continue
				bs = sc; best = o
	return best

func find_use() -> Ent:
	var best: Ent = null; var bd := 2.4
	for e in w.ents:
		if e is EPedestal:
			var dv: Vector3 = e.global_position + Vector3(0, 0.9, 0) - eye()
			if dv.length() < bd and dv.normalized().dot(view_dir()) > 0.35:
				bd = dv.length(); best = e
	return best

# ==================== 远端插值 ====================
func _remote(_dt: float) -> void:
	eye_now = eye()
