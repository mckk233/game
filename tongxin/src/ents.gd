extends RefCounted
# 关卡里的一切物件。tick 只在房主上跑（规则），frame 每台手机都跑（画面和本地碰撞）
const C := preload("res://src/c.gd")
const Art := preload("res://src/art.gd")
const WOOD := Color("9a6238")
const WOOD2 := Color("6d4228")
const IRON := Color("5b6070")
const BRASS := Color("c99a4a")
const ROCK := Color("7d8090")

class Ent extends RefCounted:
	var id := 0
	var t := ""
	var d := {}
	var w
	var body: PhysicsBody2D
	var vis: Node3D
	var st := 0
	var pos := Vector2.ZERO
	var rot := 0.0
	var dyn := false
	var buf := []
	var sent := Vector3.INF
	var idle := 99
	func setup() -> void: pass
	func tick(_dt: float) -> void: pass
	func frame(_dt: float) -> void: pass
	func on_st(_old: int) -> void: pass
	func put_st(v: int) -> void:
		if w.host and st != v: w.ev(["st", id, v])
	func hz(_r: Rect2) -> int: return 0
	func strike(_kind: String, _p: Vector2, _by: int) -> bool: return false # 被剑、箭、火、爆炸碰到
	func usable() -> bool: return false
	func use(_by: int) -> void: pass
	func safe_for(_s: float) -> bool: return true
	func sync_in(p: Vector2, r: float) -> void: # 客户端收到插值后的位置
		pos = p
		rot = r
		place()
	func place() -> void:
		if body: body.transform = Transform2D(-rot, C.px(pos))
		if vis:
			vis.position = Vector3(pos.x, pos.y, vis.position.z)
			vis.rotation.z = rot
	func mk(kind: String, sz: Vector2, layer: int, one_way := false, off := Vector2.ZERO) -> PhysicsBody2D:
		var b: PhysicsBody2D = RigidBody2D.new() if kind == "rigid" else (AnimatableBody2D.new() if kind == "kin" else StaticBody2D.new())
		if kind == "kin": b.sync_to_physics = false
		var c := CollisionShape2D.new()
		var s := RectangleShape2D.new()
		s.size = sz * C.S
		c.shape = s
		c.position = C.px(off)
		c.one_way_collision = one_way
		c.one_way_collision_margin = 6.0
		b.add_child(c)
		b.collision_layer = layer
		b.collision_mask = 0
		b.set_meta("ent", self)
		b.position = C.px(pos)
		w.root2d.add_child(b)
		return b
	func v(m: Mesh = null, z := 0.0, mat: Material = null) -> Node3D:
		vis = Node3D.new()
		vis.position = Vector3(pos.x, pos.y, z)
		w.root3d.add_child(vis)
		if m: Art.inst(vis, m, Vector3.ZERO, mat)
		return vis
	func free_() -> void:
		if body: body.queue_free()
		if vis: vis.queue_free()
	func heroes_in(r: Rect2) -> Array:
		var o := []
		for h in w.heroes.values():
			if not h.dead and r.intersects(h.rect()): o.append(h)
		return o

# ---------- 会动的刚体 ----------
class Rigid extends Ent:
	const M := {"crate": 4.5, "keg": 4.0, "ball": 26.0, "log": 7.0, "hang": 14.0, "box": 4.0, "plank": 3.0, "lamp": 3.0, "seesaw": 9.0, "swing": 8.0}
	var sz := Vector2.ONE
	var mass := 4.0
	var home := Vector2.ZERO
	var lev := -1       # 被哪位玩家搬着
	var lev_to := Vector2.ZERO
	var owner_ := -1
	var life := 0.0
	var vel := Vector2.ZERO
	var fuse := -1.0
	var joint: PinJoint2D
	var anchor: StaticBody2D
	var rope: MeshInstance3D
	var hitcd := {}
	func movable() -> bool: return t in ["crate", "keg", "box", "plank", "lamp"] or (t == "hang" and st == 1)
	func setup() -> void:
		dyn = true
		home = pos
		if t in ["log", "plank", "hang", "seesaw", "swing"]:
			sz = Vector2(d.get("sw", d.get("w", d.get("s", 1.5))), d.get("sh", d.get("s", 0.3)))
			if t == "seesaw" or t == "swing": sz.y = 0.35
		elif t == "keg": sz = Vector2(1.0, 1.2)
		elif t == "lamp": sz = Vector2(1.7, 1.0)
		else: sz = Vector2.ONE * float(d.get("s", 1.4))
		rot = d.get("r", 0.0)
		owner_ = d.get("own", -1)
		mass = M[t] * (1.0 if not d.has("m") else float(d.m))
		if t == "hang" and sz.x > 4: mass = 40.0
		var b: RigidBody2D = mk("rigid", sz, C.L_RIGID)
		body = b
		if t == "ball":
			var cs: CollisionShape2D = b.get_child(0)
			var s := CircleShape2D.new()
			s.radius = sz.x * 0.5 * C.S
			cs.shape = s
		b.mass = mass
		b.collision_mask = C.L_SOLID | C.L_RIGID | C.L_HAT | C.L_THIN
		b.physics_material_override = PhysicsMaterial.new()
		b.physics_material_override.friction = 0.75
		b.can_sleep = false
		b.freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
		if t == "lamp":
			b.gravity_scale = 0
			b.lock_rotation = true
		if t in ["seesaw", "swing"]:
			anchor = StaticBody2D.new()
			anchor.position = C.px(pos + Vector2(0, d.get("r", 0.0)))
			if t == "swing": rot = 0
			w.root2d.add_child(anchor)
			b.angular_damp = 0.6 if t == "swing" else 2.2
			b.collision_mask = C.L_HAT | C.L_RIGID
		if not w.host:
			b.freeze = true
		elif t == "hang" or t == "ball":
			b.freeze = true
		mkvis()
		place()
		if t in ["seesaw", "swing"] and w.host:
			joint = PinJoint2D.new()
			joint.position = anchor.position
			joint.softness = 0.0
			w.root2d.add_child(joint)
			joint.node_a = joint.get_path_to(anchor)
			joint.node_b = joint.get_path_to(b)
			if t == "seesaw":
				joint.angular_limit_enabled = true
				joint.angular_limit_lower = -0.36
				joint.angular_limit_upper = 0.36
	func mkvis() -> void:
		var s := sz
		var m: Mesh
		match t:
			"crate", "box":
				var ink := t == "box"
				m = Art.mesh("%s%.2f" % [t, s.x], func(a):
					var c0 := Color("cfe6ee") if ink else WOOD
					var c1 := Color("2a3550") if ink else WOOD2
					var h := s.x * 0.5
					a.box(Vector3.ZERO, Vector3(s.x * 0.92, s.x * 0.92, 1.3), c0)
					for k in [-1, 1]:
						for zz in [-0.62, 0.62]:
							a.box(Vector3(k * (h - 0.09), 0, zz), Vector3(0.18, s.x, 0.14), c1)
							a.box(Vector3(0, k * (h - 0.09), zz), Vector3(s.x, 0.18, 0.14), c1)
						a.box(Vector3(k * (h - 0.05), k * (h - 0.05), 0), Vector3(0.1, 0.1, 1.3), c1)
						a.box(Vector3(k * (h - 0.05), -k * (h - 0.05), 0), Vector3(0.1, 0.1, 1.3), c1)
					a.at(Vector3(0, 0, 0.66), Vector3(0, 0, PI / 4)).box(Vector3.ZERO, Vector3(s.x * 1.1, 0.16, 0.06), c1)
					if ink: a.at(Vector3(0, 0, 0.7)).ring(Vector3.ZERO, s.x * 0.2, 0.035, Color(0.35, 0.9, 1.0, 0.25)))
			"plank":
				m = Art.mesh("pk%.2f" % s.x, func(a):
					var n := maxi(2, roundi(s.x / 0.9))
					for i in n: a.box(Vector3((i + 0.5) / n * s.x - s.x / 2, 0, 0), Vector3(s.x / n - 0.04, s.y, 1.2), Color("cfe6ee").darkened(0.08 * (i % 2)))
					for zz in [-0.45, 0.45]: a.box(Vector3(0, -0.02, zz), Vector3(s.x, s.y + 0.08, 0.1), Color("2a3550"))
					a.box(Vector3(0, s.y / 2, 0.61), Vector3(s.x, 0.05, 0.03), Color(0.35, 0.9, 1.0, 0.3)))
			"lamp":
				m = Art.mesh("lamp", func(a):
					a.lathe(Vector3(0, -0.5, 0), [Vector2(0.55, 0), Vector2(0.8, 0.3), Vector2(0.85, 0.7), Vector2(0.7, 0.95), Vector2(0.0, 1.0)], [Color(1, 0.6, 0.25, 0.2), Color(1, 0.75, 0.4, 0.35), Color(0.95, 0.85, 0.65, 0.6), Color("e8d8b8"), Color("e8d8b8")], 14)
					a.ring(Vector3(0, -0.5, 0), 0.55, 0.05, WOOD2, Vector3.UP))
			"keg":
				m = Art.mesh("keg", func(a):
					a.lathe(Vector3(0, -0.6, 0), [Vector2(0, 0), Vector2(0.42, 0), Vector2(0.52, 0.35), Vector2(0.52, 0.85), Vector2(0.42, 1.2), Vector2(0, 1.2)], Color("c8402e"), 14)
					for y in [-0.36, 0.36]: a.lathe(Vector3(0, y - 0.05, 0), [Vector2(0.54, 0), Vector2(0.54, 0.1)], BRASS, 14)
					a.rod(Vector3(0, 0.6, 0), Vector3(0.12, 0.85, 0.05), 0.03, 0.02, Color("e8d8b8"))
					a.box(Vector3(0, 0, 0.5), Vector3(0.4, 0.4, 0.08), Color("ffd070")))
			"ball":
				m = Art.mesh("ball%.1f" % s.x, func(a):
					a.ball(Vector3.ZERO, Vector3.ONE * s.x * 0.5, ROCK, 10, 6)
					for i in 7: a.at(Vector3(cos(i * 0.9), sin(i * 0.9), 0.35) * s.x * 0.42, Vector3(i, i * 2, 0)).box(Vector3.ZERO, Vector3.ONE * 0.4, ROCK.darkened(0.2)))
			"log":
				m = Art.mesh("log%.1f" % s.x, func(a):
					for zz in [-0.5, 0.0, 0.5]: a.rod(Vector3(-s.x / 2, 0, zz), Vector3(s.x / 2, 0, zz), 0.32, 0.32, WOOD.darkened(0.1 * absf(zz)), 9)
					for k in [-0.35, 0.35]: a.box(Vector3(k * s.x, 0.05, 0), Vector3(0.12, 0.66, 1.7), Color("c9b078")))
			"hang":
				m = Art.mesh("hang%.1f_%.1f" % [s.x, s.y], func(a):
					a.box(Vector3.ZERO, Vector3(s.x, s.y, 1.5), ROCK, ROCK.lightened(0.15))
					for k in [-0.4, 0.4]: a.box(Vector3(k * s.x, 0, 0), Vector3(0.16, s.y + 0.1, 1.6), IRON)
					a.ring(Vector3(0, s.y / 2 + 0.12, 0), 0.16, 0.04, IRON))
			"seesaw", "swing":
				m = Art.mesh("%s%.1f" % [t, s.x], func(a):
					var n := roundi(s.x / 0.8)
					for i in n: a.box(Vector3((i + 0.5) / n * s.x - s.x / 2, 0, 0), Vector3(s.x / n - 0.03, s.y, 1.5), WOOD.darkened(0.12 * (i % 2)))
					for zz in [-0.6, 0.6]: a.box(Vector3(0, -0.1, zz), Vector3(s.x, 0.2, 0.12), WOOD2)
					if t == "swing":
						for zz in [-0.6, 0.6]:
							a.rod(Vector3(-s.x / 2 + 0.1, 0.1, zz), Vector3(0, d.r, zz * 0.2), 0.035, 0.035, Color("c9b078"), 5)
							a.rod(Vector3(s.x / 2 - 0.1, 0.1, zz), Vector3(0, d.r, zz * 0.2), 0.035, 0.035, Color("c9b078"), 5)
						a.ball(Vector3(0, d.r, 0), Vector3.ONE * 0.25, BRASS, 8, 5))
		v(m)
		if t == "seesaw":
			var p := Node3D.new()
			w.root3d.add_child(p)
			p.position = Vector3(pos.x, pos.y, 0)
			Art.inst(p, Art.mesh("ssbase", func(a):
				a.at(Vector3(0, -4, 0)).box(Vector3.ZERO, Vector3(0.7, 7.8, 0.9), ROCK.darkened(0.3))
				a.at(Vector3.ZERO).rod(Vector3(0, 0, -0.9), Vector3(0, 0, 0.9), 0.28, 0.28, BRASS, 10)))
		if t == "hang":
			rope = Art.inst(w.root3d, Art.mesh("rope%.1f" % (d.top - pos.y), func(a):
				a.rod(Vector3(0, sz.y / 2 + 0.2, 0), Vector3(0, d.top - pos.y, 0), 0.06, 0.06, Color("d8bd84"), 6)
				a.box(Vector3(0, d.top - pos.y + 0.2, 0), Vector3(1.6, 0.4, 1.0), WOOD2)), Vector3(pos.x, pos.y, 0))
			w.view.halo(Vector3(pos.x, (pos.y + sz.y / 2 + float(d.top)) / 2, 0.1), 0.9, Color(1, 0.85, 0.5, 0.25))
	func on_st(_o: int) -> void:
		if t == "hang" and st == 1:
			if rope: rope.queue_free(); rope = null
			w.fx("snap", home + Vector2(0, 2))
			if w.host: (body as RigidBody2D).freeze = false
		if t == "keg" and st == 1: fuse = 2.4
	func strike(kind: String, p: Vector2, by: int) -> bool:
		if t == "hang" and st == 0:
			if absf(p.x - home.x) < 0.45 and p.y > home.y + sz.y / 2 - 0.1 and p.y < d.top + 0.2:
				put_st(1)
				return true
		if t == "keg" and st == 0 and kind != "touch" and rect().grow(0.35).has_point(p):
			put_st(1)
			w.kick(id, Vector2(signf(pos.x - p.x) * 2.0, 1.0) if kind == "sword" else Vector2.ZERO)
			return kind != "arrow" or true
		if t in ["box", "crate"] and kind == "sword" and rect().grow(0.3).has_point(p):
			var h = w.heroes.get(by)
			if h: w.kick(id, Vector2(h.face * 4.5, 2.5))
			return true
		return false
	func rect() -> Rect2:
		var c := absf(cos(rot))
		var s := absf(sin(rot))
		var e := Vector2(sz.x * c + sz.y * s, sz.x * s + sz.y * c)
		return Rect2(pos - e / 2, e)
	func reset() -> void:
		var b := body as RigidBody2D
		b.linear_velocity = Vector2.ZERO
		b.angular_velocity = 0
		b.transform = Transform2D(0, C.px(home))
		if t == "keg": w.ev(["st", id, 0])
	func tick(dt: float) -> void:
		var b := body as RigidBody2D
		pos = C.mt(b.position)
		rot = -b.rotation
		vel = C.mt(b.linear_velocity)
		life += dt
		if t == "ball" and st == 0:
			for h in w.heroes.values():
				if h.pos().x > d.trig and h.pos().x < d.trig + 12:
					put_st(1)
					b.freeze = false
					b.linear_velocity = C.px(Vector2(4.5, 0))
			return
		if t == "hang" and st == 0: return
		if pos.y < w.prof_at(pos.x) - 9:
			if owner_ >= 0 or t in ["ball"]: w.ev(["rm", id, "fall"])
			elif t == "log": pass
			else: reset()
			return
		# 搬运
		if t != "lamp": b.gravity_scale = 1.0
		if lev >= 0:
			b.gravity_scale = 0.0
			var to: Vector2 = lev_to - pos
			var want := (to * 9.0).limit_length(11.0 if mass < 10 else 6.0)
			b.linear_velocity = b.linear_velocity.lerp(C.px(want), 0.3)
			b.angular_velocity *= 0.85
			life = 0.0 if t != "lamp" else life
		elif t == "lamp":
			b.linear_velocity = b.linear_velocity.lerp(C.px(Vector2(0, 1.5)), 0.08)
			if life > 9.0: w.ev(["rm", id, "pop"])
		if t in ["seesaw", "swing"]:
			if t == "seesaw":
				b.apply_torque(b.rotation * -mass * 9000.0)
				if absf(b.rotation) > 0.37: b.angular_velocity = (signf(b.rotation) * 0.34 - b.rotation) * 9.0 # 引擎限位会被猛撞冲破，这里兜底
			return
		# 水里浮起
		for p in w.pools:
			var top: float = p.pos.y + p.d.h
			if pos.x > p.pos.x - p.d.w / 2 and pos.x < p.pos.x + p.d.w / 2 and pos.y - sz.y / 2 < top and pos.y > p.pos.y - 1:
				var k := clampf((top - (pos.y - sz.y / 2)) / sz.y, 0, 1)
				b.apply_central_force(Vector2(0, -mass * C.GRAV * C.S * k * (0.4 if t == "hang" else 1.9)))
				b.linear_velocity *= 1.0 - 2.4 * dt * k
				b.angular_velocity *= 1.0 - 3.0 * dt * k
				if t == "log":
					b.apply_central_force(Vector2((home.x - pos.x) * mass * 7.0 * C.S, 0))
					b.apply_torque(-b.rotation * mass * 60000.0)
				if p.d.k == "lava" and owner_ >= 0 and lev < 0 and life > 5.0: w.ev(["rm", id, "burn"])
		for q in w.winds:
			var f: Vector2 = q.push(pos)
			if f != Vector2.ZERO: b.apply_central_force(C.px(f * mass * (1.1 if t != "ball" else 0.2)))
		# 砸到影子或人
		var sp := vel.length()
		if sp > 4.5:
			for f in w.foes():
				if hitcd.get(f.id, 0.0) < w.time and rect().grow(0.1).intersects(f.rect()):
					hitcd[f.id] = w.time + 0.6
					var dm := sp * mass * (0.55 if mass < 10 else 0.4) * (2.0 if w.has_skill(owner_, "heavy") else 1.0)
					w.damage_foe(f, dm, Vector2(signf(vel.x) * 4, 3), owner_, "box")
			for e in w.near_static(pos, sz.x + 1.0):
				if e.t in ["bell", "crack"]: e.strike("ram" if sp * mass > 60 else "box", pos, owner_)
		if mass > 10 and sp > 3.5:
			for h in w.heroes.values():
				if not h.dead and lev < 0 and hitcd.get("h%d" % h.slot, 0.0) < w.time and rect().grow(-0.05).intersects(h.rect()) and h.floor_id != id and (t == "ball" or vel.y < -3):
					hitcd["h%d" % h.slot] = w.time + 1.2
					w.hurt(h.slot, 30, pos, "crush")
	func frame(dt: float) -> void:
		if w.host: place_vis()
		if t == "keg" and fuse > 0:
			fuse -= dt
			var k := 1.0 + 0.12 * absf(sin(fuse * 14))
			vis.scale = Vector3(k, k, k)
			if randf() < 0.5: w.view.spark(pos + Vector2(0.1, 0.8), 1, Color("ffd070"))
			if fuse <= 0:
				vis.scale = Vector3.ONE
				if w.host:
					w.boom(pos, 3.2, 40, owner_, true)
					if d.get("once", false): w.ev(["rm", id, "x"])
					else:
						st = 0
						reset()
	func place_vis() -> void:
		vis.position.x = pos.x
		vis.position.y = pos.y
		vis.rotation.z = rot
	func free_() -> void:
		super()
		if joint: joint.queue_free()
		if anchor: anchor.queue_free()
		if rope: rope.queue_free()

# ---------- 平台 ----------
class Plat extends Ent:
	func setup() -> void:
		var sol: bool = d.get("solid", false)
		var W: float = d.w
		body = mk("static", Vector2(W, 0.35 if sol else 0.25), C.L_SOLID if sol else C.L_THIN, not sol, Vector2(0, -0.175 if sol else -0.125))
		var legs: float = d.get("legs", 0)
		var bridge: bool = d.get("bridge", false)
		v(Art.mesh("plat%.1f%s%.0f%s" % [W, sol, legs, bridge], func(a):
			var n := maxi(1, roundi(W / 0.75))
			for i in n: a.box(Vector3((i + 0.5) / n * W - W / 2, -0.13, 0), Vector3(W / n - 0.04, 0.26, 1.9), WOOD.darkened(0.1 * ((i * 7) % 3)))
			for zz in [-0.7, 0.7]: a.box(Vector3(0, -0.32, zz), Vector3(W, 0.16, 0.16), WOOD2)
			if legs > 0:
				for k in [-1, 1]:
					a.box(Vector3(k * (W / 2 - 0.2), -legs / 2.0 - 0.2, -0.8), Vector3(0.24, legs - 0.2, 0.24), WOOD2)
				a.box(Vector3(0, -legs * 0.5, -0.85), Vector3(W - 0.3, 0.16, 0.12), WOOD2)
			elif bridge:
				for i in int(W / 3.0) + 1: a.box(Vector3(-W / 2 + 0.2 + i * 3.0, 0.45, -0.95), Vector3(0.14, 1.1, 0.14), WOOD2)
				a.box(Vector3(0, 0.9, -0.95), Vector3(W, 0.09, 0.09), WOOD2)
			else:
				for k in [-1, 1]:
					a.rod(Vector3(k * (W / 2 - 0.2), -0.1, -0.85), Vector3(k * (W / 2 - 0.2), 12, -1.4), 0.03, 0.03, Color("8a7a5a"), 4, false)))
class Crumb extends Ent:
	var k := 0.0
	func setup() -> void:
		body = mk("static", Vector2(d.w, 0.3), C.L_THIN, true, Vector2(0, -0.15))
		var W: float = d.w
		v(Art.mesh("crumb%.1f" % W, func(a):
			for i in 4: a.at(Vector3((i + 0.5) / 4 * W - W / 2, -0.17, 0), Vector3(0, 0.1 * i, 0.03 * (i % 2 * 2 - 1))).box(Vector3.ZERO, Vector3(W / 4 - 0.05, 0.34, 1.5), Color("a89474").darkened(0.1 * (i % 2)))
			a.at(Vector3.ZERO)))
	func tick(dt: float) -> void:
		if st == 0:
			for h in w.heroes.values():
				if h.floor_id == id and not h.dead:
					put_st(1)
					k = 0.65
					break
		else:
			k -= dt
			if k <= 0:
				if st == 1:
					put_st(2)
					k = 3.2
				else: put_st(0)
	func on_st(_o: int) -> void:
		(body.get_child(0) as CollisionShape2D).set_deferred("disabled", st == 2)
		if st == 1: w.sfx("crumble", pos)
		if st == 2: w.view.debris(pos, Color("a89474"), 8)
	func frame(dt: float) -> void:
		var y := vis.position.y
		if st == 1: vis.rotation.z = sin(w.time * 50) * 0.02
		elif st == 2: vis.position.y = y - 14 * dt if y > pos.y - 12 else y; vis.visible = y > pos.y - 11
		else:
			vis.visible = true
			vis.rotation.z = 0
			vis.position.y = pos.y if y > pos.y - 1 else pos.y
class Mover extends Ent: # 移动平台：循环、受机关控制、踩上去才动
	var a := Vector2.ZERO
	var bb := Vector2.ZERO
	var k := 0.0
	var wait := 0.0
	func setup() -> void:
		a = pos
		bb = Vector2(d.to[0], d.to[1])
		dyn = not d.has("per")
		body = mk("kin", Vector2(d.w, 0.5), C.L_SOLID, false, Vector2(0, -0.25))
		var W: float = d.w
		v(Art.mesh("mover%.1f" % W, func(s):
			s.box(Vector3(0, -0.2, 0), Vector3(W, 0.4, 1.7), Color("7a4a3a"), WOOD)
			s.box(Vector3(0, -0.12, 0.88), Vector3(W + 0.06, 0.14, 0.1), BRASS)
			for q in [-1, 1]:
				s.lathe(Vector3(q * (W / 2 - 0.35), -0.95, 0.3), [Vector2(0.1, 0), Vector2(0.26, 0.12), Vector2(0.26, 0.4), Vector2(0.1, 0.52)], Color(1.0, 0.45, 0.2, 0.35), 8)))
	func tick(dt: float) -> void:
		if d.has("per"): return
		var want := false
		if d.has("on"): want = w.on(d.on)
		else:
			for h in w.heroes.values():
				if h.floor_id == id and not h.dead: want = true
			wait = wait + dt if want else 0.0
			if want and wait < 0.35: return
		k = move_toward(k, 1.0 if want else 0.0, dt * float(d.get("spd", 3.0)) / a.distance_to(bb) * (1.0 if want or d.has("on") else 0.5))
		pos = a.lerp(bb, smoothstep(0, 1, k) if d.has("on") else k)
		place()
	func frame(_dt: float) -> void:
		if d.has("per"):
			var q := fposmod(w.time / float(d.per) + float(d.get("ph", 0.0)), 1.0)
			q = 1.0 - absf(q * 2 - 1)
			pos = a.lerp(bb, smoothstep(0.08, 0.92, q))
			place()
class Wheel extends Ent:
	func setup() -> void:
		body = mk("kin", Vector2(d.w, 0.4), C.L_SOLID, false, Vector2(0, -0.2))
		var W: float = d.w
		v(Art.mesh("whp%.1f" % W, func(s):
			s.box(Vector3(0, -0.2, 0), Vector3(W, 0.4, 1.6), Color("a83a2c"), WOOD)
			s.rod(Vector3(0, 0, -0.9), Vector3(0, 0.9, -0.9), 0.05, 0.05, BRASS, 5)))
		if d.i == 0:
			var hub := Node3D.new()
			w.root3d.add_child(hub)
			hub.position = Vector3(d.x, d.y + 0.9, -1.0)
			var R: float = d.r
			Art.inst(hub, Art.mesh("hub%.1f" % R, func(s):
				s.ring(Vector3.ZERO, R, 0.09, WOOD2, Vector3(0, 0, 1), 28)
				s.ring(Vector3.ZERO, R * 0.45, 0.07, WOOD, Vector3(0, 0, 1), 20)
				for i in 8: s.rod(Vector3.ZERO, Vector3(cos(i * PI / 4), sin(i * PI / 4), 0) * R, 0.06, 0.06, WOOD2, 5)
				s.lathe(Vector3(0, -0.6, 0), [Vector2(0.2, 0), Vector2(0.62, 0.3), Vector2(0.62, 0.9), Vector2(0.2, 1.2)], Color(1.0, 0.5, 0.22, 0.25), 12)))
			d["hub"] = hub
	func frame(_dt: float) -> void:
		var an: float = TAU * (float(d.ph) - w.time / float(d.per))
		pos = Vector2(d.x, d.y) + Vector2(cos(an), sin(an)) * float(d.r)
		place()
		if d.has("hub"): d.hub.rotation.z = -TAU * w.time / float(d.per)
	func free_() -> void:
		super()
		if d.has("hub"): d.hub.queue_free()
class Scale extends Ent: # 天平
	var b2: PhysicsBody2D
	var v2: Node3D
	var k := 0.0     # 0 = 右盘在下
	var L := 0.0
	var R := 0.0
	func setup() -> void:
		dyn = true
		L = d.x
		R = d.x2
		body = mk("kin", Vector2(d.w, 0.4), C.L_SOLID, false, Vector2(0, -0.2))
		b2 = mk("kin", Vector2(d.w, 0.4), C.L_SOLID, false, Vector2(0, -0.2))
		var W: float = d.w
		var H: float = d.h
		var f := func(s):
			s.lathe(Vector3(0, -0.45, 0), [Vector2(0, 0), Vector2(W * 0.3, 0.05), Vector2(W / 2, 0.36), Vector2(W / 2, 0.45), Vector2(0, 0.45)], BRASS, 18, 0.6)
			for q in [-1, 1]: s.rod(Vector3(q * W * 0.46, 0, -0.3), Vector3(0, 16, -0.9), 0.03, 0.03, BRASS, 4, false)
		v(Art.mesh("pan%.1f" % W, f))
		v2 = Node3D.new()
		w.root3d.add_child(v2)
		Art.inst(v2, Art.mesh("pan%.1f" % W, f))
		pos = Vector2.ZERO
		show_()
		w.view.halo(Vector3(L, d.y + H + 0.6, 0), 1.6, Color(1, 0.8, 0.4, 0.2))
	func load_on(px: float, py: float) -> float:
		var s := 0.0
		for e in w.rigids():
			if e.lev < 0 and absf(e.pos.x - px) < d.w / 2.0 + 0.2 and e.pos.y > py - 0.1 and e.pos.y < py + 5: s += e.mass
		for h in w.heroes.values():
			if not h.dead and h.floor_id >= 0 and absf(h.pos().x - px) < d.w / 2.0 + 0.3 and h.pos().y > py - 0.3 and h.pos().y < py + 5: s += C.PMASS
		return s
	func tick(dt: float) -> void:
		var l := load_on(L, d.y + d.h * (1 - k))
		var r := load_on(R, d.y + d.h * k)
		var sp := 0.0
		if l > r + 0.5: sp = clampf((l - r) * 0.35, 0.8, 2.6)
		elif r > l + 0.5 or l + r < 0.1: sp = -1.6
		k = clampf(k + sp * dt / d.h, 0, 1)
		pos = Vector2(k, 0)
		show_()
	func show_() -> void:
		k = pos.x
		var yl: float = d.y + d.h * (1 - k)
		var yr: float = d.y + d.h * k
		body.position = C.px(Vector2(L, yl))
		b2.position = C.px(Vector2(R, yr))
		vis.position = Vector3(L, yl, 0)
		v2.position = Vector3(R, yr, 0)
	func place() -> void:
		if v2: show_()
	func free_() -> void:
		super()
		b2.queue_free()
		v2.queue_free()

# ---------- 门和机关 ----------
class Door extends Ent:
	var k := 0.0
	var hold := 0.0
	func setup() -> void:
		dyn = true
		body = mk("kin", Vector2(0.7, d.h), C.L_SOLID, false, Vector2(0, d.h / 2.0))
		var H: float = d.h
		v(Art.mesh("door%.1f" % H, func(s):
			for i in 3: s.box(Vector3(0, H / 2, (i - 1) * 0.62), Vector3(0.5, H - 0.06, 0.56), Color("8a2f28").darkened(0.12 * (i % 2)))
			for y in [0.25, H / 2, H - 0.25]: s.box(Vector3(0, y, 0), Vector3(0.62, 0.18, 1.95), IRON)
			for y in int(H * 2): for zz in [-0.6, 0.0, 0.6]: s.ball(Vector3(-0.28, 0.3 + y * 0.5, zz), Vector3.ONE * 0.07, BRASS, 6, 4)))
		vis.position.z = -0.1
	func tick(dt: float) -> void:
		var want: bool = w.on(d.on)
		if want: hold = 0.6
		else: hold -= dt
		var y0 := pos.y
		if want: k = move_toward(k, 1.0, dt * 1.5)
		elif hold <= 0 and k > 0:
			var r := Rect2(d.x - 0.35, d.y + d.h * k * 0.95 - 0.3, 0.7, 0.35)
			var stuck := false
			for e in w.rigids(): if r.intersects(e.rect()): stuck = true
			if heroes_in(Rect2(d.x - 0.5, d.y + 0.05, 1.0, d.h)).size() > 0: stuck = true
			if not stuck: k = move_toward(k, 0.0, dt * 1.1)
		pos.y = d.y + d.h * k * 0.95
		if absf(pos.y - y0) > 0.001:
			place()
			if k == 1.0 or (y0 <= float(d.y) + 0.001): w.fx("door", pos + Vector2(0, 1), null, true)
class Plate extends Ent:
	func setup() -> void:
		var W: float = d.w
		v(Art.mesh("plb%.1f" % W, func(s): s.box(Vector3(0, 0.03, 0), Vector3(W + 0.3, 0.1, 1.7), IRON)))
		var p := Art.inst(vis, Art.mesh("plt%.1f" % W, func(s):
			s.box(Vector3(0, 0.12, 0), Vector3(W, 0.16, 1.4), BRASS, Color(1.0, 0.75, 0.3, 0.75))))
		p.name = "p"
		w.view.halo(Vector3(pos.x, pos.y + 0.3, 0.6), 1.6, Color(1, 0.7, 0.3, 0.16))
	func tick(_dt: float) -> void:
		var s := 0.0
		var r := Rect2(pos.x - d.w / 2.0, pos.y - 0.1, d.w, 0.45)
		for e in w.rigids():
			if e.t != "lamp" and r.intersects(e.rect()): s += e.mass
		if s < 90:
			for h in w.heroes.values():
				if not h.dead and h.floor_id != -1 and r.intersects(h.rect()): s += C.PMASS * (1.6 if h.hero == 2 else 1.0)
		var on := 1 if s >= float(d.get("need", 3)) else 0
		put_st(on)
		w.ch[d.c] = on == 1
	func on_st(_o: int) -> void: w.sfx("plate", pos)
	func frame(dt: float) -> void:
		var p: Node3D = vis.get_node("p")
		p.position.y = move_toward(p.position.y, -0.1 if st else 0.0, dt)
class Lever extends Ent:
	var tm := 0.0
	func setup() -> void:
		v(Art.mesh("lvb", func(s):
			s.box(Vector3(0, 0.12, -0.3), Vector3(0.7, 0.24, 0.6), IRON)
			s.rod(Vector3(0, 0.25, -0.5), Vector3(0, 0.25, -0.1), 0.16, 0.16, BRASS, 8)))
		var p := Art.inst(vis, Art.mesh("lvh", func(s):
			s.rod(Vector3.ZERO, Vector3(0, 0.95, 0), 0.05, 0.05, WOOD2, 6)
			s.ball(Vector3(0, 1.0, 0), Vector3.ONE * 0.14, Color(1.0, 0.35, 0.25, 0.6), 8, 6)), Vector3(0, 0.25, -0.3))
		p.name = "p"
		p.rotation.z = 0.6
		w.view.halo(Vector3(pos.x, pos.y + 0.9, 0), 1.3, Color(1, 0.5, 0.35, 0.2))
	func usable() -> bool: return true
	func use(_by: int) -> void: flip()
	func strike(_k: String, p: Vector2, _by: int) -> bool:
		if p.distance_to(pos + Vector2(0, 0.7)) > 0.85 or tm > w.time: return false
		flip()
		return true
	func flip() -> void:
		if tm > w.time and not d.has("hold"): return
		if d.has("hold"):
			tm = w.time + float(d.hold)
			put_st(1)
		else:
			tm = w.time + 0.5
			put_st(1 - st)
		w.ch[d.c] = st == 1
	func tick(_dt: float) -> void:
		if d.has("hold") and st == 1 and w.time > tm:
			put_st(0)
			w.ch[d.c] = false
	func on_st(_o: int) -> void: w.sfx("lever", pos)
	func frame(dt: float) -> void:
		var p: Node3D = vis.get_node("p")
		p.rotation.z = lerpf(p.rotation.z, -0.6 if st else 0.6, C.damp(14, dt))
class Bell extends Ent:
	var sw := 0.0
	func setup() -> void:
		v(Art.mesh("bell", func(s):
			s.lathe(Vector3(0, -0.55, 0), [Vector2(0.52, 0), Vector2(0.46, 0.12), Vector2(0.38, 0.6), Vector2(0.24, 0.85), Vector2(0, 0.92)], BRASS, 14)
			s.ball(Vector3(0, -0.58, 0), Vector3.ONE * 0.12, IRON, 8, 5)
			s.ring(Vector3(0, 0.45, 0), 0.12, 0.035, IRON)
			s.rod(Vector3(0, 0.5, 0), Vector3(0, 8, 0), 0.025, 0.025, Color("c9b078"), 4, false)))
		w.view.halo(Vector3(pos.x, pos.y, 0.3), 2.0, Color(1, 0.8, 0.4, 0.28))
		if d.has("seq"):
			for i in int(d.seq):
				Art.inst(vis, Art.mesh("pip", func(s): s.ball(Vector3.ZERO, Vector3.ONE * 0.1, Color(1.0, 0.35, 0.2, 0.1), 8, 5)), Vector3((i - (d.seq - 1) / 2.0) * 0.26, 0.05, 0.62))
	func strike(k: String, p: Vector2, _by: int) -> bool:
		if k == "touch" or p.distance_to(pos) > 0.85: return false
		if d.has("seq"):
			if st == 1: return true
			var need := 1
			for e in w.ents.values():
				if e.t == "bell" and e.d.c == d.c and e.st == 1: need += 1
			if need == d.seq:
				put_st(1)
				w.ch["%s_%d" % [d.c, d.seq]] = true
				if need == d.n: w.ch[d.c] = true
			else:
				for e in w.ents.values():
					if e.t == "bell" and e.d.c == d.c and e.st == 1:
						e.put_st(0)
						w.ch["%s_%d" % [d.c, e.d.seq]] = false
				w.ev(["fx", "bad", pos.x, pos.y, null])
		else:
			put_st(1)
			w.ch[d.c] = true
		return true
	func on_st(_o: int) -> void:
		sw = 1.0
		if st == 1:
			w.sfx("bell", pos, 1.0 + 0.12 * int(d.get("seq", 1)))
			w.view.ringfx(pos, GOLD_)
	const GOLD_ := Color("ffcf70")
	func frame(dt: float) -> void:
		sw = move_toward(sw, 0.0, dt * 0.5)
		vis.rotation.z = sin(w.time * 11) * 0.45 * sw
		if d.has("seq"):
			for i in vis.get_child_count():
				if i > 0: vis.get_child(i).scale = Vector3.ONE * (1.9 if st == 1 else 1.0)
class Fire extends Ent: # 火把（一直燃着）和火盆（要点着）
	var fl: Node3D
	func setup() -> void:
		var torch := t == "torch"
		var H: float = d.get("h", d.get("leg", 0.0))
		v(Art.mesh("%s%.1f" % [t, H], func(s):
			if torch:
				s.rod(Vector3(0, 0, -0.2), Vector3(0, H - 0.35, -0.1), 0.07, 0.09, WOOD2, 7)
				s.lathe(Vector3(0, H - 0.5, -0.1), [Vector2(0.08, 0), Vector2(0.24, 0.3)], IRON, 9)
			else:
				s.lathe(Vector3(0, -0.1, 0), [Vector2(0.12, -0.1), Vector2(0.5, 0.15), Vector2(0.6, 0.42), Vector2(0.45, 0.36), Vector2(0, 0.3)], BRASS, 12)
				if H > 0.2: s.box(Vector3(0, -H / 2 - 0.15, 0), Vector3(0.4, H, 0.5), ROCK)
				for i in 3: s.rod(Vector3(-0.3, 0.15, 0), Vector3(0.3, 0.4, 0.1 * i - 0.1), 0.05, 0.05, WOOD2, 5)))
		fl = w.view.flame(Vector3(pos.x, fy(), -0.05), 0.9 if torch else 1.4)
		fl.visible = torch
		if torch: w.view.lamp(Vector3(pos.x, fy(), 0.8), Color("ffb060"), 1.0)
		else: w.view.halo(Vector3(pos.x, pos.y + 0.3, 0.3), 1.8, Color(1, 0.6, 0.3, 0.14))
	func fy() -> float: return pos.y + (float(d.h) if t == "torch" else 0.45)
	func burning() -> bool: return t == "torch" or st == 1
	func strike(k: String, p: Vector2, _by: int) -> bool:
		if t == "torch" or st == 1 or k != "fire": return false
		if p.distance_to(Vector2(pos.x, fy())) > 0.95: return false
		put_st(1)
		w.ch[d.c] = true
		return true
	func on_st(_o: int) -> void:
		if st == 1:
			fl.visible = true
			w.view.lamp(Vector3(pos.x, fy(), 0.8), Color("ffb060"), 1.2)
			w.sfx("fire", pos)
	func free_() -> void:
		super()
		fl.queue_free()
class Vine extends Ent:
	var hp := 4
	func setup() -> void:
		body = mk("static", Vector2(0.8, d.h), C.L_SOLID, false, Vector2(0, d.h / 2.0))
		var H: float = d.h
		v(Art.mesh("vine%.0f" % H, func(s):
			var g := Color("4d7a3a")
			for i in 9:
				var x0 := -0.35 + 0.09 * i
				var z0 := 0.75 - 0.18 * i
				for j in int(H * 2):
					s.rod(Vector3(x0 + 0.12 * sin(j + i), j * 0.5, z0), Vector3(x0 + 0.12 * sin(j + 1 + i), j * 0.5 + 0.5, z0), 0.07, 0.07, g.darkened(0.08 * (i % 3)), 5, false)
			for i in 26: s.at(Vector3(sin(i * 2.3) * 0.4, fmod(i * 0.37, H), 0.8 * cos(i * 1.7)), Vector3(i, i * 1.3, i * 0.7)).ball(Vector3.ZERO, Vector3(0.2, 0.05, 0.12), g.lightened(0.15 * (i % 2)), 6, 4)))
	func strike(k: String, p: Vector2, _by: int) -> bool:
		if st == 1 or not Rect2(pos.x - 0.7, pos.y, 1.4, d.h).has_point(p): return false
		if k == "fire" or k == "boom": put_st(1)
		elif k == "sword" or k == "ram":
			hp -= 1 if k == "sword" else 2
			w.ev(["fx", "leaf", p.x, p.y, null])
			if hp <= 0: put_st(1)
		return true
	func on_st(_o: int) -> void:
		if st == 1:
			body.collision_layer = 0
			vis.visible = false
			for i in int(d.h * 2): w.view.burst(pos + Vector2(0, i * 0.5 + 0.2), Color("ff9040"), 6)
			w.sfx("burn", pos)
class Crack extends Ent:
	var hp := 3
	func setup() -> void:
		var W: float = d.get("w", 1)
		body = mk("static", Vector2(W, d.h), C.L_SOLID, false, Vector2(0, d.h / 2.0))
		var H: float = d.h
		var big: bool = d.get("big", false)
		v(Art.mesh("crack%.0f%.0f%s" % [W, H, big], func(s):
			var base := Color("6a5a5a") if big else Color("a08a70")
			for i in int(W): for j in int(H):
				for q in 2: for r in 2:
					var k := (i * 7 + j * 13 + q * 3 + r * 5) % 5
					s.at(Vector3(-W / 2 + i + 0.25 + q * 0.5, j + 0.25 + r * 0.5, 0.02 * k), Vector3(0, 0, (k - 2) * 0.05)).box(Vector3.ZERO, Vector3(0.47, 0.47, 1.9), base.darkened(0.08 * k))
			s.at(Vector3.ZERO)
			for i in 5: s.rod(Vector3(-W * 0.3 + 0.12 * i, H * (0.1 + 0.17 * i), 0.99), Vector3(-W * 0.3 + 0.12 * (i + 1) + (0.2 if i % 2 else -0.2), H * (0.1 + 0.17 * (i + 1)), 0.99), 0.03, 0.05, Color("1a1414"), 4)
			if big: s.ring(Vector3(0, H / 2, 1.0), 0.5, 0.06, Color(1.0, 0.4, 0.2, 0.5))))
	func strike(k: String, p: Vector2, _by: int) -> bool:
		var W: float = d.get("w", 1)
		if st == 1 or not Rect2(pos.x - W / 2 - 0.35, pos.y - 0.1, W + 0.7, d.h + 0.2).has_point(p): return false
		if k == "boom": put_st(1)
		elif d.get("big", false):
			if k in ["ram", "sword"]: w.ev(["fx", "clang", p.x, p.y, null])
		elif k == "ram": put_st(1)
		elif k == "sword" or k == "box":
			hp -= 1
			w.ev(["fx", "dust", p.x, p.y, null])
			if hp <= 0: put_st(1)
		return true
	func on_st(_o: int) -> void:
		if st == 1:
			body.collision_layer = 0
			vis.visible = false
			for i in int(d.h): w.view.debris(pos + Vector2(0, i + 0.5), Color("a08a70"), 8)
			w.sfx("break", pos)
			w.view.shake(0.35)

# ---------- 危险物 ----------
class Spike extends Ent:
	func setup() -> void:
		var W: float = d.w
		v(Art.mesh("spike%.1f" % W, func(s):
			for i in int(W * 2.2): for zz in 3:
				var x := -W / 2 + (i + 0.5 + 0.25 * (zz % 2)) / 2.2
				s.rod(Vector3(x, 0, -0.6 + zz * 0.6), Vector3(x + 0.05 * sin(i * 3.0), 0.75 + 0.15 * sin(i * 5.0 + zz), -0.6 + zz * 0.6), 0.13, 0.0, Color("aab0c4"), 5, false)))
		w.hazards.append(self)
	func hz(r: Rect2) -> int: return 20 if r.intersects(Rect2(pos.x - d.w / 2.0 + 0.1, pos.y, d.w - 0.2, 0.55)) else 0
class Pool extends Ent:
	func setup() -> void:
		w.pools.append(self)
		if d.k != "water": w.hazards.append(self)
		vis = w.view.liquid(d.k, pos.x, pos.y, d.w, d.h)
	func area() -> Rect2: return Rect2(pos.x - d.w / 2.0, pos.y - 1.0, d.w, d.h + 1.0)
	func hz(r: Rect2) -> int: return 25 if r.position.y < pos.y + d.h - 0.35 and r.position.x + r.size.x > pos.x - d.w / 2.0 and r.position.x < pos.x + d.w / 2.0 and r.position.y > pos.y - 2 else 0
class Crush extends Ent:
	var last := 1.0
	func setup() -> void:
		w.hazards.append(self)
		var W: float = d.w
		v(Art.mesh("crush%.1f" % W, func(s):
			s.box(Vector3(0, 0.6, 0), Vector3(W, 1.2, 1.6), ROCK)
			for q in [-1, 1]: s.box(Vector3(q * (W / 2 - 0.12), 0.6, 0.02), Vector3(0.2, 1.26, 1.7), IRON)
			for i in 4: s.rod(Vector3(-W / 2 + (i + 0.5) * W / 4, 0.05, 0.4), Vector3(-W / 2 + (i + 0.5) * W / 4, -0.25, 0.4), 0.16, 0.0, IRON, 5)
			s.rod(Vector3(0, 1.2, 0), Vector3(0, 9, 0), 0.18, 0.18, IRON, 7)))
	func k_at(tt: float) -> float: # 1 = 收起 0 = 砸下
		var q := fposmod(tt / float(d.per) + float(d.ph), 1.0) * float(d.per)
		if q < 1.55: return 1.0
		if q < 1.72: return 1.0 - pow((q - 1.55) / 0.17, 2.0)
		if q < 2.1: return 0.0
		return clampf((q - 2.1) / (float(d.per) - 2.1), 0, 1)
	func yb(k: float) -> float: return d.y + 0.3 + (d.top - 1.3) * k
	func frame(_dt: float) -> void:
		var k := k_at(w.time)
		var sh := 0.0
		if k == 1.0 and k_at(w.time + 0.4) < 1.0: sh = sin(w.time * 70) * 0.05
		vis.position = Vector3(d.x + sh, yb(k), 0)
		if k == 0.0 and last > 0:
			w.sfx("slam", pos)
			w.view.dust(pos, 8)
			if w.me and w.me.pos().distance_to(pos) < 9: w.view.shake(0.15)
			if w.host:
				for e in w.rigids():
					if e.owner_ >= 0 and absf(e.pos.x - d.x) < 1.4 and e.pos.y < d.y + 2 and e.pos.y > d.y - 1: w.ev(["rm", e.id, "x"])
		last = k
	func hz(r: Rect2) -> int:
		var k := k_at(w.time)
		var k2 := k_at(w.time + 0.03)
		if k2 > k or (k == 1.0): return 0
		return 34 if r.intersects(Rect2(d.x - d.w / 2.0 + 0.15, yb(k), d.w - 0.3, 1.2)) else 0
	func safe_for(s: float) -> bool:
		for i in 12: if k_at(w.time + s * i / 11.0) < 0.75: return false
		return true
class Jet extends Ent:
	var fl: Array = []
	var was := false
	func setup() -> void:
		w.hazards.append(self)
		v(Art.mesh("jet", func(s):
			s.lathe(Vector3(0, -0.02, 0), [Vector2(0.62, 0), Vector2(0.55, 0.16), Vector2(0.36, 0.18), Vector2(0.3, 0.02)], IRON, 12)
			s.lathe(Vector3(0, 0.02, 0), [Vector2(0.3, 0), Vector2(0, 0.02)], Color(1, 0.4, 0.1, 0.3), 10)))
		for i in 4: fl.append(w.view.flame(Vector3(pos.x, pos.y + 0.6 + i * d.h / 4.0, 0.05 * i), 2.3 - 0.3 * i))
	func on_at(tt: float) -> bool: return fposmod(tt / float(d.per) + float(d.ph), 1.0) < float(d.duty)
	func frame(_dt: float) -> void:
		var o := on_at(w.time)
		for i in 4: fl[i].visible = o
		if o and not was: w.sfx("jet", pos)
		was = o
		if not o and on_at(w.time + 0.5) and randf() < 0.4: w.view.spark(pos + Vector2(0, 0.2), 1, Color("ff9040"))
	func hz(r: Rect2) -> int:
		return 22 if on_at(w.time) and r.intersects(Rect2(pos.x - 0.4, pos.y, 0.8, d.h)) else 0
	func safe_for(s: float) -> bool:
		for i in 12: if on_at(w.time + s * i / 11.0): return false
		return true
	func free_() -> void:
		super()
		for f in fl: f.queue_free()
class Blade extends Ent:
	func setup() -> void:
		w.hazards.append(self)
		var R: float = d.r
		v(Art.mesh("blade%.1f" % R, func(s):
			s.rod(Vector3(0, 0, 0), Vector3(0, -R + 0.3, 0), 0.06, 0.06, IRON, 6)
			s.ball(Vector3.ZERO, Vector3.ONE * 0.22, BRASS, 8, 5)
			var pts := []
			for i in 11: pts.append(Vector2(cos(PI + PI * i / 10.0) * 1.0, -R + 0.1 + sin(PI + PI * i / 10.0) * 0.55))
			pts.append(Vector2(0.55, -R + 0.3))
			pts.append(Vector2(-0.55, -R + 0.3))
			s.poly(pts, -0.07, 0.07, Color("c8d0e0"), Color("8890a4"))))
	func ang(tt: float) -> float: return sin(TAU * (tt / float(d.per) + float(d.ph))) * float(d.amp)
	func tip(tt: float) -> Vector2:
		var a := ang(tt)
		return pos + Vector2(sin(a), -cos(a)) * float(d.r)
	func frame(_dt: float) -> void: vis.rotation.z = ang(w.time)
	func hz(r: Rect2) -> int: return 26 if r.grow(-0.08).has_point(tip(w.time)) or Rect2(tip(w.time) - Vector2(0.7, 0.3), Vector2(1.4, 0.6)).intersects(r.grow(-0.12)) else 0
	func safe_for(s: float) -> bool:
		for i in 14:
			var p := tip(w.time + s * i / 13.0)
			var hx: float = d.x - 1.8 + 3.6 * i / 13.0
			if absf(p.x - hx) < 1.5 and p.y < d.y - d.r + 1.7: return false
		return true
class Turret extends Ent:
	var tm := 0.0
	var hp := 3
	func setup() -> void:
		tm = float(d.ph)
		v(Art.mesh("turret", func(s):
			s.box(Vector3(0.3, 0, 0), Vector3(0.7, 1.0, 1.2), Color("4a3a4a"))
			s.lathe(Vector3.ZERO, [Vector2(0, 0)], IRON, 3)
			s.rod(Vector3(0, 0, 0.1), Vector3(-0.4, 0, 0.1), 0.24, 0.3, BRASS, 9)
			s.ball(Vector3(-0.05, 0.32, 0.5), Vector3.ONE * 0.1, Color(1, 0.3, 0.2, 0.1), 6, 4)))
	func tick(dt: float) -> void:
		if st == 1: return
		tm += dt
		if tm < float(d.per): return
		var near := false
		for h in w.heroes.values(): if not h.dead and absf(h.pos().x - pos.x) < 17 and absf(h.pos().y - pos.y) < 6: near = true
		if near:
			tm = 0
			w.shoot("bolt", pos + Vector2(d.d[0], d.d[1]) * 0.6, Vector2(d.d[0], d.d[1]) * 10.0, -1, {"dmg": 14})
	func strike(k: String, p: Vector2, _by: int) -> bool:
		if st == 1 or p.distance_to(pos) > 1.0 or k == "touch": return false
		hp -= 3 if k in ["ram", "boom", "back"] else 1
		w.ev(["fx", "clang", p.x, p.y, null])
		if hp <= 0: put_st(1)
		return true
	func on_st(_o: int) -> void:
		w.view.burst(pos, Color("ffb060"), 12)
		vis.scale = Vector3(1, 0.7, 1)
		w.sfx("break", pos)
class Wind extends Ent:
	var pt: Node3D
	func setup() -> void:
		w.winds.append(self)
		pt = w.view.windfx(Rect2(pos.x - d.w / 2.0, pos.y, d.w, d.h), Vector2(d.f[0], d.f[1]))
	func on_at(tt: float) -> bool: return not d.has("per") or fposmod(tt / float(d.per) + float(d.ph), 1.0) < float(d.duty)
	func push(p: Vector2) -> Vector2: # 加速度
		if not on_at(w.time) or not Rect2(pos.x - d.w / 2.0, pos.y, d.w, d.h).has_point(p): return Vector2.ZERO
		if d.f[1] != 0: return Vector2(0, 46)
		return Vector2(d.f[0] * 24.0, 0)
	func frame(_dt: float) -> void: pt.visible = on_at(w.time)
	func safe_for(s: float) -> bool:
		for i in 10: if on_at(w.time + s * i / 9.0): return false
		return true
	func free_() -> void: pt.queue_free()
class Chase extends Ent: # 影潮
	var k := 0.0
	var on := false
	var slow := 0.0
	func setup() -> void:
		dyn = true
		w.hazards.append(self)
		vis = w.view.shadow_wall()
		vis.visible = false
		vis.position = Vector3(pos.x, pos.y, 0.4)
	func tick(dt: float) -> void:
		var lead := -INF
		var tail := INF
		for h in w.heroes.values():
			if h.dead or h.off: continue
			lead = maxf(lead, h.pos().x)
			tail = minf(tail, h.pos().x)
		if st == 0:
			if lead > d.trig + 1.0 and lead < d.trig + 12: put_st(1)
			return
		if st == 2: return
		slow -= dt
		var v0: float = d.v * (0.35 if slow > 0 else 1.0)
		if lead - pos.x > 13: v0 *= 1.8
		pos.x += v0 * dt
		pos.y = lerpf(pos.y, w.prof_at(pos.x + 3), C.damp(2, dt))
		if pos.x > d.x1 - 0.5: put_st(2)
		if w.all_dead():
			pos.x = d.x
			put_st(0)
	func on_st(_o: int) -> void:
		vis.visible = st == 1
		if st == 1: w.sfx("roar", pos)
		if st == 2: for i in 8: w.view.burst(pos + Vector2(0, i), Color("7050a0"), 8)
	func hz(r: Rect2) -> int: return 30 if st == 1 and r.position.x < pos.x + 0.3 and r.position.x > pos.x - 14 else 0

# ---------- 光 ----------
class Optic extends Ent: # 光源、镜子、接收器
	var lit := 0.0
	var hot := false
	func setup() -> void:
		match t:
			"emit":
				v(Art.mesh("emit", func(s):
					s.lathe(Vector3(0, -0.4, 0), [Vector2(0.3, 0), Vector2(0.45, 0.15), Vector2(0.45, 0.65), Vector2(0.3, 0.8), Vector2(0, 0.85)], BRASS, 12)
					s.ball(Vector3(0, 0, 0.2), Vector3.ONE * 0.36, Color(1.0, 0.95, 0.7, 0.02), 10, 6)))
				w.view.halo(Vector3(pos.x, pos.y, 0.5), 2.6, Color(1, 0.95, 0.7, 0.6))
				if d.d[0] != 0: Art.inst(vis, Art.mesh("emleg", func(s): s.box(Vector3(0, -0.85, -0.2), Vector3(0.4, 1.0, 0.5), ROCK)))
			"mirror":
				var H: float = d.leg
				v(Art.mesh("mleg%.1f" % H, func(s): s.box(Vector3(0, -H / 2 - 0.2, -0.35), Vector3(0.35, maxf(0.1, H - 0.4), 0.35), IRON)))
				var p := Art.inst(vis, Art.mesh("mirror", func(s):
					s.box(Vector3.ZERO, Vector3(0.12, 1.5, 0.9), Color(0.8, 0.95, 1.0, 0.7))
					s.ring(Vector3.ZERO, 0.78, 0.07, BRASS, Vector3(1, 0, 0), 14)))
				p.name = "p"
				st = d.rot
				p.rotation.z = st * PI / 8
			"recv":
				v(Art.mesh("recv", func(s):
					s.ring(Vector3.ZERO, 0.55, 0.12, BRASS, Vector3(0, 0, 1), 16)
					for i in 8: s.rod(Vector3(cos(i * PI / 4), sin(i * PI / 4), 0) * 0.62, Vector3(cos(i * PI / 4), sin(i * PI / 4), 0) * 0.85, 0.07, 0.0, BRASS, 5)))
				var p := Art.inst(vis, Art.mesh("rcvc", func(s): s.ball(Vector3.ZERO, Vector3(0.42, 0.42, 0.2), Color("4a4438"), 12, 7)))
				p.name = "p"
	func normal() -> Vector2: return Vector2.from_angle(st * PI / 8)
	func usable() -> bool: return t == "mirror"
	func use(_by: int) -> void: if t == "mirror": put_st((st + 1) % 8)
	func on_st(_o: int) -> void:
		if t == "mirror": w.sfx("gear", pos)
		if t == "recv" and st == 1:
			w.sfx("chime", pos)
			vis.get_node("p").material_override = Art.toon(Color(6, 5, 3))
			w.view.halo(Vector3(pos.x, pos.y, 0.3), 3.0, Color(1, 0.9, 0.6, 0.8))
			w.view.ringfx(pos, Color("ffe9a0"))
	func tick(dt: float) -> void:
		if t == "recv" and st == 0:
			lit = lit + dt if hot else maxf(0, lit - dt)
			if lit > 0.5:
				put_st(1)
				w.ch[d.c] = true
	func frame(dt: float) -> void:
		if t == "mirror":
			var p: Node3D = vis.get_node("p")
			p.rotation.z = lerp_angle(p.rotation.z, st * PI / 8, C.damp(12, dt))

# ---------- 其他 ----------
class Ring extends Ent:
	func setup() -> void:
		v(Art.mesh("ring", func(s):
			s.ring(Vector3(0, 0, 0), 0.34, 0.07, BRASS)
			s.lathe(Vector3(0, 0.5, 0), [Vector2(0.18, 0), Vector2(0.46, 0.3), Vector2(0.5, 0.75), Vector2(0.3, 1.1), Vector2(0, 1.15)], [Color(1, 0.55, 0.2, 0.15), Color(1, 0.6, 0.25, 0.3), Color(1, 0.5, 0.22, 0.45), Color("c8402e"), Color("c8402e")], 12)
			s.rod(Vector3(0, 0.3, 0), Vector3(0, 0.55, 0), 0.03, 0.03, IRON, 5)))
		w.view.lamp(Vector3(pos.x, pos.y + 1.0, 0.7), Color("ff9c50"), 0.8)
		w.hooks.append(self)
	func frame(_dt: float) -> void: vis.position.y = pos.y + sin(w.time * 1.3 + pos.x) * 0.06
class Drum extends Ent:
	var sq := 0.0
	func setup() -> void:
		w.drums.append(self)
		v(Art.mesh("drum", func(s):
			s.lathe(Vector3(0, 0, 0), [Vector2(0.7, 0), Vector2(0.88, 0.25), Vector2(0.88, 0.35), Vector2(0.75, 0.6)], Color("b83a2a"), 16)
			s.lathe(Vector3(0, 0.6, 0), [Vector2(0.75, 0), Vector2(0, 0.03)], Color("f0dcb0"), 16)
			for i in 12: s.ball(Vector3(cos(i * TAU / 12) * 0.78, 0.55, sin(i * TAU / 12) * 0.78), Vector3.ONE * 0.05, BRASS, 5, 3)))
	func hit() -> void:
		sq = 1.0
		w.sfx("drum", pos)
		w.view.ringfx(pos + Vector2(0, 0.6), Color("ffd890"))
	func frame(dt: float) -> void:
		sq = move_toward(sq, 0, dt * 4)
		vis.scale = Vector3(1 + sq * 0.15, 1 - sq * 0.35, 1 + sq * 0.15)
class Pick extends Ent: # 灯花、灯油、残页、钥匙
	func setup() -> void:
		match t:
			"coin": v(Art.mesh("coin", func(s):
				for i in 5: s.at(Vector3(cos(i * TAU / 5), sin(i * TAU / 5), 0) * 0.12, Vector3(0, 0, i * TAU / 5)).ball(Vector3.ZERO, Vector3(0.13, 0.08, 0.05), Color(1.0, 0.8, 0.35, 0.25), 7, 4)
				s.at(Vector3.ZERO).ball(Vector3.ZERO, Vector3.ONE * 0.08, Color(1, 1, 0.8, 0.05), 6, 4)))
			"heart": v(Art.mesh("heart", func(s):
				s.lathe(Vector3(0, -0.3, 0), [Vector2(0, 0), Vector2(0.3, 0.08), Vector2(0.34, 0.3), Vector2(0.12, 0.5), Vector2(0.14, 0.62)], Color(0.4, 0.9, 0.55, 0.5), 12)))
			"scroll":
				v(Art.mesh("scroll", func(s):
					s.box(Vector3.ZERO, Vector3(0.5, 0.62, 0.04), Color(1.0, 0.95, 0.8, 0.75))
					for q in [-1, 1]: s.rod(Vector3(-0.36, q * 0.34, 0), Vector3(0.36, q * 0.34, 0), 0.06, 0.06, Color("b83a2a"), 8)
					s.box(Vector3(0, 0, 0.03), Vector3(0.24, 0.3, 0.02), Color("3a4a6a"))))
				w.view.halo(Vector3(pos.x, pos.y, 0.2), 2.4, Color(0.7, 0.9, 1, 0.45))
			"key":
				v(Art.mesh("key", func(s):
					s.ring(Vector3(0, 0.25, 0), 0.2, 0.06, Color(1.0, 0.8, 0.35, 0.6))
					s.rod(Vector3(0, 0.05, 0), Vector3(0, -0.5, 0), 0.06, 0.06, Color(1.0, 0.8, 0.35, 0.6), 6)
					s.box(Vector3(0.13, -0.42, 0), Vector3(0.2, 0.08, 0.08), Color(1.0, 0.8, 0.35, 0.6))
					s.box(Vector3(0.1, -0.25, 0), Vector3(0.16, 0.08, 0.08), Color(1.0, 0.8, 0.35, 0.6))))
				w.view.halo(Vector3(pos.x, pos.y, 0.2), 2.2, Color(1, 0.8, 0.4, 0.5))
	func tick(_dt: float) -> void:
		if st == 1: return
		var r := 1.1 if t == "coin" else 0.9
		for h in w.heroes.values():
			if h.dead: continue
			var c: Vector2 = h.pos() + Vector2(0, 0.75)
			if absf(c.x - pos.x) < r and absf(c.y - pos.y) < r + 0.3:
				put_st(1)
				w.picked(self, h)
				return
	func on_st(_o: int) -> void:
		vis.visible = st == 0
		if st == 1:
			w.sfx({"coin": "coin", "heart": "heal", "scroll": "secret", "key": "key"}[t], pos)
			w.view.burst(pos, Color("ffd070") if t != "scroll" else Color("a0e0ff"), 5 if t == "coin" else 16)
	func frame(_dt: float) -> void:
		if st == 0:
			vis.rotation.y = w.time * 2.0 + pos.x
			vis.position.y = pos.y + sin(w.time * 2.2 + pos.x) * 0.08
class Check extends Ent:
	var fl: Node3D
	var cd := 0.0
	func setup() -> void:
		v(Art.mesh("check", func(s):
			s.box(Vector3(0, 0.12, -0.7), Vector3(1.1, 0.24, 0.9), ROCK)
			s.rod(Vector3(0, 0.2, -0.7), Vector3(0, 1.3, -0.7), 0.2, 0.15, ROCK, 8)
			s.box(Vector3(0, 1.4, -0.7), Vector3(0.85, 0.16, 0.8), ROCK)
			for q in [-1, 1]: for r in [-1, 1]: s.box(Vector3(q * 0.3, 1.72, -0.7 + r * 0.28), Vector3(0.1, 0.5, 0.1), ROCK)
			s.lathe(Vector3(0, 1.98, -0.7), [Vector2(0.75, 0), Vector2(0.62, 0.12), Vector2(0.2, 0.42), Vector2(0.08, 0.6), Vector2(0, 0.66)], ROCK.darkened(0.15), 4)))
		fl = w.view.flame(Vector3(pos.x, pos.y + 1.7, -0.7), 0.9)
		fl.visible = false
	func tick(dt: float) -> void:
		cd -= dt
		for h in w.heroes.values():
			if not h.dead and absf(h.pos().x - pos.x) < 1.2 and absf(h.pos().y - pos.y) < 2.2:
				if st == 0:
					put_st(1)
					w.checkpoint(self, true)
				elif cd <= 0 and w.any_dead():
					cd = 1.0
					w.checkpoint(self, false)
				return
	func on_st(_o: int) -> void:
		fl.visible = st == 1
		if st == 1:
			w.view.lamp(Vector3(pos.x, pos.y + 1.8, 0.4), Color("ffc070"), 1.4)
			w.sfx("check", pos)
			w.view.burst(pos + Vector2(0, 1.8), Color("ffc070"), 24)
	func free_() -> void:
		super()
		fl.queue_free()
class Exit extends Ent:
	var tm := 0.0
	func setup() -> void:
		v(Art.mesh("exit", func(s):
			var r := Color("b0392b")
			for q in [-1, 1]:
				s.rod(Vector3(q * 1.7, 0, -0.9), Vector3(q * 1.55, 4.2, -0.9), 0.2, 0.17, r, 10)
				s.box(Vector3(q * 1.7, 0.15, -0.9), Vector3(0.6, 0.3, 0.6), ROCK)
				s.lathe(Vector3(q * 1.0, 2.55, -0.85), [Vector2(0.08, 0), Vector2(0.26, 0.12), Vector2(0.28, 0.45), Vector2(0.08, 0.6)], Color(1, 0.5, 0.2, 0.2), 10)
			s.box(Vector3(0, 3.6, -0.9), Vector3(4.0, 0.25, 0.3), r)
			s.poly([Vector2(-2.6, 4.2), Vector2(-2.2, 4.62), Vector2(2.2, 4.62), Vector2(2.6, 4.2), Vector2(1.9, 4.3), Vector2(-1.9, 4.3)], -1.3, -0.5, Color("3a3040"))
			s.box(Vector3(0, 3.95, -0.8), Vector3(1.3, 0.5, 0.1), Color(1.0, 0.8, 0.4, 0.5))))
		w.view.lamp(Vector3(pos.x, pos.y + 2.4, 0.5), Color("ffb070"), 1.6)
		w.view.halo(Vector3(pos.x, pos.y + 1.6, -1.2), 5.0, Color(1, 0.75, 0.4, 0.35))
	func tick(dt: float) -> void:
		if st == 2: return
		var n := 0
		var al := 0
		for h in w.heroes.values():
			if h.off: continue
			if h.dead: continue
			al += 1
			if absf(h.pos().x - pos.x) < 2.6 and absf(h.pos().y - pos.y) < 3: n += 1
		if n == 0: return
		tm += dt
		if st == 0:
			put_st(1)
			if n < al: w.ev(["msg", "有人到终点了，15 秒后全队过关"])
		if (n >= al and tm > 0.4) or tm > 15:
			put_st(2)
			w.finish()
class Talk extends Ent:
	var seen := false
	func setup() -> void:
		if t == "hint":
			v(Art.mesh("sign", func(s):
				s.box(Vector3(0, 0.5, -1.1), Vector3(0.14, 1.0, 0.14), WOOD2)
				s.box(Vector3(0, 1.25, -1.05), Vector3(1.1, 0.75, 0.12), WOOD)
				s.box(Vector3(0, 1.25, -0.98), Vector3(0.9, 0.55, 0.04), Color("f0dcb0"))
				for i in 3: s.box(Vector3(0, 1.4 - i * 0.15, -0.95), Vector3(0.65 - 0.1 * i, 0.04, 0.02), Color("5a4a3a"))))
	func frame(_dt: float) -> void:
		if seen or w.me == null: return
		if w.me.pos().x > pos.x - 3.0:
			seen = true
			if w.me.pos().x < pos.x + 25: w.talk(self)
class Arena extends Ent: # 0 未开始 1 进行中 2 结束
	var wv := 0
	var tm := 0.0
	var mine := []
	var ot := {}     # 每人在门外待了多久
	func _pull(dt: float) -> void: # 门关了还在外面的人（退出去了、刚复活、中途加入）拉进来，免得进不去
		var to := Vector2(d.x0 + 1.6, pos.y + 0.2)
		for h in w.heroes.values(): if not h.dead and not h.off and h.pos().x > d.x0 + 0.8 and h.pos().x < d.x1 - 0.3 and h.on: to = h.pos() + Vector2(0, 0.2)
		for h in w.heroes.values():
			var out_: bool = not h.dead and not h.off and (h.pos().x < d.x0 + 0.1 or h.pos().x > d.x1 + 0.1)
			ot[h.slot] = ot.get(h.slot, 0.0) + dt if out_ else 0.0
			if ot[h.slot] > 1.0:
				ot[h.slot] = 0.0
				w.ev(["tp", h.slot, to.x, to.y])
	func tick(dt: float) -> void:
		w.ch[d.o] = st != 1
		if st == 2: return
		if st == 0:
			for h in w.heroes.values():
				if not h.dead and h.pos().x > d.x0 + 4.0 and h.pos().x < d.x1 and absf(h.pos().y - pos.y) < 9:
					put_st(1)
					wv = 0
					tm = 1.0
					for o in w.heroes.values():
						if o != h and (o.pos().x < d.x0 + 0.8 or o.pos().x > d.x1): w.ev(["tp", o.slot, h.pos().x, h.pos().y + 0.2])
					return
			return
		if w.all_dead():
			for f in mine: if w.ents.has(f): w.ev(["rm", f, "poof"])
			mine.clear()
			put_st(0)
			return
		_pull(dt)
		tm -= dt
		for i in range(mine.size() - 1, -1, -1): if not w.ents.has(mine[i]): mine.remove_at(i)
		if tm > 0 or mine.size() > 0: return
		if wv >= d.waves.size():
			put_st(2)
			w.ch[d.c] = true
			w.ch[d.o] = true
			return
		var a: Array = d.waves[wv]
		wv += 1
		tm = 1.2
		for i in a.size():
			var k: String = a[i]
			var side := 1 if i % 2 == 0 else -1
			var px: float = pos.x + side * (4.0 + 1.8 * (i / 2))
			if k.begins_with("!"): mine.append(w.spawn({"t": "foe", "k": k.substr(1), "x": pos.x + 5.0, "y": pos.y + 0.05, "x0": d.x0, "x1": d.x1, "boss": true, "home": pos.y}))
			else: mine.append(w.spawn({"t": "foe", "k": k, "x": px, "y": pos.y + (3.5 if k in ["moth", "mage"] else 0.05), "x0": d.x0, "x1": d.x1, "hunt": true}))
	func on_st(_o: int) -> void:
		w.arena_state(self)

static func make(t: String) -> Ent:
	match t:
		"crate", "keg", "ball", "log", "hang", "box", "plank", "lamp", "seesaw", "swing": return Rigid.new()
		"plat": return Plat.new()
		"crumb": return Crumb.new()
		"mover": return Mover.new()
		"wheel": return Wheel.new()
		"scale": return Scale.new()
		"door": return Door.new()
		"plate": return Plate.new()
		"lever": return Lever.new()
		"bell": return Bell.new()
		"torch", "brazier": return Fire.new()
		"vine": return Vine.new()
		"crack": return Crack.new()
		"spike": return Spike.new()
		"pool": return Pool.new()
		"crush": return Crush.new()
		"jet": return Jet.new()
		"blade": return Blade.new()
		"turret": return Turret.new()
		"wind": return Wind.new()
		"chase": return Chase.new()
		"emit", "mirror", "recv": return Optic.new()
		"ring": return Ring.new()
		"drum": return Drum.new()
		"coin", "heart", "scroll", "key": return Pick.new()
		"check": return Check.new()
		"exit": return Exit.new()
		"hint", "say": return Talk.new()
		"arena": return Arena.new()
	push_error("未知物件 " + t)
	return Ent.new()
