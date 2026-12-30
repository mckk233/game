extends "res://src/ents.gd".Ent
# 影子敌人和 Boss。房主跑 AI，其他手机只看位置和状态
const C := preload("res://src/c.gd")
const Puppet := preload("res://src/puppet.gd")
# 血、速度、攻击距离、前摇、伤害、宽、高、灯花
const K := {
	"grunt": [30, 2.7, 1.5, 0.5, 12, 0.8, 1.4, 4], "archer": [22, 2.2, 9.0, 0.7, 10, 0.8, 1.4, 5], "shield": [36, 1.9, 1.5, 0.55, 14, 0.9, 1.5, 7],
	"moth": [14, 3.4, 5.0, 0.45, 9, 0.8, 0.8, 4], "bomber": [14, 4.4, 1.5, 0.75, 24, 0.8, 1.2, 5], "brute": [120, 1.7, 2.3, 0.95, 28, 1.6, 2.4, 15], "mage": [28, 2.6, 9.0, 0.7, 11, 0.8, 1.5, 9],
	"nian": [540, 3.0, 2.6, 0.7, 24, 3.0, 2.3, 90], "kite": [500, 4.0, 3.0, 0.7, 20, 2.6, 2.0, 110], "general": [740, 2.2, 3.0, 0.9, 28, 1.9, 3.0, 130], "jiao": [760, 5.0, 3.0, 0.8, 24, 2.0, 3.4, 150],
	"ape": [900, 3.2, 3.0, 0.8, 26, 2.4, 2.9, 170], "forge": [1080, 2.4, 3.0, 0.9, 28, 2.4, 3.0, 190], "umbra": [1500, 4.0, 3.0, 0.7, 26, 1.2, 2.4, 260]}
const PAT := {
	"nian": ["charge", "leap", "charge", "fan", "charge", "call:grunt"], "kite": ["swoop", "fan", "swoop", "rain", "rest"], "general": ["march", "slam", "volley", "slam", "call:shield", "march"],
	"jiao": ["dive", "fan", "dive", "wave", "dive", "lunge", "rest"], "ape": ["pound", "leap", "throw", "charge", "pound", "call:moth"], "forge": ["pillar", "charge", "fan", "pillar", "charge", "call:bomber"],
	"umbra": ["blink", "rain", "blink", "volley", "charge", "blink", "pillar", "leap", "call:mage"]}
var k := "grunt"
var hp := 30.0
var mhp := 30.0
var sz := Vector2(0.8, 1.4)
var vel := Vector2.ZERO
var face := -1
var tm := 0.0
var cd := 1.0
var tgt = null
var fly := false
var boss := false
var pu: Puppet
var slow := 0.0
var act := ""
var pi_ := 0
var ox := 0.0
var flash := 0.0
var goal := Vector2.ZERO
var airt := 0.0
var hitset := {}
var aura := 0.0
var shown := 1.0
# st: 0 站 1 走 2 前摇 3 攻击 4 受伤 5 眩晕 7 隐藏

func setup() -> void:
	k = d.k
	dyn = true
	var a: Array = K[k]
	boss = d.get("boss", false)
	var n: int = int(d.get("np", w.np)) - 1
	mhp = a[0] * w.foe_scale() * (1.0 + (0.6 if boss else 0.3) * n)
	hp = d.get("hp", mhp)
	sz = Vector2(a[5], a[6])
	fly = k in ["moth", "mage", "kite"]
	cd = 0.6 + randf()
	var b := CharacterBody2D.new()
	var c := CollisionShape2D.new()
	var s := RectangleShape2D.new()
	s.size = sz * C.S * Vector2(0.9, 1)
	c.shape = s
	c.position = C.px(Vector2(0, sz.y / 2))
	b.add_child(c)
	b.collision_layer = C.L_FOE
	b.collision_mask = C.L_SOLID | (0 if boss else C.L_RIGID) | (0 if fly else C.L_THIN)
	if fly: b.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	b.floor_snap_length = 8
	b.set_meta("ent", self)
	w.root2d.add_child(b)
	body = b
	vis = Node3D.new()
	w.root3d.add_child(vis)
	pu = Puppet.new()
	vis.add_child(pu)
	pu.make(k)
	place()
	if not d.has("quiet"): w.view.burst(pos + Vector2(0, sz.y / 2), Color("7a5ac0"), 14 if not boss else 40)
func rect() -> Rect2: return Rect2(pos.x - sz.x / 2, pos.y, sz.x, sz.y)
func mid() -> Vector2: return pos + Vector2(0, sz.y * 0.55)
func place() -> void:
	body.position = C.px(pos)
	vis.position = Vector3(pos.x, pos.y, 0)
func sync_in(p: Vector2, r: float) -> void:
	vel = (p - pos) * 60.0
	pos = p
	face = 1 if r > 0 else -1
	place()
func seek(rng_: float, dy := 5.0) -> void:
	tgt = null
	var best := rng_
	for h in w.heroes.values():
		if h.dead or h.off: continue
		var dd: Vector2 = h.pos() - pos
		if absf(dd.x) < best and (absf(dd.y) < dy or d.get("hunt", false) or boss):
			best = absf(dd.x)
			tgt = h
func go(v: Vector2) -> void:
	vel = v
	var b := body as CharacterBody2D
	b.velocity = C.px(v)
	b.move_and_slide()
	vel = C.mt(b.velocity)
	pos = C.mt(b.position)
func stun(s: float) -> void:
	if boss and not act in ["charge", "slam", "leap"]: return
	act = "stun" if boss else ""
	tm = s
	put_st(5)
func tick(dt: float) -> void:
	slow -= dt
	if pos.y < w.prof_at(pos.x) - 8:
		if boss: pos = Vector2(d.x, d.y + 1); place()
		else: w.kill_foe(self, -1); return
	if boss:
		_boss(dt)
	else: _mob(dt)
	rot = float(face)
	for q in w.pools:
		if q.d.k != "water" and q.hz(rect()) > 0 and not fly and not boss: w.damage_foe(self, 999, Vector2.ZERO, -1, "pool"); return
func _mob(dt: float) -> void:
	var a: Array = K[k]
	var on: bool = (body as CharacterBody2D).is_on_floor()
	var g := 0.0 if fly else vel.y - C.GRAV * dt
	var sm := 0.45 if slow > 0 else 1.0
	tm -= dt * sm
	cd -= dt * sm
	if st in [4, 5]:
		go(Vector2(move_toward(vel.x, 0, 14 * dt), g if not fly else move_toward(vel.y, 0, 14 * dt)))
		if tm <= 0: put_st(0)
		return
	seek(13.0 if not d.get("hunt", false) else 60.0, 6.0)
	if tgt == null:
		if st != 0: put_st(0)
		if fly: go(Vector2(0, cos(w.time * 2 + id) * 0.4))
		else: go(Vector2(move_toward(vel.x, 0, 20 * dt), g))
		return
	var tp: Vector2 = tgt.pos()
	var dx := tp.x - pos.x
	var dy := tp.y - pos.y
	match st:
		0, 1:
			face = 1 if dx > 0 else -1
			if fly:
				var want := Vector2(tp.x - face * (3.5 if k == "moth" else 5.5), tp.y + (3.0 if k == "moth" else 3.4) + sin(w.time * 2 + id) * 0.5)
				var v := (want - pos).limit_length(1.0) * float(a[1]) * sm
				go(vel.lerp(v, C.damp(4, dt)))
				if cd <= 0 and absf(dx) < 9 and w.los(mid(), tgt.mid()):
					put_st(2)
					tm = a[3]
				return
			var sp: float = a[1] * sm
			var reach: float = a[2]
			var mv := 0.0
			if k == "archer":
				if absf(dx) < 4.0: mv = -face
				elif absf(dx) > 9.5: mv = face
				if cd <= 0 and absf(dx) < 12 and w.los(mid(), tgt.mid()):
					put_st(2)
					tm = a[3]
					return
			else:
				if absf(dx) > reach * 0.75: mv = face
				if absf(dx) < reach and absf(dy) < 2.0 and cd <= 0:
					put_st(2)
					tm = a[3]
					return
			if mv != 0 and on:
				if not w.ground_near(pos + Vector2(mv * 0.8, 0), 3.0 if d.get("hunt", false) else 1.4): mv = 0
				elif (body as CharacterBody2D).is_on_wall() and dy > -1: g = 12.5
			go(Vector2(move_toward(vel.x, mv * sp, 22 * dt), g))
			var ns := 1 if absf(vel.x) > 0.3 else 0
			if ns != st: put_st(ns)
		2:
			if k == "bomber": go(Vector2(move_toward(vel.x, 0, 8 * dt), g))
			else: go(Vector2(move_toward(vel.x, 0, 30 * dt), g if not fly else move_toward(vel.y, 0, 20 * dt)))
			if tm <= 0: _hit(a, tp)
		3:
			if k == "moth": go(goal)
			else: go(Vector2(move_toward(vel.x, 0, 20 * dt), g if not fly else 0.0))
			if k == "moth":
				for h in heroes_in(rect().grow(0.15)):
					if not hitset.has(h.slot):
						hitset[h.slot] = 1
						w.hurt(h.slot, a[4], pos, "melee")
			if tm <= 0:
				put_st(0)
				cd = {"grunt": 0.9, "archer": 1.9, "shield": 1.2, "moth": 1.6, "brute": 1.6, "mage": 2.4}.get(k, 1.0) * randf_range(0.8, 1.2)
func _hit(a: Array, tp: Vector2) -> void:
	put_st(3)
	tm = 0.35
	match k:
		"grunt", "shield":
			for h in heroes_in(Rect2(pos.x + (0 if face > 0 else -1.7), pos.y - 0.2, 1.7, 1.9)): w.hurt(h.slot, a[4], pos, "melee")
		"brute":
			tm = 0.8
			w.ev(["fx", "slam", pos.x + face * 1.4, pos.y, null])
			for h in heroes_in(Rect2(pos.x + (-0.4 if face > 0 else -2.5), pos.y - 0.3, 2.9, 2.0)): w.hurt(h.slot, a[4], pos, "heavy")
		"archer":
			var t0 := mid()
			var to: Vector2 = tp + Vector2(0, 0.8)
			w.shoot("farrow", t0, w.lob(t0, to, 14.0, 12.0), -1, {"dmg": a[4], "g": 12.0})
		"moth":
			goal = (tp + Vector2(0, 0.6) - pos).normalized() * 10.0
			tm = 0.6
			hitset.clear()
		"bomber":
			w.boom(mid(), 2.3, a[4], -1, true)
			w.kill_foe(self, -1)
		"mage":
			var dir := (tp + Vector2(0, 0.8) - mid()).normalized()
			for i in 3: w.shoot("orb", mid(), dir.rotated((i - 1) * 0.28) * 6.5, -1, {"dmg": a[4]})

# ---------- Boss ----------
func next_act() -> void:
	var p: Array = PAT[k]
	act = p[pi_ % p.size()]
	pi_ += 1
	if act.begins_with("call") and w.foes().size() > 3: act = p[pi_ % p.size()]; pi_ += 1
	tm = 0.0
	ox = 0.0
	hitset.clear()
	put_st(2)
func rage() -> bool: return hp < mhp * 0.5
func rest(s: float) -> void:
	act = ""
	cd = s * (0.6 if rage() else 1.0)
	put_st(0)
func touch(dmg: int) -> void:
	for h in heroes_in(rect().grow(-0.15)):
		if not hitset.has(h.slot):
			hitset[h.slot] = 1
			w.hurt(h.slot, dmg, pos, "heavy")
func _boss(dt: float) -> void:
	var a: Array = K[k]
	var b := body as CharacterBody2D
	var g := 0.0 if fly else vel.y - C.GRAV * dt
	var x0: float = d.get("x0", d.x - 12) + 1.8
	var x1: float = d.get("x1", d.x + 12) - 1.8
	var gy: float = d.get("home", d.y)
	seek(80)
	var tp: Vector2 = tgt.pos() if tgt else Vector2((x0 + x1) / 2, gy)
	var dmg: int = a[4]
	if act == "":
		cd -= dt
		face = 1 if tp.x > pos.x else -1
		if fly: go(vel.lerp((Vector2(clampf(tp.x - face * 5, x0, x1), gy + 6.0 + sin(w.time * 1.7)) - pos).limit_length(1) * a[1], C.damp(3, dt)))
		elif k == "jiao": go(Vector2(0, g))
		else:
			var mv: float = face * a[1] * 0.6 if absf(tp.x - pos.x) > 3 else 0.0
			go(Vector2(move_toward(vel.x, mv, 14 * dt), g))
			var ns := 1 if absf(vel.x) > 0.3 else 0
			if st != ns: put_st(ns)
		if cd <= 0 and tgt: next_act()
		return
	var t0 := tm
	tm += dt * (1.25 if rage() else 1.0)
	var at := func(x: float) -> bool: return t0 < x and tm >= x
	match act.get_slice(":", 0):
		"stun":
			go(Vector2(move_toward(vel.x, 0, 20 * dt), g))
			tm = t0 - dt
			if tm <= 0: rest(0.8)
		"charge":
			if tm < 0.8:
				go(Vector2(move_toward(vel.x, 0, 30 * dt), g))
				if tm < 0.5: face = 1 if tp.x > pos.x else -1
			else:
				if st != 3: put_st(3)
				go(Vector2(face * (13.0 if rage() else 11.0), g))
				touch(dmg)
				if b.is_on_wall() or (face > 0 and pos.x > x1) or (face < 0 and pos.x < x0):
					w.ev(["fx", "slam", pos.x + face * 1.2, pos.y + 1, null])
					vel.x = -face * 3
					stun(2.4)
				elif tm > 3.5: rest(0.6)
		"leap":
			if tm < 0.55: go(Vector2(0, g))
			elif ox == 0.0:
				ox = 1.0
				put_st(3)
				go(Vector2(clampf((tp.x - pos.x) / 0.95, -13, 13), 15.5))
			else:
				go(Vector2(vel.x, g))
				touch(dmg)
				if b.is_on_floor() and tm > 0.8:
					w.ev(["fx", "slam", pos.x, pos.y, null])
					for s in [-1, 1]: w.shoot("wave", Vector2(pos.x + s * 1.2, gy + 0.1), Vector2(s * 9.0, 0), -1, {"dmg": dmg * 0.7, "life": 1.3})
					vel = Vector2.ZERO
					rest(1.3)
		"slam":
			if tm < 0.9:
				go(Vector2(move_toward(vel.x, 0, 30 * dt), g))
				if tm < 0.6: face = 1 if tp.x > pos.x else -1
			elif ox == 0.0:
				ox = 1.0
				put_st(3)
				w.ev(["fx", "slam", pos.x + face * 2.0, pos.y, null])
				for h in heroes_in(Rect2(pos.x + (-0.5 if face > 0 else -3.6), pos.y - 0.3, 4.1, 2.6)): w.hurt(h.slot, dmg, pos, "heavy")
				for s in [-1, 1]: w.shoot("wave", Vector2(pos.x + s * 1.5, gy + 0.1), Vector2(s * 8.0, 0), -1, {"dmg": dmg * 0.6, "life": 1.2})
			elif tm > 1.2:
				stun(2.6)
		"march":
			face = 1 if tp.x > pos.x else -1
			if st != 1: put_st(1)
			go(Vector2(move_toward(vel.x, face * a[1] * 1.7, 14 * dt), g))
			if absf(tp.x - pos.x) < 2.6 or tm > 3.5:
				act = "slam"
				tm = 0.0
				ox = 0.0
				put_st(2)
		"fan":
			go(Vector2(0, g if not fly else 0.0))
			face = 1 if tp.x > pos.x else -1
			if at.call(0.8) or (rage() and at.call(1.3)):
				put_st(3)
				var m := mid() + Vector2(face * sz.x * 0.4, 0.3)
				var dir := (tp + Vector2(0, 0.7) - m).normalized()
				var n := 7 if rage() else 5
				for i in n: w.shoot("fire" if k in ["nian", "forge", "kite"] else "orb", m, dir.rotated((i - (n - 1) / 2.0) * 0.2) * 7.5, -1, {"dmg": dmg * 0.55})
			if tm > 1.9: rest(1.0)
		"volley":
			go(Vector2(move_toward(vel.x, 0, 30 * dt), g))
			face = 1 if tp.x > pos.x else -1
			for i in (6 if rage() else 4):
				if at.call(0.7 + i * 0.28):
					put_st(3)
					var m := mid() + Vector2(0, 0.6)
					w.shoot("farrow", m, w.lob(m, tp + Vector2(randf_range(-1.2, 1.2), 0.7), 15.0, 12.0), -1, {"dmg": dmg * 0.5, "g": 12.0})
			if tm > 2.6: rest(1.1)
		"swoop":
			if tm < 0.7:
				go(Vector2(0, 0.8))
				face = 1 if tp.x > pos.x else -1
				goal = tp + Vector2(0, 0.1)
			elif tm < 2.3:
				if st != 3: put_st(3)
				var q := (tm - 0.7) / 1.6
				if ox == 0.0: ox = pos.x
				var ex := clampf(goal.x + (goal.x - ox) * 0.8, x0, x1)
				var np := Vector2(lerpf(ox, ex, q), lerpf(gy + 6.0, goal.y + 0.3, sin(q * PI)))
				go((np - pos) / dt)
				touch(dmg)
			else: rest(1.0)
		"rest": # 落下来喘气
			if tm < 0.2: put_st(5)
			go((Vector2(clampf(pos.x, x0, x1), gy + 0.3) - pos).limit_length(1.0) * 5.0 if fly else Vector2(0, g))
			if tm > 3.6: rest(0.8)
		"rain":
			go(Vector2(0, g if not fly else 0.0))
			for i in (9 if rage() else 6):
				if at.call(0.5 + i * 0.3):
					put_st(3)
					var rx := clampf(tp.x + randf_range(-3.5, 3.5) if i % 2 else tp.x, x0 - 1, x1 + 1)
					drop("rock" if k == "umbra" else "fire", rx, gy, dmg * 0.6)
			if tm > 3.6: rest(1.0)
		"pound":
			go(Vector2(move_toward(vel.x, 0, 30 * dt), g))
			for i in 3:
				if at.call(0.6 + i * 0.7):
					put_st(3)
					w.ev(["fx", "slam", pos.x, pos.y, null])
					for j in (4 if rage() else 3): drop("icicle", clampf(tp.x + (j - 1) * 2.4 + randf_range(-1, 1), x0 - 1, x1 + 1), gy, dmg * 0.6)
				if at.call(0.95 + i * 0.7): put_st(2)
			if tm > 2.6: rest(1.4)
		"throw":
			go(Vector2(move_toward(vel.x, 0, 30 * dt), g))
			face = 1 if tp.x > pos.x else -1
			for i in (3 if rage() else 2):
				if at.call(0.7 + i * 0.7):
					put_st(3)
					var m := mid() + Vector2(0, 1.2)
					w.shoot("rock", m, w.lob(m, tp + Vector2(0, 0.5), 12.0, 18.0), -1, {"dmg": dmg * 0.7, "g": 18.0})
				if at.call(1.0 + i * 0.7): put_st(2)
			if tm > 2.7: rest(1.1)
		"pillar":
			go(Vector2(move_toward(vel.x, 0, 30 * dt), g))
			if at.call(0.4):
				put_st(3)
				for i in (5 if rage() else 4):
					var rx := clampf(tp.x + (i - 1.5) * 3.0, x0 - 1, x1 + 1)
					w.ev(["fx", "warn", rx, gy, 1.0])
					w.later(1.0, func():
						w.ev(["fx", "pillar", rx, gy, null])
						for h in w.heroes.values(): if not h.dead and absf(h.pos().x - rx) < 0.95 and h.pos().y < gy + 4.2: w.hurt(h.slot, dmg * 0.8, Vector2(rx, gy), "fire"))
			if tm > 2.4: rest(0.9)
		"wave":
			go(Vector2(0, g))
			for i in (3 if rage() else 2):
				if at.call(0.7 + i * 0.6):
					put_st(3)
					for s in [-1, 1]: w.shoot("wave", Vector2(pos.x + s, gy + 0.1), Vector2(s * 8.5, 0), -1, {"dmg": dmg * 0.7, "life": 2.4})
			if tm > 2.6: rest(1.2)
		"lunge":
			go(Vector2(0, g))
			face = 1 if tp.x > pos.x else -1
			if at.call(0.9):
				put_st(3)
				for h in heroes_in(Rect2(pos.x + (0 if face > 0 else -5.0), gy - 0.2, 5.0, 2.2)): w.hurt(h.slot, dmg, pos, "heavy")
				w.ev(["fx", "splash", pos.x + face * 3.5, gy, null])
			if tm > 1.8: rest(0.8)
		"dive":
			if tm < 0.6:
				go(Vector2(0, g))
				if t0 == 0.0: w.ev(["fx", "splash", pos.x, gy, null])
			elif tm < 1.7:
				if st != 7:
					put_st(7)
					ox = clampf(tp.x + (5.5 if randf() < 0.5 else -5.5), x0 + 0.5, x1 - 0.5)
					pos = Vector2(ox, gy + 0.02)
					place()
				if randf() < 0.12: w.ev(["fx", "bubble", ox, gy, null])
			else:
				put_st(0)
				w.ev(["fx", "splash", pos.x, gy, null])
				touch(dmg)
				next_act()
		"blink":
			go(Vector2(0, g))
			if at.call(0.4):
				put_st(7)
				w.ev(["fx", "poof", pos.x, pos.y + 1, null])
				var nx := clampf(tp.x + (-4.5 if randf() < 0.5 else 4.5), x0, x1)
				w.later(0.5, func():
					pos = Vector2(nx, gy + 0.05)
					place()
					w.ev(["fx", "poof", nx, gy + 1, null]))
			if tm > 1.1:
				face = 1 if tp.x > pos.x else -1
				next_act()
		"call":
			go(Vector2(0, g if not fly else 0.0))
			if at.call(0.8):
				put_st(3)
				for i in 2: w.spawn({"t": "foe", "k": act.get_slice(":", 1), "x": clampf(pos.x + (3.5 if i else -3.5), x0, x1), "y": gy + (3.0 if act.ends_with("moth") or act.ends_with("mage") else 0.05), "x0": x0, "x1": x1, "hunt": true, "min": true})
			if tm > 1.6: rest(1.4)
		_: rest(1.0)
func drop(kind: String, x: float, gy: float, dmg: float) -> void:
	w.ev(["fx", "warn", x, gy, 0.8])
	w.later(0.5, func(): w.shoot(kind, Vector2(x, gy + 11), Vector2(0, -12), -1, {"dmg": dmg, "g": 14.0}))
func hidden() -> bool: return st == 7
func on_st(o: int) -> void:
	if st == 7 or o == 7: w.view.burst(mid(), Color("6050a0"), 18)
	if st == 2 and k in ["brute", "bomber"] or boss and st == 2: w.view.alert(pos + Vector2(0, sz.y + 0.5))
func frame(dt: float) -> void:
	flash = move_toward(flash, 0, dt * 5)
	aura += dt
	if w.host: vis.position = Vector3(pos.x, pos.y, 0)
	pu.visible = st != 7
	pu.anim(dt, {"st": st, "vx": vel.x, "vy": vel.y, "face": face, "air": false, "flash": flash, "slow": slow > 0, "t": aura})
