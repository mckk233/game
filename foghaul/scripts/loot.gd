class_name Loot
extends RigidBody3D
var id := 0
var key := ""
var value := 0
var full := 0
var spec := ""
var frag := 0.0
var item := ""
var charge := 0
var owner_slot := -1
var disp := ""
var game
var host := false
var ext := Vector3.ONE * .2
var raft: Loot = null
var fx := {}
var pv := Vector3.ZERO
var grab_n := 0
var held_by := -1
var buf := []
var spt := 0.0
var armed := false
var last_net := 0
var last_hit := 0
var mi: MeshInstance3D
var lbl: Label3D
var base_mass := 1.0
var pw := Vector3.ZERO
var fuse := -1.0
var safe := Vector3.ZERO

func setup(g, d: Dictionary, h: bool) -> Loot:
	game = g
	host = h
	id = d.id
	key = d.k
	value = d.get("v", 0)
	full = d.get("f", value)
	charge = d.get("n", 0)
	owner_slot = d.get("s", -1)
	armed = d.get("a", false)
	var parts: Array
	if key.begins_with("i:"):
		item = key.substr(2)
		parts = Data.ITEMS[item].parts
		disp = Data.ITEMS[item].name
		mass = 1.2
		spec = "item"
	else:
		var L: Array = Data.LOOT[key]
		parts = L[Data.L.PARTS]
		disp = L[Data.L.NAME]
		mass = L[Data.L.MASS]
		frag = L[Data.L.FRAG]
		spec = L[Data.L.SPEC]
	if game.mod == "light" and spec != "raft":
		mass *= .55
	if game.mod == "brittle":
		frag = minf(1.0, frag * 1.6 + .1)
	base_mass = mass
	mi = MK.inst(parts, key)
	add_child(mi)
	var bb := mi.mesh.get_aabb()
	ext = bb.size * .5
	if spec == "raft":
		_raft_shape()
	else:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = (bb.size * .94).max(Vector3.ONE * .09)
		cs.shape = b
		cs.position = bb.get_center()
		add_child(cs)
	if spec == "wick":
		disp = "灯芯"
		var l := OmniLight3D.new()
		l.light_color = Data.PCOL[maxi(0, owner_slot)]
		l.omni_range = 4.0
		l.light_energy = 1.4
		add_child(l)
	collision_layer = LevelBuild.L_RAFT if spec == "raft" else LevelBuild.L_LOOT
	collision_mask = LevelBuild.L_WORLD | LevelBuild.L_DOOR | (LevelBuild.L_RAFT if spec == "raft" else (LevelBuild.L_LOOT | LevelBuild.L_RAFT))
	var pm := PhysicsMaterial.new()
	pm.friction = .8 if spec != "raft" else 0.05
	pm.bounce = .05
	physics_material_override = pm
	linear_damp = .1
	angular_damp = 1.2
	if host:
		contact_monitor = true
		max_contacts_reported = 4
		continuous_cd = ext.length() < .35
		if spec == "raft":
			gravity_scale = 0
			can_sleep = true
			angular_damp = 4
			center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
			center_of_mass = Vector3(0, -.2, 0)
	else:
		freeze_mode = FREEZE_MODE_KINEMATIC
		freeze = true
	position = d.p
	quaternion = d.get("q", Quaternion.IDENTITY)
	safe = d.p
	if spec == "raft":
		lbl = Label3D.new()
		lbl.font = game.font
		lbl.font_size = 56
		lbl.pixel_size = .003
		lbl.outline_size = 14
		lbl.position = Vector3(0, .56, .98) if key == "raft" else Vector3(0, .4, .53)
		lbl.rotation.x = -.5
		lbl.modulate = Color("ffd890")
		add_child(lbl)
	return self
func _raft_shape() -> void:
	for p in Data.LOOT[key][Data.L.PARTS].slice(0, 5):
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = p[2]
		cs.shape = b
		cs.position = p[1]
		add_child(cs)
func info() -> Dictionary:
	return {id=id, k=key, v=value, f=full, n=charge, s=owner_slot, p=position, q=quaternion, a=armed}
func inside(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) < ext.x and absf(l.z) < ext.z and l.y > -.25 and l.y < 1.5
func worth() -> bool:
	return value > 0 and item == "" and spec != "raft" and spec != "wick"

func host_tick(dt: float) -> void:
	for k in fx.keys():
		fx[k] -= dt
		if fx[k] <= 0:
			fx.erase(k)
			game.rpc_fx.rpc("charm_end", position, id)
	if fuse > 0:
		fuse -= dt
		if fuse <= 0:
			game.explode_item(self)
			return
	if position.y > 0 and position.y < 2.5 and game.gen.at(int(position.x), int(position.z)) != 88:
		var ring_ok := true
		for d in LevelGen.DIRS:
			if game.gen.at(int(position.x) + d.x, int(position.z) + d.y) == 88:
				ring_ok = false
		if ring_ok:
			safe = position
	if position.y < -4.5:
		game.lost_in_pit(self)
		return
	if spec == "raft":
		_raft_tick(dt)
		return
	if sleeping and grab_n == 0:
		pv = Vector3.ZERO
		return
	gravity_scale = .12 if fx.has("float") or (spec == "float" and grab_n > 0) else (.45 if game.mod == "light" else 1.0)
	mass = base_mass * (.15 if fx.has("float") else 1.0)
	var dv := (linear_velocity - pv).length()
	pv = linear_velocity
	var ms := Engine.get_physics_frames()
	if get_contact_count() > 0 and dv > 2.0 and ms - last_hit > 8:
		last_hit = ms
		game.impact(self, dv)
	raft = null
	for r in game.rafts:
		if r.inside(position):
			raft = r
			break
	if raft and grab_n == 0:
		var rv: Vector3 = raft.linear_velocity + raft.angular_velocity.cross(position - raft.position)
		var rel := linear_velocity - rv
		linear_velocity = Vector3(rv.x + rel.x * .85, linear_velocity.y, rv.z + rel.z * .85)
		pv = linear_velocity
	if spec != "" and grab_n > 0:
		_special(dt)
	if spec == "melt" and raft == null and worth():
		spt += dt
		if spt > 1.0:
			spt = 0
			game.set_value(self, value - maxi(2, int(full * .004)), false)
func _special(dt: float) -> void:
	spt += dt
	match spec:
		"noisy":
			if spt > 3.5:
				spt = 0
				game.noise(position, 13.0)
				game.rpc_snd.rpc("shriek", position, -14.0, 1.9)
		"greedy":
			if spt > 4.0:
				spt = 0
				var p = game.nearest_player(position, 1.8)
				if p:
					game.hurt(p, 6, Vector3.ZERO, "贪嘴罐")
		"heal":
			if spt > 3.0:
				spt = 0
				var p = game.nearest_player(position, 3.0)
				if p:
					game.heal(p, 2)
		"magnet":
			if spt > .1:
				spt = 0
				for o in game.objs.values():
					if o != self and o.worth() and o.base_mass < 9 and o.grab_n == 0:
						var d: Vector3 = position - o.position
						if d.length() < 3.0 and d.length() > .5:
							o.sleeping = false
							o.apply_central_impulse(d.normalized() * o.mass * 1.1)
func _raft_tick(dt: float) -> void:
	var gy: float = -99.0
	for a in [-.6, .0, .6]:
		gy = maxf(gy, minf(position.y + .5, game.gen.height_at(position.x + global_basis.z.x * a, position.z + global_basis.z.z * a)))
	if gy < -2:
		gy = 0
	var ty := gy + .42
	var moving := grab_n > 0
	if not moving:
		linear_velocity.x *= .86
		linear_velocity.z *= .86
		angular_velocity *= .8
	linear_velocity.y = clampf((ty - position.y) * 9.0, -4, 4)
	var up := global_basis.y
	var ax := up.cross(Vector3.UP)
	angular_velocity.x = ax.x * 9
	angular_velocity.z = ax.z * 9
	if moving or linear_velocity.length() > .05:
		for o in game.objs.values():
			if o.raft == self and o.sleeping:
				o.sleeping = false
	pv = linear_velocity
func raft_label(v: int) -> void:
	if lbl:
		lbl.text = "%d 文" % v if v > 0 else "空"

# ---- 客户端插值 ----
func net_push(t: int, p: Vector3, q: Quaternion) -> void:
	if buf.size() and t <= buf[-1][0]:
		return
	if buf.size() and t - buf[-1][0] > 260:
		buf = [[t - 60, position, quaternion]]
	buf.append([t, p, q])
	if buf.size() > 12:
		buf.pop_front()
func net_lerp(t: float) -> void:
	if buf.is_empty():
		return
	while buf.size() > 2 and buf[1][0] <= t:
		buf.pop_front()
	if buf.size() == 1:
		position = buf[0][1]
		quaternion = buf[0][2]
		return
	var a = buf[0]
	var b = buf[1]
	var f := clampf((t - a[0]) / float(b[0] - a[0]), 0, 1.0)
	position = a[1].lerp(b[1], f)
	quaternion = (a[2] as Quaternion).slerp(b[2], f)
	if f >= 1.0:
		buf.pop_front()
