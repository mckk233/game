extends CharacterBody2D
# 英雄。自己手机上的角色由自己算移动（手感零延迟），房主负责伤害和世界
const C := preload("res://src/c.gd")
const Puppet := preload("res://src/puppet.gd")
const JV := 13.2
const SPD := [6.2, 6.8, 6.0]
var w
var slot := 0
var nick := ""
var local := false
var off := false
var hero := 0
var hps := [100.0, 100.0, 100.0]
var dead := false
var skills := {}
var face := 1
var v := Vector2.ZERO
var pad := {}
var on := false          # 站在地上
var coyote := 0.0
var jbuf := 0.0
var jumping := false
var air2 := false
var floor_id := -1       # -1 空中 -2 地形 其他=物件编号
var floor_b: Node2D
var floor_l := Vector2.ZERO
var platv := Vector2.ZERO
var push_id := -1
var push_dir := 0
var shield := false
var aim := Vector2.RIGHT
var hook := false
var hook_e = null
var hook_l := Vector2.ZERO
var hook_p := Vector2.ZERO
var hook_len := 5.0
var hook_t := 0.0
var lev := -1
var lev_to := Vector2.ZERO
var stroke := PackedVector2Array()
var rush := 0.0
var rush_cd := 0.0
var rush_hit := {}
var atk := 0.0
var combo := 0
var combo_t := 0.0
var draw_ := 0.0
var cast := 0.0
var inv := 0.0
var swim := false
var glide := false
var safe := Vector2.ZERO
var safe_t := 0.0
var drop_t := 0.0
var fallv := 0.0
var hurt_t := 0.0
var use_e = null
var hook_c := {}         # 当前可勾的点
var pu: Puppet
var vis := Node3D.new()
var hat: AnimatableBody2D
var shp: AnimatableBody2D
var net_p := Vector2.ZERO
var net_v := Vector2.ZERO
var net_age := 0.0
var t := 0.0
var ice := false
var lost := 0.0

func pos() -> Vector2: return C.mt(position)
func mid() -> Vector2: return C.mt(position) + Vector2(0, 0.85)
func rect() -> Rect2: return Rect2(position.x / C.S - 0.3, -position.y / C.S, 0.6, 1.5)
func sk(id: String) -> bool: return skills.has(id)
func mhp() -> float: return 100.0 + (25 if sk("vit") else 0) + (35 if sk("vit2") else 0)
func hp() -> float: return hps[hero]
func alive_list() -> Array: return [0, 1, 2].filter(func(i): return hps[i] > 0)

func setup(world, s: int, p: Vector2) -> void:
	w = world
	slot = s
	position = C.px(p)
	safe = p
	net_p = p
	var c := CollisionShape2D.new()
	var sh := ConvexPolygonShape2D.new()
	sh.points = PackedVector2Array([Vector2(-19, -90), Vector2(-13, -96), Vector2(13, -96), Vector2(19, -90), Vector2(19, -10), Vector2(11, 0), Vector2(-11, 0), Vector2(-19, -10)])
	c.shape = sh
	add_child(c)
	collision_layer = C.L_HERO
	collision_mask = C.L_SOLID | C.L_RIGID | C.L_THIN | C.L_SHIELD
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 14
	platform_floor_layers = 0
	platform_wall_layers = 0
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING
	max_slides = 5
	safe_margin = 0.3
	hat = AnimatableBody2D.new()
	hat.sync_to_physics = false
	var hc := CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(34, 56)
	hc.shape = hr
	hc.position = Vector2(0, -68)
	hat.add_child(hc)
	hat.collision_layer = C.L_HAT if w.host else 0
	hat.collision_mask = 0
	w.root2d.add_child(hat)
	shp = AnimatableBody2D.new()
	shp.sync_to_physics = false
	var sc := CollisionShape2D.new()
	var sr := RectangleShape2D.new()
	sr.size = Vector2(80, 14)
	sc.shape = sr
	sc.one_way_collision = true
	sc.one_way_collision_margin = 6
	shp.add_child(sc)
	shp.collision_layer = 0
	shp.collision_mask = 0
	shp.set_meta("hero", self)
	w.root2d.add_child(shp)
	add_collision_exception_with(shp)
	w.root3d.add_child(vis)
	look_as(hero)
func look_as(h: int) -> void:
	hero = h
	if pu: pu.queue_free()
	pu = Puppet.new()
	vis.add_child(pu)
	pu.make("h%d" % h)
func drop_all() -> void:
	hook = false
	hook_e = null
	lev = -1
	shield = false
	draw_ = 0
	rush = 0
	stroke.clear()
func free_() -> void:
	hat.queue_free()
	shp.queue_free()
	vis.queue_free()
	queue_free()
func warp(p: Vector2) -> void:
	position = C.px(p)
	v = Vector2.ZERO
	safe = p
	net_p = p
	floor_id = -1
	floor_b = null
	drop_all()

# ---------- 本机控制 ----------
func tick(dt: float) -> void:
	t += dt
	inv -= dt
	cast -= dt
	hurt_t -= dt
	if pad.is_empty(): return
	if dead:
		v = v.lerp(Vector2(pad.mx, pad.my) * 8.0, C.damp(6, dt))
		position += C.px(v * dt)
		var c: Vector2 = w.lead_pos()
		if pos().distance_to(c) > 12: position = position.lerp(C.px(c + Vector2(0, 2)), C.damp(3, dt))
		return
	if pad.sw >= 0 and pad.sw != hero: w.act(["sw", pad.sw])
	_carry(dt)
	_ability(dt)
	_move(dt)
	_after(dt)
func _carry(dt: float) -> void:
	platv = Vector2.ZERO
	if floor_id == -1 or floor_b == null or not is_instance_valid(floor_b): return
	var np := floor_b.global_transform * floor_l
	var dd := np - position
	if dd.length() > 0.02 and dd.length() < 48:
		platv = C.mt(dd) / dt
		var c := move_and_collide(dd, false, 0.08, true)
		if c and dd.y < 0 and c.get_normal().y > 0.5: pass
func _move(dt: float) -> void:
	var mx: float = pad.mx
	var my: float = pad.my
	var top: float = w.water_top(mid())
	swim = top > -INF
	var push_w: Vector2 = w.wind_at(mid())
	jbuf = 0.13 if pad.jp else jbuf - dt
	coyote = 0.11 if on else coyote - dt
	drop_t -= dt
	var sp: float = SPD[hero]
	if shield and on: sp *= 0.5
	if draw_ > 0: sp *= 0.6
	if lev >= 0: sp *= 0.7
	var tx := mx * sp + push_w.x * 0.17
	if hook:
		_swing(dt, mx, my)
	elif rush > 0:
		rush -= dt
		v = Vector2(face * 15.0, 0 if not on else -1.0)
		w.act_rush(self)
	elif swim:
		var sv := Vector2(mx * 4.4, my * 4.2 - (0.5 if my == 0 else 0.0))
		v = v.lerp(sv, C.damp(5, dt))
		if jbuf > 0:
			jbuf = 0
			v.y = 11.0 if pos().y + 1.15 > top else 6.0
			jumping = false
			w.sfx("swim", pos())
	else:
		var acc := (58.0 if on else 36.0) if not ice or not on else (11.0 if absf(mx) > 0.1 else 5.0)
		if hurt_t > 0: acc *= 0.25
		v.x = move_toward(v.x, tx, acc * dt)
		v.y -= C.GRAV * dt * (1.12 if v.y < 0 else 1.0)
		if push_w.y > 0:
			v.y += push_w.y * dt
			if v.y < 0: v.y = move_toward(v.y, 0, 70.0 * dt)
			v.y = minf(v.y, 8.0) if not (shield and aim.y > 0.7) else minf(v.y, 10.5)
			jumping = false
		if jumping and v.y > 0 and not pad.j: v.y -= 46.0 * dt
		if v.y <= 0: jumping = false
		glide = hero == 2 and shield and aim.y > 0.7 and not on and v.y < 0
		if glide: v.y = maxf(v.y, -3.2)
		v.y = maxf(v.y, -22)
		if jbuf > 0:
			if my < -0.6 and floor_id >= 0 and floor_b is StaticBody2D and drop_t < -0.2:
				jbuf = 0
				drop_t = 0.22
				floor_id = -1
				on = false
				coyote = 0
			elif coyote > 0:
				jbuf = 0
				coyote = 0
				v.y = JV + clampf(platv.y, 0, 4)
				v.x += clampf(platv.x, -5, 5) * 0.8
				jumping = true
				on = false
				floor_id = -1
				w.sfx("jump", pos())
				w.view.dust(pos(), 3)
			elif air2 and hero == 1 and sk("air"):
				air2 = false
				jbuf = 0
				v.y = JV * 0.92
				jumping = true
				w.view.ringfx(pos(), C.HCOL[1])
				w.sfx("jump", pos())
	collision_mask = C.L_SOLID | C.L_RIGID | C.L_SHIELD | (0 if drop_t > 0 else C.L_THIN)
	floor_snap_length = 14.0 if on and v.y <= 0.1 and not hook and not swim and rush <= 0 else 0.0
	velocity = Vector2(v.x, -v.y) * C.S
	fallv = minf(v.y, fallv) if not on else 0.0
	if on and not hook and rush <= 0 and absf(v.x) > 0.5: _step_up(dt)
	move_and_slide()
	v = C.mt(velocity)
func _step_up(dt: float) -> void: # 走路时自动迈上小台阶（木板边、机关边）
	var mot := Vector2(v.x * dt * C.S + signf(v.x) * 3.0, 0)
	if not test_move(transform, mot): return
	var up := Vector2(0, -0.45 * C.S)
	if test_move(transform, up) or test_move(transform.translated(up), mot): return
	position += up + mot
	move_and_collide(-up)
func _after(dt: float) -> void:
	var was := on
	on = is_on_floor() and not hook
	push_id = -1
	ice = false
	var fb: Node2D = null
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider() as Node2D
		if o == null: continue
		var n := c.get_normal()
		var e = o.get_meta("ent") if o.has_meta("ent") else null
		if n.y < -0.6:
			fb = o
			floor_id = e.id if e else -2
			ice = o.has_meta("ice")
		elif absf(n.x) > 0.7 and e and "mass" in e and signf(pad.mx) == -signf(n.x) and absf(pad.mx) > 0.3 and not (e.t == "plank" and absf(sin(e.rot)) < 0.7):
			push_id = e.id
			push_dir = -int(signf(n.x))
	if on:
		if fb == null: # 贴地吸附时引擎不报碰撞，自己往下探一下
			var kc := move_and_collide(Vector2(0, 14), true)
			if kc and kc.get_normal().y < -0.6:
				fb = kc.get_collider() as Node2D
				floor_id = fb.get_meta("ent").id if fb.has_meta("ent") else -2
				ice = fb.has_meta("ice")
		if fb: floor_b = fb
		if floor_b and is_instance_valid(floor_b): floor_l = floor_b.global_transform.affine_inverse() * position
		air2 = true
		if not was:
			if fallv < -7: w.view.dust(pos(), 5); w.sfx("land", pos())
			if fallv < -13 and hero == 2 and sk("quake"): w.act(["quake"])
			pu.sq = -0.2
	else:
		floor_id = -1
		floor_b = null
	# 撑上去：差一点够到边缘时推一把
	if not on and not hook and not swim and absf(pad.mx) > 0.4 and v.y < 4.0 and v.y > -9 and is_on_wall() and signf(get_wall_normal().x) == -signf(pad.mx):
		var up := Transform2D(0, position + Vector2(0, -0.36 * C.S))
		if not test_move(Transform2D(0, position), Vector2(0, -0.36 * C.S)) and not test_move(up, Vector2(signf(pad.mx) * 10, 0)): v.y = maxf(v.y, 5.6)
	# 天鼓
	if v.y < 0:
		for d in w.drums:
			if absf(d.pos.x - pos().x) < 1.0 and pos().y > d.pos.y + 0.2 and pos().y < d.pos.y + 1.0 and fallv < -1.5:
				v.y = d.d.v
				jumping = false
				on = false
				d.hit()
				w.act(["drum", d.id])
	# 危险物
	var pr := w.prof_at(pos().x) as float
	if inv <= 0:
		for z in w.hazards:
			if absf(z.pos.x - pos().x) > 60: continue
			var dm: int = z.hz(rect())
			if dm > 0:
				var pit: bool = z.d.get("pit", false) or z.t == "pool"
				inv = 1.1
				w.act(["hz", dm, z.t])
				if pit: _rescue()
				elif z.t == "chase":
					v = Vector2(10, 10)
					hurt_t = 0.25
				else: knock(Vector2((-1.0 if z.pos.x > pos().x else 1.0) * 6.5, 8))
				break
	if pos().y < pr - 7.0:
		w.act(["hz", 25, "fall"])
		inv = 1.2
		_rescue()
	if on and floor_id == -2 and not ice:
		safe_t += dt
		if safe_t > 0.25 and pos().y > pr - 0.6 and not w.hazards.any(func(z): return absf(z.pos.x - pos().x) < 30 and z.hz(rect()) > 0) and w.ground_near(pos() + Vector2(0.45, 0.1), 0.6) and w.ground_near(pos() + Vector2(-0.45, 0.1), 0.6): safe = pos()
	else: safe_t = 0
func _rescue() -> void:
	w.view.burst(mid(), C.HCOL[hero], 14)
	var p := safe
	for z in w.hazards:
		if z.t == "chase" and z.st == 1 and p.x < z.pos.x + 5: p = w.ground_ahead(z.pos.x + 6)
	warp(p + Vector2(0, 0.1))
	w.sfx("rescue", p)
func knock(k: Vector2) -> void:
	if hook: hook = false
	v = k
	hurt_t = 0.28
	on = false
	rush = 0

# ---------- 三人的本事 ----------
func _ability(dt: float) -> void:
	atk = move_toward(atk, 0, dt / 0.34)
	combo_t -= dt
	rush_cd -= dt
	if absf(pad.mx) > 0.2 and rush <= 0 and not (draw_ > 0 and absf(aim.x) > 0.1) and not (shield and pad.ba.length() > 0.3): face = 1 if pad.mx > 0 else -1
	use_e = w.near_use(self)
	if pad.up and use_e: w.act(["use", use_e.id])
	match hero:
		0: _painter(dt)
		1: _thief(dt)
		2: _knight(dt)
func _painter(_dt: float) -> void:
	if pad.ap: w.act(["box", pos().x + face * 1.5, pos().y + 0.95, 1.4]); cast = 0.4
	if pad.bp:
		var L := 9.0 if sk("long") else 7.0
		var x0 := pos().x + face * 0.5
		if on: # 面前有坑就自动从坑边搭过去
			for i in 9:
				var q := pos().x + face * (0.2 + i * 0.4)
				if not w.ground_near(Vector2(q, pos().y), 0.9):
					x0 = q - face * 0.75
					break
		w.act(["plank", x0, pos().y + 0.35, x0 + face * L, pos().y + 0.35])
		cast = 0.4
	if pad.cp and sk("lamp"): w.act(["lamp", pos().x + face * 1.6, pos().y + 0.8]); cast = 0.4
	var p: Vector2 = pad.wp
	match int(pad.wt):
		1:
			stroke.clear()
			var e = w.pick(p, self)
			if e:
				lev = e.id
				lev_to = e.pos
				w.sfx("lift", p)
			else: stroke.append(p)
		2:
			if lev >= 0:
				var o: Vector2 = p - mid()
				lev_to = mid() + o.limit_length(13)
				cast = 0.2
				face = 1 if lev_to.x > pos().x else -1
				if not w.ents.has(lev) or floor_id == lev: lev = -1
			elif not stroke.is_empty() and stroke[-1].distance_to(p) > 0.12 and stroke.size() < 220:
				stroke.append(p)
				cast = 0.2
		3:
			if lev >= 0: lev = -1
			elif stroke.size() > 2: _paint()
			stroke.clear()
func _paint() -> void: # 认笔画：直的是木板，绕圈的是箱子
	var tot := 0.0
	var r := Rect2(stroke[0], Vector2.ZERO)
	for i in range(1, stroke.size()):
		tot += stroke[i].distance_to(stroke[i - 1])
		r = r.expand(stroke[i])
	var ends := stroke[0].distance_to(stroke[-1])
	if tot < 0.6: return
	cast = 0.4
	if ends > tot * 0.62:
		var a := stroke[0]
		var b := stroke[-1]
		w.act(["plank", a.x, a.y, b.x, b.y])
	else:
		var c := r.get_center()
		w.act(["box", c.x, c.y, clampf((r.size.x + r.size.y) / 2.0, 0.9, 1.9 if sk("heavy") else 1.5)])
func aim_at(p: Vector2) -> Vector2: # 抛物线瞄准某点（满弓）
	return w.lob(mid(), p, 27.0, 12.0).normalized()
func _thief(dt: float) -> void:
	var hold: bool = pad.a or pad.wt in [1, 2]
	if hold:
		draw_ = minf(1.0, draw_ + dt * (3.2 if sk("quick") else 1.7) + (0.001 if draw_ == 0 else 0.0))
		if pad.wt > 0: aim = aim_at(pad.wp) if pad.wp.distance_to(mid()) > 0.5 else aim
		elif pad.aa.length() > 0.25: aim = pad.aa.normalized()
		else:
			var tg = w.auto_target(self)
			aim = aim_at(tg) if tg != null else Vector2(face, 0.08).normalized()
		if absf(aim.x) > 0.1: face = 1 if aim.x > 0 else -1
	elif draw_ > 0:
		var sp := lerpf(15.0, 27.0, clampf(draw_ * 1.15, 0, 1))
		w.act(["shot", mid().x + aim.x * 0.5, mid().y + aim.y * 0.5, aim.x * sp, aim.y * sp, 1 if draw_ >= 0.98 else 0])
		draw_ = 0
		w.sfx("bow", pos())
	hook_c = w.hook_target(self)
	if pad.bp:
		if hook: _unhook(false)
		elif not hook_c.is_empty():
			hook = true
			hook_e = hook_c.e
			hook_l = hook_c.l
			hook_p = hook_c.p
			hook_len = maxf(1.0, mid().distance_to(hook_p) - 0.5)
			hook_t = 0
			on = false
			floor_id = -1
			jumping = false
			w.sfx("hook", hook_p)
		else: w.sfx("no", pos())
func hook_pt() -> Vector2:
	if hook_e and "sz" in hook_e and hook_e.body: return C.mt(hook_e.body.transform * C.px(hook_l))
	if hook_e: return hook_e.pos + hook_l
	return hook_p
func _unhook(boost: bool) -> void:
	hook = false
	hook_e = null
	if boost:
		v.y = maxf(v.y, 0) * 0.6 + 8.2
		v.x *= 1.12
		air2 = true
	coyote = 0
func _swing(dt: float, mx: float, my: float) -> void:
	hook_t += dt
	if hook_e and not w.ents.has(hook_e.id):
		_unhook(false)
		return
	hook_p = hook_pt()
	var c := mid()
	var d := c - hook_p
	var L := d.length()
	hook_len = clampf(hook_len - my * dt * (8.5 if sk("rope") else 5.5), 0.95, 13.0 if sk("rope") else 10.0)
	var n := d / maxf(L, 0.01)
	var tg := Vector2(-n.y, n.x)
	v.y -= C.GRAV * dt
	v += Vector2(mx * 11.0, 0).project(tg) * dt * (1.0 if d.y < 0 else 0.2)
	v *= 1.0 - 0.12 * dt
	if L > hook_len:
		var vr := v.dot(n)
		var need := -minf((L - hook_len) * 14.0, 9.0)
		if vr > need: v += n * (need - vr)
	if absf(v.x) > 1.0 and absf(mx) > 0.2: face = 1 if mx > 0 else -1
	if hook_t > 0.3 and not w.los(c, hook_p, 0.6):
		lost += dt
		if lost > 0.25: _unhook(false)
	else: lost = 0.0
	if jbuf > 0:
		jbuf = 0
		_unhook(true)
		w.sfx("jump", pos())
	on = false
func _knight(_dt: float) -> void:
	shield = pad.b and atk <= 0.3
	if shield:
		if pad.ba.length() > 0.3:
			aim = pad.ba.normalized()
			if absf(aim.x) > 0.25: face = 1 if aim.x > 0 else -1
		elif pad.my > 0.55: aim = Vector2(0.0, 1.0)
		else: aim = Vector2(face, 0)
	var swing: bool = pad.ap
	if int(pad.wt) == 1:
		swing = true
		face = 1 if pad.wp.x > pos().x else -1
	if swing and atk < 0.35 and rush <= 0:
		combo = (combo + 1) % 3 if combo_t > 0 else 0
		combo_t = 0.75
		atk = 1.0
		shield = false
		if on: v.x = face * (4.0 if combo < 2 else 6.0)
		w.act(["melee", combo, face])
		w.sfx("swing", pos())
	if pad.cp and rush_cd <= 0 and not swim:
		rush = 0.55 if sk("rush") else 0.38
		rush_cd = 0.7 if sk("rush") else 1.3
		rush_hit.clear()
		w.sfx("rush", pos())

# ---------- 其他玩家 ----------
func remote(dt: float) -> void:
	t += dt
	atk = move_toward(atk, 0, dt / 0.34)
	inv -= dt
	net_age += dt
	var tp := net_p + net_v * minf(net_age, 0.12)
	var p := pos()
	if p.distance_to(tp) > 5: p = tp
	p = p.lerp(tp, C.damp(18, dt))
	position = C.px(p)
	v = net_v
	if hook: hook_p = hook_pt() if hook_e else hook_p
func pack(b: StreamPeerBuffer) -> void:
	b.put_u8(slot)
	b.put_u8(hero)
	b.put_u16((1 if face > 0 else 0) | (2 if on else 0) | (4 if shield else 0) | (8 if hook else 0) | (16 if swim else 0) | (32 if glide else 0) | (64 if draw_ > 0 else 0) | (128 if cast > 0 else 0) | (256 if rush > 0 else 0) | (512 if dead else 0) | (1024 if inv > 0 else 0))
	b.put_float(pos().x)
	b.put_float(pos().y)
	b.put_16(int(clampf(v.x * 200, -32000, 32000)))
	b.put_16(int(clampf(v.y * 200, -32000, 32000)))
	b.put_16(int(aim.angle() * 10000))
	b.put_16(floor_id)
	b.put_16(push_id)
	b.put_8(push_dir)
	b.put_16(lev)
	b.put_float(hook_p.x if hook else lev_to.x)
	b.put_float(hook_p.y if hook else lev_to.y)
	b.put_16(hook_e.id if hook and hook_e else -1)
static func read(b: StreamPeerBuffer) -> Dictionary:
	var d := {"slot": b.get_u8(), "hero": b.get_u8(), "f": b.get_u16(), "x": b.get_float(), "y": b.get_float()}
	d["vx"] = b.get_16() / 200.0
	d["vy"] = b.get_16() / 200.0
	d["aim"] = b.get_16() / 10000.0
	d["fl"] = b.get_16()
	d["pu"] = b.get_16()
	d["pd"] = b.get_8()
	d["lev"] = b.get_16()
	d["px"] = b.get_float()
	d["py"] = b.get_float()
	d["he"] = b.get_16()
	return d
func net_in(d: Dictionary) -> void:
	var f: int = d.f
	net_p = Vector2(d.x, d.y)
	net_v = Vector2(d.vx, d.vy)
	net_age = 0
	face = 1 if f & 1 else -1
	on = f & 2 != 0
	shield = f & 4 != 0
	hook = f & 8 != 0
	swim = f & 16 != 0
	glide = f & 32 != 0
	draw_ = 0.5 if f & 64 else 0.0
	cast = 0.2 if f & 128 else 0.0
	rush = 0.1 if f & 256 else 0.0
	aim = Vector2.from_angle(d.aim)
	floor_id = d.fl
	push_id = d.pu
	push_dir = d.pd
	lev = d.lev
	if hook:
		hook_p = Vector2(d.px, d.py)
		hook_e = w.ents.get(d.he)
	else: lev_to = Vector2(d.px, d.py)
func frame(dt: float) -> void: # 画面
	var p := pos()
	vis.position = Vector3(p.x, p.y, 0.12 * (slot - 1))
	vis.visible = not off
	pu.visible = not dead and (inv <= 0 or not local or fmod(t, 0.16) < 0.1)
	if pu.rib: pu.rib.visible = pu.visible
	pu.anim(dt, {"st": 0, "vx": v.x if not hook else 0.0, "vy": v.y, "face": face, "air": not on, "flash": clampf(hurt_t * 3, 0, 1), "slow": false, "t": t,
		"hook": hook, "shield": shield, "aim": aim, "atk": atk, "combo": combo, "cast": cast if hero == 0 else 0.0, "swim": swim, "draw": draw_})
	hat.position = position
	hat.collision_layer = C.L_HAT if w.host and not dead and not off and not (floor_id >= 0 and w.is_rigid(floor_id)) else 0
	shp.position = position + Vector2(0, -1.75 * C.S)
	shp.collision_layer = C.L_SHIELD if hero == 2 and shield and aim.y > 0.7 and on and not dead else 0
