extends RefCounted
# 机器人玩家：只通过 pad（摇杆、按钮、触屏笔画）操作，按房间写好的解法逐步通关
const C := preload("res://src/c.gd")
var w
var h
var tree: SceneTree
var fails := []
var redos := 0
var log_ := false
var chw = null            # 联机测试：机关通道以房主的世界为准
var tmo := 0.0
var cur := ""
var hold_j := 0

func pad0() -> Dictionary: return {"mx": 0.0, "my": 0.0, "j": false, "jp": false, "a": false, "ap": false, "aa": Vector2.ZERO, "b": false, "bp": false, "ba": Vector2.ZERO, "cp": false, "up": false, "sw": -1, "wt": 0, "wp": Vector2.ZERO}
func tk() -> void:
	if hold_j > 0:
		hold_j -= 1
		h.pad.j = true
	else: h.pad.j = false
	await tree.physics_frame
	tmo -= 1.0 / 60
	for k in ["jp", "ap", "bp", "cp", "up"]: h.pad[k] = false
	h.pad.sw = -1
	if h.pad.wt == 3: h.pad.wt = 0
	if h.pad.wt == 1: h.pad.wt = 2
func P() -> Vector2: return h.pos()
func jump(n := 40) -> void:
	h.pad.jp = true
	hold_j = n
func wait(t: float) -> void:
	h.pad.mx = 0.0
	h.pad.my = 0.0
	for i in int(t * 60): await tk()
func sw(k: int) -> void:
	for i in 60:
		if h.hero == k and not h.dead: return
		if h.hps[k] <= 0: return
		h.pad.sw = k
		h.pad.mx = 0.0
		await tk()
func go(x: float, tol := 0.25, run := false) -> bool:
	var st := 0
	var lx := P().x
	while tmo > 0:
		var dx := x - P().x
		if (absf(dx) < tol and (h.on or run or h.swim or w.wind_at(h.mid()).y > 0)) or (run and dx < 0.1): break
		h.pad.mx = clampf(dx * 3.0, -1, 1)
		if absf(h.pad.mx) < 0.35: h.pad.mx = 0.35 * signf(dx)
		if absf(P().x - lx) < 0.008: st += 1
		else: st = 0
		lx = P().x
		if st > 10 and h.on:
			jump()
			st = 0
		await tk()
	if not run: h.pad.mx = 0.0
	return tmo > 0
func ground(n := 90) -> void:
	for i in n:
		if h.on or tmo <= 0: return
		await tk()
func hop(x0: float, target: Callable) -> bool:
	for tr in 5:
		if tmo <= 0: return false
		if absf(P().x - x0) > 0.6 or not h.on:
			await ground()
			await go(x0 - 0.9 if P().x < x0 else x0, 0.3)
		var stk := 0
		while tmo > 0 and P().x < x0 - 0.12:
			h.pad.mx = 1.0
			stk = stk + 1 if absf(h.v.x) < 0.3 else 0
			if stk > 8 and h.on:
				jump()
				stk = 0
			await tk()
		await ground(30)
		var y0 := P().y
		jump()
		var air := 0
		while tmo > 0:
			var tx: float = target.call()
			var dx := tx - P().x
			h.pad.mx = clampf(dx * 2.2 - h.v.x * 0.12, -1, 1)
			await tk()
			air += 1
			if air > 6 and h.on: break
			if air > 200: break
		h.pad.mx = 0.0
		if absf(P().x - target.call()) < 1.7:
			for i in 7: await tk()
			return true
	return false
func okch(c: String) -> bool:
	if c.begins_with("!") or c.begins_with("#"):
		var e = w.ents.get(int(c.substr(1)))
		return e == null or e.st == 1
	return (chw if chw else w).ch.get(c, false)
func draw(pts: Array) -> void:
	h.pad.wt = 1
	h.pad.wp = pts[0]
	await tk()
	for i in range(1, pts.size()):
		var n := maxi(1, int((pts[i] as Vector2).distance_to(pts[i - 1]) / 0.3))
		for k in n:
			h.pad.wt = 2
			h.pad.wp = (pts[i - 1] as Vector2).lerp(pts[i], float(k + 1) / n)
			await tk()
	h.pad.wt = 3
	await tk()
func box(x: float, y: float) -> void:
	await sw(0)
	await ground()
	h.pad.mx = 0.0
	var s := 0.7
	await draw([Vector2(x - s, y - s), Vector2(x - s, y + s), Vector2(x + s, y + s), Vector2(x + s, y - s), Vector2(x - s + 0.1, y - s)])
	await wait(0.9)
func platforms(ids: Array) -> Array: return ids.map(func(i): return w.ents[i])
func shoot(x: float, y: float, c: String) -> bool:
	await sw(1)
	await ground()
	for i in 7:
		if okch(c): return true
		h.pad.mx = 0.0
		h.pad.wt = 1
		h.pad.wp = Vector2(x, y)
		await tk()
		for k in 42:
			h.pad.wt = 2
			await tk()
		h.pad.wt = 3
		await tk()
		for k in 100:
			if okch(c): return true
			await tk()
	return false
func fight(x0: float, x1: float) -> void:
	var acd := 0
	var bt := 0
	var y0 := P().y
	while tmo > 0:
		bt = bt + 1 if P().x < x0 - 1.2 or P().y < y0 - 2.5 else 0
		if bt > 420: # 被打回去了
			tmo = 0
			h.pad.b = false
			return
		var f = null
		var bd := 1e9
		for e in w.foes():
			if e.pos.x > x0 - 6 and e.pos.x < x1 + 5 and e.st != 7:
				var d: float = e.pos.distance_to(P()) + (6.0 if e.fly else 0.0)
				if d < bd: bd = d; f = e
		if f == null:
			h.pad.mx = 0.0
			h.pad.b = false
			if w.foes().filter(func(e): return e.pos.x > x0 - 6 and e.pos.x < x1 + 5).is_empty(): return
			await tk()
			continue
		if h.dead: await tk(); continue
		var fl: bool = f.fly and f.pos.y > P().y + 1.2 or f.pos.y > P().y + 2.5
		if f.pos.x < x0 - 1.0 and P().x < x0 + 2.0: fl = true # 别为了追怪退回坑里，用箭
		if (fl and h.hps[1] > 0) or (h.hps[2] <= 0 and h.hps[1] > 0):
			if h.hero != 1: await sw(1)
			h.pad.mx = 0.0
			if absf(f.pos.x - P().x) > 11 and not (f.pos.x < P().x and P().x < x0 + 1.0): h.pad.mx = signf(f.pos.x - P().x)
			h.pad.wt = 1 if acd <= 0 else 2
			h.pad.wp = f.mid() + f.vel * 0.25
			await tk()
			acd += 1
			if acd > 26:
				h.pad.wt = 3
				h.pad.wp = f.mid() + f.vel * 0.25
				await tk()
				acd = 0
			continue
		if h.hero != 2 and h.hps[2] > 0: await sw(2)
		h.pad.wt = 0
		var dx: float = f.pos.x - P().x
		var reach: float = 1.2 + f.sz.x * 0.4
		var danger: bool = f.st in [2, 3] and absf(dx) < 4.5
		if f.k == "bomber" and f.st == 2: h.pad.mx = -signf(dx); h.pad.b = false
		elif danger and (f.boss or f.st == 2):
			h.pad.b = true
			h.pad.ba = Vector2(signf(dx), 0)
			h.pad.mx = 0.0
			if f.boss and f.act == "charge" and f.st == 3 and absf(dx) < 3.6 and h.on: jump(50); h.pad.mx = signf(dx)
		else:
			h.pad.b = false
			if absf(dx) > reach: h.pad.mx = signf(dx)
			else:
				h.pad.mx = signf(dx) * 0.25
				if h.face != int(signf(dx)): h.pad.mx = signf(dx)
				acd -= 1
				if acd <= 0:
					h.pad.ap = true
					acd = 16
				if f.k in ["shield"] and h.rush_cd <= 0: h.pad.cp = true
			if P().x < x0 and h.pad.mx < 0: h.pad.mx = 0.0
			if h.is_on_wall() and h.on: jump()
			if f.pos.y > P().y + 1.6 and h.on and absf(dx) < 3: jump()
			if f.pos.y < P().y - 1.5 and h.on and h.floor_id >= 0: # 站在薄平台上，怪在脚下：下去
				h.pad.my = -1.0
				jump(1)
			else: h.pad.my = 0.0
		await tk()
	h.pad.b = false
func ride(ids: Array, xl: float) -> bool:
	var bank: float = w.prof_at(xl)
	while tmo > 0 and P().x < xl - 1.2:
		await ground()
		var on_e = null
		for e in platforms(ids): if h.floor_id == e.id: on_e = e
		var edge: float = P().x + 0.3 if on_e == null else on_e.pos.x + on_e.d.w / 2.0
		var best = null
		if xl - 0.6 - edge < 3.3 and on_e != null and P().y > bank - 1.2: best = "bank"
		elif on_e != null and on_e.t == "wheel": pass
		else:
			for e in platforms(ids):
				if e == on_e: continue
				var gap: float = e.pos.x - e.d.w / 2.0 - edge
				var dy: float = e.pos.y - P().y
				if e.pos.x > P().x + 0.5 and gap < 2.9 and gap > -0.4 and dy < (1.6 if e.t != "wheel" else 0.9) and dy > (-3.0 if e.t != "wheel" else -1.6): best = e
		if best == null:
			if on_e: h.pad.mx = clampf((on_e.pos.x + 0.5 - P().x) * 2.0, -1, 1)
			else: h.pad.mx = 0.0
			await tk()
			continue
		var x0 := P().x
		if on_e: x0 = P().x
		if best is String: await hop(x0, func(): return xl)
		else: await hop(x0, func(): return best.pos.x)
	return tmo > 0
func hooks(ids: Array, xl: float) -> bool:
	await sw(1)
	for tr in 5:
		if tmo <= 0: return false
		var r0 = w.ents[ids[0]]
		await go(r0.pos.x - 4.6)
		h.pad.mx = 1.0
		await tk()
		var ok := true
		jump(12)
		for i in ids.size():
			var r = w.ents[ids[i]]
			var g := 0
			while tmo > 0 and not h.hook and g < 80:
				h.pad.mx = 1.0
				if g > 5 and not h.hook_c.is_empty() and h.hook_c.e == r: h.pad.bp = true
				await tk()
				g += 1
			if not h.hook: ok = false; break
			g = 0
			while tmo > 0 and h.hook and g < 700:
				g += 1
				h.pad.mx = 1.0 if h.v.x > -0.5 else -1.0
				h.pad.my = 0.5 if h.mid().y < r.pos.y - 4.5 else 0.0
				var last: bool = i == ids.size() - 1
				var far: bool = P().x > r.pos.x + (1.9 if last else 1.6) and h.v.x > 1.5 and h.v.y > 0.2
				if far: jump(30)
				await tk()
			h.pad.my = 0.0
		if ok:
			for i in 200:
				h.pad.mx = clampf((xl - P().x) * 2.0, -1, 1)
				await tk()
				if h.on and i > 5: break
			h.pad.mx = 0.0
			if P().x > xl - 1.5: return true
		await ground()
	return false

func step(s: Array) -> bool:
	match s[0]:
		"go": return await go(s[1])
		"wait": await wait(s[1]); return true
		"hop": return await hop(s[1], func(): return s[2])
		"box": await box(s[1], s[2]); return true
		"plank":
			await sw(0)
			await ground()
			h.pad.mx = 0.0
			await draw([Vector2(s[1], s[2]), Vector2(s[3], s[4])])
			await wait(0.9)
			return true
		"shoot": return await shoot(s[1], s[2], s[3])
		"ch":
			while tmo > 0 and not okch(s[1]): await tk()
			return okch(s[1])
		"use":
			var e = w.ents[s[1]]
			await go(e.pos.x, 0.5)
			for i in 10:
				if okch(s[2]): return true
				h.pad.up = true
				await tk()
				await wait(0.8)
			return okch(s[2])
		"charge":
			await sw(2)
			for i in 4:
				await go(s[1] - 3.4)
				h.pad.mx = 1.0
				await tk()
				await tk()
				h.pad.cp = true
				for k in 90: await tk()
				if w.ents[s[2]].st == 1: return true
			return false
		"push":
			var e = w.ents[s[1]]
			await sw(2)
			await go(e.pos.x - 1.3, 0.3)
			while tmo > 0 and e.pos.x < s[2] - 0.15:
				h.pad.mx = 1.0
				await tk()
			await wait(0.4)
			return tmo > 0
		"keg":
			var e = w.ents[s[1]]
			await sw(1)
			for i in 6:
				if w.ents[s[2]].st == 1: return true
				await shoot(e.pos.x, e.pos.y, "#%d" % s[1])
				for k in 200:
					if w.ents[s[2]].st == 1: break
					await tk()
			return w.ents[s[2]].st == 1
		"shieldgo":
			await sw(2)
			while tmo > 0 and P().x < s[1]:
				h.pad.b = true
				h.pad.ba = Vector2(1, 0)
				h.pad.mx = 1.0
				await tk()
			h.pad.b = false
			h.pad.ba = Vector2.ZERO
			return tmo > 0
		"shield":
			await sw(2)
			var n := Vector2(1, 0)
			var tx: float = s[1]
			for i in 4:
				var c := Vector2(s[1], P().y + 0.85 + n.y * 0.5)
				var r := (Vector2(s[2], s[3]) - c).normalized()
				n = (r - Vector2(0, -1)).normalized()
				tx = s[1] - n.x * 0.5
			await go(tx, 0.08)
			while tmo > 0 and not okch(s[4]):
				h.pad.b = true
				h.pad.ba = n
				await tk()
			h.pad.b = false
			h.pad.ba = Vector2.ZERO
			return okch(s[4])
		"fight":
			await fight(s[1], s[2])
			await sw(1)
			return tmo > 0
		"fightch":
			while tmo > 0 and not okch(s[3]):
				await fight(s[1], s[2])
				h.pad.wt = 0
				if h.pos().x < s[1] + 3: await go(s[1] + 6)
				await tk()
			h.pad.b = false
			return okch(s[3])
		"ride": return await ride(s[1], s[2])
		"lift":
			var e = w.ents[s[1]]
			while tmo > 0 and P().y < s[2] - 0.15:
				h.pad.mx = clampf(e.pos.x - P().x, -1, 1)
				await tk()
			return await hop(P().x, func(): return s[3])
		"scale":
			var e = w.ents[s[1]]
			await sw(0)
			for k in [-0.95, 0.95]: await box(s[2] + k, s[3] + 1.5)
			while tmo > 0 and e.k < 0.97: await tk()
			return await hop(P().x, func(): return s[4])
		"pass", "passhop":
			var e = w.ents[s[1]]
			await go(s[2], 0.2)
			if s[0] == "pass":
				while tmo > 0 and not e.safe_for((s[3] - s[2]) / 6.0 + 0.2): await tk()
				return await go(s[3], 0.3, true)
			while tmo > 0 and not e.safe_for(1.2): await tk()
			return await hop(s[2], func(): return s[3])
		"hooks": return await hooks(s[1], s[2])
		"hookup":
			var r = w.ents[s[1]]
			await sw(1)
			for tr in 4:
				await ground()
				await go(r.pos.x - 1.2)
				h.pad.mx = 1.0
				await tk()
				h.pad.mx = 0.0
				for i in 30:
					h.pad.my = 1.0
					if not h.hook and not h.hook_c.is_empty() and h.hook_c.e == r: h.pad.bp = true
					await tk()
					if h.hook: break
				for i in 200:
					h.pad.my = 1.0
					await tk()
					if h.hook_len <= 1.0: break
				await wait(0.3)
				h.pad.my = 1.0
				for i in 25:
					h.pad.mx = 1.0
					h.pad.my = 1.0
					await tk()
				h.pad.my = 0.0
				jump(30)
				for i in 90:
					h.pad.mx = clampf((s[2] - P().x) * 2.0, -1, 1)
					await tk()
					if h.on: break
				h.pad.mx = 0.0
				if P().x > r.pos.x + 0.6 and h.on: return true
			return false
		"swim":
			for p in s[1]:
				while tmo > 0:
					var d: Vector2 = Vector2(p[0], p[1]) - (P() + Vector2(0, 0.85))
					if d.length() < 0.7: break
					h.pad.mx = clampf(d.x * 2, -1, 1)
					h.pad.my = clampf(d.y * 2, -1, 1)
					if h.on and absf(d.x) > 0.5 and absf(h.v.x) < 0.1: jump()
					await tk()
			h.pad.my = 1.0
			var n := 0
			while tmo > 0 and not (h.on and P().x > s[2] - 0.7):
				h.pad.mx = 1.0
				n += 1
				if n % 20 == 0: jump(20)
				await tk()
			h.pad.my = 0.0
			h.pad.mx = 0.0
			return tmo > 0
		"rise":
			await go(s[1], 0.3)
			while tmo > 0 and P().y < s[2]:
				h.pad.mx = clampf((s[1] - P().x) * 2, -1, 1)
				await tk()
			while tmo > 0 and not (h.on and P().x > s[3] - 0.9):
				h.pad.mx = clampf((s[3] - P().x) * 2, -1, 1)
				await tk()
			h.pad.mx = 0.0
			return tmo > 0
		"bounce":
			var ty: float = w.prof_at(s[2])
			for tr in 4:
				await go(s[1] - 2.0)
				h.pad.mx = 1.0
				jump(30)
				var bounced := false
				for i in 260:
					var tx: float = s[1] if not bounced or P().y < ty + 0.2 else s[2]
					h.pad.mx = clampf((tx - P().x) * 2.5, -1, 1)
					await tk()
					if h.v.y > 13.5: bounced = true
					if bounced and h.on and P().y > ty - 0.5: break
				h.pad.mx = 0.0
				if P().y > ty - 0.5: return true
			return false
		"glide":
			for tr in 4:
				await go(s[1] - 1.0)
				while P().x < s[1] - 0.1 and tmo > 0:
					h.pad.mx = 1.0
					await tk()
				jump()
				var good := true
				for p in s[2]:
					var g := 0
					while g < 300 and not (absf(P().x - p[0]) < 0.8 and P().y > p[1]):
						h.pad.mx = clampf((p[0] - P().x) * 2 - h.v.x * 0.1, -1, 1)
						await tk()
						g += 1
						if h.on and g > 20: good = false; break
					if not good: break
				if good:
					for i in 200:
						h.pad.mx = clampf((s[3] - P().x) * 2, -1, 1)
						await tk()
						if h.on: break
				h.pad.mx = 0.0
				if P().x > s[3] - 1.2 and h.on: return true
			return false
		"exit":
			while tmo > 0 and not w.done: await tk()
			return w.done
	push_error("未知步骤 " + str(s))
	return false
func limit(s: Array) -> float: return {"fightch": 200.0, "fight": 60.0, "bells": 40.0, "shoot": 25.0, "ride": 60.0, "hooks": 45.0, "scale": 30.0, "keg": 40.0, "pass": 14.0, "exit": 20.0}.get(s[0], 22.0)
func play(world, hero, tr) -> void:
	w = world
	h = hero
	tree = tr
	h.pad = pad0()
	tmo = 5
	await wait(0.3)
	var steps: Array = w.L.bot
	var sx := []        # 每步开始时的位置：被击退回去后，从那一段重做
	var redo := {}
	var i := 0
	while i < steps.size():
		if w.done: break
		var s: Array = steps[i]
		tmo = limit(s)
		cur = str(s)
		if sx.size() == i: sx.append(P())
		var good: bool = await step(s)
		h.pad = pad0()
		hold_j = 0
		if not good and s[0] == "go" and P().x > s[1] + 2.0: good = true # 被打到前面去了，不必退回来
		if not good:
			var j := i
			while j > 0 and (sx[j].x > P().x + 1.0 or sx[j].y > P().y + 2.5): j -= 1
			if j < i and j > i - 9 and redo.get(i, 0) < 3:
				redo[i] = redo.get(i, 0) + 1
				i = j
				redos += 1
				continue
			var rn := ""
			for r in w.L.rooms: if r[1] <= P().x + 1: rn = r[0]
			fails.append("第%d关 步骤%d/%d %s 房间%s 位置%s 英雄%d hp%s" % [w.idx + 1, i, steps.size(), s, rn, P().snapped(Vector2(0.1, 0.1)), h.hero, h.hps])
			_recover(steps, i, s)
			tmo = 3
			await wait(0.3)
		i += 1
func _recover(steps: Array, i: int, s: Array) -> void:
	var hw = chw if chw else w
	for a in s: if a is String and a.begins_with("c") and a.length() > 1 and a.substr(1, 1).is_valid_int(): hw.ch[a] = true
	if s[0] == "keg": hw.ev(["st", s[2], 1])
	if s[0] == "charge": hw.ev(["st", s[2], 1])
	if s[0] == "shoot" and s[3][0] in "!#": hw.ev(["st", int(s[3].substr(1)), 1])
	var x := -1.0
	match s[0]:
		"hop": x = s[2]
		"hooks", "ride", "hookup", "bounce", "swim": x = s[2]
		"lift", "rise", "pass", "passhop", "glide": x = s[3]
		"scale": x = s[4]
		"go": x = s[1]
	if x > 0:
		var p := Vector2(x, w.prof_at(x))
		h.warp(p + Vector2(0, 0.3))
