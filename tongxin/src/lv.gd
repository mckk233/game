extends RefCounted
# 关卡搭建工具：光标 x 往右走，g 是当前地面高度。每个房间函数同时写出一份机器人解法（bot），测试时照着玩一遍
var x := 0
var g := 0
var cells := {}      # Vector2i -> 材质 1 地面 2 砖石 3 木 4 冰
var ents := []
var bot := []
var prof := []       # 每列基准高度，低于它 7 米算掉落
var slopes := []     # [x0, y0, x1, y1]
var rng := RandomNumberGenerator.new()
var theme := 0
var diff := 0        # 0..1 随章节递增，影响间距和敌人
var nch := 0
var rooms := []      # [名字, 起点x]
var spawn := Vector2(3, 0)
var secrets := 0
const DEEP := 11

func b(a: Array) -> void: bot.append(a)
func ch() -> String:
	nch += 1
	return "c%d" % nch
func ent(t: String, ex: float, ey: float, o := {}) -> int:
	var d := {"t": t, "x": ex, "y": ey}
	d.merge(o)
	ents.append(d)
	return ents.size() - 1
func col(h: int, m := 1) -> void:
	for y in range(h - DEEP, h): cells[Vector2i(x, y)] = m if y >= h - 1 or m != 1 else 1
	prof.append(g)
	x += 1
func flat(n: int, m := 1) -> void:
	for i in n: col(g, m)
func block(x0: int, y0: int, w: int, h: int, m := 2) -> void:
	for i in w: for j in h: cells[Vector2i(x0 + i, y0 + j)] = m
func clear(x0: int, y0: int, w: int, h: int) -> void:
	for i in w: for j in h: cells.erase(Vector2i(x0 + i, y0 + j))
# 坑：kind 空=深渊 spike=尖刺 lava=岩浆 ink=毒墨水 water=清水
func pit(n: int, kind := "") -> void:
	var a := x
	if kind == "": for i in n: prof.append(g)
	else:
		var d := {"spike": 3, "lava": 4, "ink": 4, "water": 6}[kind] as int
		for i in n:
			for y in range(g - d - 5, g - d): cells[Vector2i(x + i, y)] = 1
			prof.append(g)
		if kind == "spike": ent("spike", a + n / 2.0, g - d, {"w": n, "pit": true})
		else: ent("pool", a + n / 2.0, g - d, {"w": n, "h": d - (0.6 if kind == "water" else 1.0), "k": kind})
	x += n
func up(n: int) -> void:
	# 台阶立面要够深，避免露底
	if n > DEEP - 4: block(x, g - 4, 1, n + 4, 1)
	g += n
func slope(n: int, dh: int) -> void:
	var g0 := g
	var lo := mini(g0, g0 + dh)
	for i in n:
		g = roundi(lerpf(g0, g0 + dh, (i + 0.5) / n))
		for y in range(lo - DEEP, lo): cells[Vector2i(x, y)] = 1
		prof.append(lo)
		x += 1
	g = g0 + dh
	slopes.append([x - n, g0, x, g])
func coins(x0: float, x1: float, y: float, arc := 0.0) -> void:
	var n := maxi(2, roundi(absf(x1 - x0) / 1.1))
	for i in n:
		var k := (i + 0.5) / n
		ent("coin", lerpf(x0, x1, k), y + 4.0 * arc * k * (1 - k))
func plat(x0: float, y: float, w: float, o := {}) -> int: return ent("plat", x0 + w / 2.0, y, {"w": w}.merged(o))
func gate(on, h := 3) -> int:
	block(x, g + h, 1, 9 - h, 2)
	var id := ent("door", x + 0.5, g, {"h": h, "on": on if on is Array else [on]})
	flat(1, 2)
	return id
func room(n: String) -> void: rooms.append([n, x])

# ---------- 通用 ----------
func start() -> void:
	block(-6, g - DEEP, 6, DEEP + 14, 1)
	flat(7)
	spawn = Vector2(3, g)
func fin() -> void:
	room("fin")
	flat(4)
	ent("exit", x + 1.5, g)
	b(["go", x + 1.5])
	flat(5)
	block(x, g - DEEP, 6, DEEP + 14, 1)
	b(["exit"])
func chk() -> void:
	room("chk")
	flat(1)
	ent("check", x + 1.0, g)
	flat(3)
	b(["go", x - 2.0])
func hint(t: String) -> void: ent("hint", x + 0.5, g, {"s": t})
func say(who: int, t: String) -> void: ent("say", x + 0.5, g, {"who": who, "s": t})
# 秘密：画卷残页
func sec(k: int) -> void:
	secrets += 1
	room("sec%d" % k)
	match k:
		0: # 高处平台
			flat(6)
			plat(x - 5, g + 6, 3)
			ent("scroll", x - 3.5, g + 7)
			ent("ring", x - 0.5, g + 9)
			b(["go", x - 0.5])
		1: # 坑里的暗格，靠天鼓弹回来
			flat(3)
			var a := x
			pit(6)
			block(a, g - 9, 6, 4, 1)
			clear(a, g - 5, 6, 1)
			ent("scroll", a + 1.0, g - 4)
			ent("drum", a + 4.6, g - 5, {"v": 19.5})
			plat(a + 1.5, g, 3)
			b(["hop", a - 0.4, a + 3.0])
			b(["hop", a + 4.2, a + 6.8])
			flat(2)
		2: # 封在裂墙后面的小洞
			flat(4)
			var a := x
			up(2)
			flat(6)
			clear(a + 1, g - 2, 4, 2)
			block(a, g - 2, 1, 2, 2)
			clear(a, g - 2, 1, 2)
			ent("crack", a + 0.5, g - 2, {"h": 2})
			for i in 4: cells.erase(Vector2i(a + 1 + i, g - 1))
			plat(a + 0.0, g, 5, {"solid": true})
			ent("scroll", a + 3.4, g - 1)
			b(["go", x - 0.5])
			g -= 2
			flat(2)
			b(["go", x - 1])

# ---------- 跑跳 ----------
func run(n: int, sd := 1, kind := "") -> void:
	room("run")
	rng.seed = sd * 7919 + x
	flat(2)
	for i in n:
		match rng.randi() % 5:
			0:
				up(1 + rng.randi() % 2)
				flat(2 + rng.randi() % 3)
				if rng.randf() < 0.6: coins(x - 2, x, g + 1)
			1, 2:
				b(["hop", x - 0.4, 0]); var k := bot.size() - 1
				var a := x
				var w := 2 + rng.randi() % (3 if diff > 0 else 2)
				pit(w, kind)
				g += rng.randi() % 3 - 1
				bot[k][2] = x + 1.0
				coins(a, x, g + 1.4, 1.2)
				flat(3 + rng.randi() % 2)
			3:
				g -= 1 + rng.randi() % 2
				flat(3)
			4:
				flat(1)
				ent("spike", x + 1.0, g, {"w": 2})
				b(["hop", x - 0.5, x + 3.0])
				coins(x, x + 2, g + 2.2, 0.6)
				flat(5)
	b(["go", x - 0.5])
func stones(arr: Array, kind := "") -> void:
	room("stones")
	flat(2)
	var a := x
	var p := float(x)
	var pts := []
	for s in arr:
		p += s[0]
		plat(p, g + s[1], s[2])
		coins(p, p + s[2], g + s[1] + 1)
		pts.append(p + s[2] / 2.0)
		p += s[2]
	pit(ceili(p + 2.5) - a, kind)
	var ex := a - 0.35
	for i in arr.size():
		b(["hop", ex, pts[i]])
		ex = pts[i] + arr[i][2] / 2.0 - 0.35
	b(["hop", ex, x + 0.8])
	flat(2)
func crumble(n: int, kind := "") -> void:
	room("crumble")
	flat(2)
	var a := x
	pit(n * 4 + 2, kind)
	for i in n:
		var cx := a + 3.0 + i * 4.0
		ent("crumb", cx, g + (i % 2) * 0.8, {"w": 2.2})
		b(["hop", (a - 0.35) if i == 0 else (cx - 4.0 + 0.8), cx])
	b(["hop", a + 3.0 + (n - 1) * 4.0 + 0.8, x + 0.8])
	flat(2)
func swings(n: int, kind := "") -> void:
	room("swings")
	flat(2)
	var a := x
	pit(n * 5 + 1, kind)
	for i in n:
		var cx := a + 3.0 + i * 5.0
		ent("swing", cx, g - 0.2, {"w": 2.6, "r": 6.0})
		coins(cx - 1, cx + 1, g + 1.2)
		b(["hop", (a - 0.35) if i == 0 else (cx - 5.0 + 0.9), cx])
	b(["hop", a + 3.0 + (n - 1) * 5.0 + 0.9, x + 0.9])
	flat(2)
func movers(n: int, kind := "") -> void:
	room("movers")
	flat(2)
	var a := x
	var ids := []
	for i in n:
		var cx := a + 2.0 + i * 7.0
		ids.append(ent("mover", cx, g, {"w": 2.6, "to": [cx + 4.4, g + (1.0 if i % 2 else 0.0)], "per": 5.2 - 0.3 * diff, "ph": i * 0.5}))
	pit(n * 7 + 1, kind)
	b(["go", a - 0.7])
	b(["ride", ids, x + 0.8])
	coins(a + 1, x - 1, g + 1.6)
	flat(2)
func wheel(kind := "") -> void:
	room("wheel")
	flat(2)
	var a := x
	pit(12, kind)
	var ids := []
	for i in 4: ids.append(ent("wheel", a + 6.0, g + 0.4, {"w": 2.4, "r": 3.9, "ph": i * 0.25, "per": 13.0, "i": i}))
	coins(a + 3, a + 9, g + 5, 1.0)
	b(["go", a - 0.7])
	b(["ride", ids, x + 0.8])
	flat(2)
func climb(n: int) -> void:
	room("climb")
	flat(2)
	var a := x
	var g0 := g
	flat(7)
	for i in n - 1:
		var l := (n - i) % 2 == 0
		plat(a + (3.6 if l else 0.4), g0 + 2 * (i + 1), 3)
		b(["hop", a + (2.6 if l else 4.4) if i > 0 else a + 2.6, a + (5.0 if l else 2.0)])
		coins(a + (3.6 if l else 0.4), a + (6.6 if l else 3.4), g0 + 2 * (i + 1) + 1)
	block(a - 1, g0 + 6, 1, maxi(2, n * 2 - 2), 2)
	block(x, g0 - 5, 1, n * 2 + 5, 1)
	g += n * 2
	b(["hop", a + 5.8, x + 0.8])
	flat(3)
func drum(h: int) -> void:
	room("drum")
	flat(5)
	ent("drum", x - 1.6, g, {"v": sqrt(2 * 32.0 * (h + 1.6))})
	b(["bounce", x - 1.6, x + 1.0])
	coins(x - 1.7, x - 1.5, g + 3)
	coins(x - 1.7, x - 1.5, g + 5)
	up(h)
	flat(3)
func vent(h: int) -> void:
	room("vent")
	flat(3)
	var a := x
	flat(3)
	block(a - 1, g + 4, 1, h - 1, 2)
	ent("wind", a + 1.5, g, {"w": 3, "h": h + 2.5, "f": [0, 1]})
	for i in 3: ent("coin", a + 1.5, g + 3 + i * 2)
	block(x, g - 5, 1, h + 5, 1)
	b(["rise", a + 1.5, g + h + 0.6, x + 1.0])
	g += h
	flat(3)
func hooks(n: int, kind := "") -> void:
	room("hooks")
	flat(3)
	var a := x
	var ids := []
	for i in n:
		ids.append(ent("ring", a + 4.0 + i * 6.5, g + 6.0 + (i % 2) * 0.5))
		coins(a + 2.0 + i * 6.5, a + 6.0 + i * 6.5, g + 0.8, -0.5)
	pit(ceili(n * 6.5 + 1.5), kind)
	b(["hooks", ids, x + 1.0])
	flat(3)
func hookwall(h: int) -> void:
	room("hookwall")
	flat(6)
	var r := ent("ring", x - 0.9, g + h + 2.4)
	coins(x - 1.0, x - 0.8, g + 3)
	b(["hookup", r, x + 1.0])
	up(h)
	flat(3)
func wall(h: int) -> void:
	room("wall")
	flat(5)
	if h > 2:
		b(["box", x - 1.0, g + 0.9])
		b(["hop", x - 2.7, x - 1.0])
		b(["hop", x - 1.0, x + 0.9])
	up(h)
	coins(x, x + 3, g + 1)
	flat(3)
	b(["go", x - 1])
func gap(w: int, kind := "") -> void: # 要搭桥的宽坑
	room("gap")
	flat(4)
	var a := x
	pit(w, kind)
	if w <= 4: b(["hop", a - 0.4, x + 0.8])
	else:
		b(["go", a - 1.5])
		b(["plank", a - 0.5, g + 0.45, a + w + 0.5, g + 0.45])
		b(["go", x + 0.8])
	flat(2)
func ice(n: int) -> void:
	room("ice")
	flat(2)
	for i in n:
		flat(5, 4)
		b(["hop", x - 0.9, x + 3 + 1.6])
		var a := x
		pit(3, "spike")
		coins(a, x, g + 1.4, 1.2)
	flat(5, 4)
	flat(2)
func timed(t := 7.0) -> void:
	room("timed")
	var c := ch()
	flat(3)
	var l := ent("lever", x - 0.5, g, {"c": c, "hold": t})
	flat(2)
	b(["go", x - 2.5])
	b(["use", l, c])
	for i in 2:
		var a := x
		pit(3)
		b(["hop", a - 0.4, x + 0.8])
		flat(3)
	flat(1)
	gate(c)
	flat(1)
	b(["go", x - 0.5])
	flat(1)
func lift(h: int) -> void: # 踩上去就升的灯笼台
	room("lift")
	flat(3)
	var a := x
	pit(4)
	block(a, g - 7, 4, 3, 1)
	var id := ent("mover", a + 2.0, g, {"w": 3.6, "to": [a + 2.0, g + h], "ride": 1, "spd": 3.0})
	coins(a + 1.9, a + 2.1, g + 3)
	coins(a + 1.9, a + 2.1, g + 5)
	block(x, g - 5, 1, h + 5, 1)
	b(["hop", a - 0.4, a + 2.0])
	b(["lift", id, g + h, x + 1.0])
	g += h
	flat(3)

# ---------- 机关 ----------
func plate() -> void:
	room("plate")
	var c := ch()
	flat(5)
	var k := ent("crate", x - 1.0, g + 0.7, {"s": 1.4})
	flat(5)
	ent("plate", x - 0.5, g, {"c": c, "w": 1.8})
	b(["push", k, x - 0.6])
	b(["ch", c])
	flat(4)
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func plate_up(h := 4) -> void: # 机关板在高台上
	room("plate_up")
	var c := ch()
	flat(5)
	var a := x
	flat(2)
	block(a, g, 2, h, 2)
	clear(a, g, 2, h)
	plat(a - 0.3, g + h, 2.6, {"solid": true, "legs": h})
	ent("plate", a + 1.0, g + h, {"c": c, "w": 1.8})
	flat(4)
	b(["box", a + 1.0, g + h + 1.3])
	b(["ch", c])
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func plates2(h := 3) -> void:
	room("plates2")
	var c := ch()
	var d := ch()
	flat(4)
	ent("plate", x + 0.5, g, {"c": c, "w": 1.8})
	b(["go", x - 2.0])
	b(["box", x + 0.5, g + 1.2])
	flat(6)
	plat(x - 1.2, g + h, 2.6, {"solid": true, "legs": h})
	ent("plate", x + 0.1, g + h, {"c": d, "w": 1.8})
	b(["hop", x - 7.2, x - 3.4])
	b(["box", x + 0.1, g + h + 1.3])
	flat(5)
	gate([c, d])
	b(["ch", c])
	b(["ch", d])
	b(["go", x + 1.0])
	flat(2)
func lever_up(h := 4) -> void: # 高处拉杆：爬上去、射、或用绳子
	room("lever_up")
	var c := ch()
	flat(8)
	plat(x - 3.0, g + h, 2.4)
	ent("lever", x - 1.8, g + h, {"c": c})
	b(["go", x - 7.0])
	b(["shoot", x - 1.8, g + h + 0.6, c])
	flat(2)
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func bell_bridge(kind := "") -> void:
	room("bell_bridge")
	var c := ch()
	flat(5)
	var a := x
	pit(9, kind)
	ent("bell", a + 7.0, g + 4.5, {"c": c})
	ent("mover", a + 4.5, g - 3.6, {"w": 8.6, "to": [a + 4.5, g - 0.02], "on": [c], "spd": 2.5})
	b(["go", a - 2.0])
	b(["shoot", a + 7.0, g + 4.5, c])
	b(["wait", 2.2])
	b(["go", x + 0.8])
	flat(2)
func bells(n: int) -> void:
	room("bells")
	var c := ch()
	flat(4)
	var a := x
	flat(9)
	var pos := [Vector2(2.5, 7.4), Vector2(5.5, 6.4), Vector2(8.0, 3.9), Vector2(-0.6, 6.6)]
	var ord := [2, 0, 1, 3] if n == 4 else [1, 2, 0]
	b(["go", a - 1.0])
	for k in n:
		var i: int = ord[k]
		ent("bell", a + pos[i].x, g + pos[i].y, {"c": c, "seq": k + 1, "n": n})
	for k in n: b(["shoot", a + pos[ord[k]].x, g + pos[ord[k]].y, "%s_%d" % [c, k + 1]])
	flat(1)
	gate(c)
	b(["ch", c])
	b(["go", x + 1.0])
	flat(2)
func fire(n := 1) -> void: # 箭穿过火把点燃远处火盆
	room("fire")
	flat(4)
	var a := x
	ent("torch", a + 2.0, g, {"h": 1.9})
	flat(10)
	var on := []
	b(["go", a - 1.0])
	for i in n:
		var c := ch()
		on.append(c)
		var by := g + [3.7, 5.0][i] as float
		var bx := a + [7.6, 9.4][i] as float
		if i == 1: by = g + 1.0 + (9.4 + 0.4) * (0.95 / 2.4)
		ent("brazier", bx, by - 0.3, {"c": c, "leg": by - 0.3 - g})
		var sx := bx - (by - g - 1.0) / (0.95 / 3.0) if i == 0 else a - 0.4
		b(["go", sx])
		b(["shoot", bx, by, c])
	flat(1)
	gate(on)
	b(["go", x + 1.0])
	flat(2)
func vine() -> void:
	room("vine")
	flat(4)
	var a := x
	ent("torch", a + 1.6, g, {"h": 1.2})
	flat(6)
	block(x, g + 3, 1, 6, 2)
	var v := ent("vine", x + 0.5, g, {"h": 3})
	flat(1, 2)
	b(["go", a - 1.0])
	b(["shoot", x - 0.6, g + 1.1, "!%d" % v])
	b(["wait", 1.2])
	b(["go", x + 1.0])
	flat(2)
func rope() -> void: # 射断绳子，石头砸机关
	room("rope")
	var c := ch()
	flat(7)
	ent("plate", x - 0.5, g, {"c": c, "w": 2.0, "need": 8})
	ent("hang", x - 0.5, g + 5.2, {"s": 1.4, "top": g + 9.5, "m": 4.0})
	b(["go", x - 5.5])
	b(["shoot", x - 0.5, g + 7.2, c])
	b(["hop", x - 2.6, x + 1.6])
	flat(4)
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func ropebridge(kind := "") -> void: # 射断绳子，石桥落下
	room("ropebridge")
	flat(8)
	var a := x
	pit(6, kind)
	var h := ent("hang", a + 3.0, g + 3.4, {"s": 1.0, "sw": 8.0, "sh": 0.7, "top": g + 10.5})
	b(["go", a - 5.0])
	b(["shoot", a + 3.0, g + 8.2, "#%d" % h])
	b(["wait", 1.4])
	b(["go", x + 0.8])
	flat(3)
func seesaw(kind := "") -> void:
	room("seesaw")
	flat(3)
	var a := x
	pit(10, kind)
	ent("seesaw", a + 5.0, g - 0.2, {"w": 8.4})
	coins(a + 1, a + 9, g + 1.4, 0.4)
	b(["hop", a - 0.35, a + 2.4])
	b(["hop", a + 8.0, x + 0.9])
	flat(3)
func scale(h := 5) -> void: # 天平：左盘压重物，右盘升人
	room("scale")
	flat(9)
	var a := x
	pit(4)
	block(a, g - 8, 4, 3, 1)
	ent("spike", a + 2.0, g - 5, {"w": 4, "pit": true}) # 掉到盘子底下会被救回来
	var id := ent("scale", a - 5.0, g + 0.25, {"x2": a + 2.0, "w": 3.6, "h": h})
	block(x, g - 5, 1, h + 5, 1)
	b(["hop", a - 0.4, a + 2.0])
	b(["scale", id, a - 5.0, g + h, x + 1.0])
	g += h
	flat(3)
func crack(big := false) -> void:
	room("crack")
	flat(6)
	block(x, g + 3, 2, 6, 2)
	ent("crack", x + 1.0, g, {"h": 3, "w": 2, "big": big})
	if not big: b(["charge", x + 1.0, ents.size() - 1])
	flat(2, 2)
	b(["go", x + 1.0])
	flat(2)
func keg() -> void:
	room("keg")
	flat(5)
	var k := ent("keg", x - 1.5, g + 0.6)
	flat(5)
	block(x, g + 3, 2, 6, 2)
	var w := ent("crack", x + 1.0, g, {"h": 3, "w": 2, "big": true})
	b(["push", k, x - 1.2])
	b(["go", x - 6.0])
	b(["keg", k, w, x])
	flat(2, 2)
	b(["go", x + 1.0])
	flat(2)
func crushers(n: int) -> void:
	room("crushers")
	flat(2)
	var a := x
	flat(n * 4 + 1, 2)
	block(a, g + 6, n * 4 + 1, 3, 2)
	for i in n:
		var cx := a + 2.5 + i * 4.0
		var id := ent("crush", cx, g, {"w": 2.0, "top": 6.0, "per": 3.0, "ph": i * 0.37})
		b(["pass", id, cx - 1.9, cx + 1.9])
	coins(a + 1, x - 1, g + 1)
	flat(2)
func jets(n: int) -> void:
	room("jets")
	flat(2)
	for i in n:
		var id := ent("jet", x + 1.0, g, {"h": 4.0, "per": 3.2, "duty": 0.42, "ph": i * 0.31, "d": [0, 1]})
		b(["pass", id, x - 0.6, x + 2.6])
		flat(4, 2)
	flat(1)
func blades(n: int, kind := "") -> void:
	room("blades")
	flat(2)
	var a := x
	pit(n * 4 + 1, kind)
	plat(a - 0.1, g, x - a + 0.2, {"solid": true, "bridge": true})
	for i in n:
		var cx := a + 2.5 + i * 4.0
		var id := ent("blade", cx, g + 6.4, {"r": 5.4, "per": 3.2 - 0.15 * diff, "ph": i * 0.23, "amp": 1.0})
		b(["pass", id, cx - 1.8, cx + 1.8])
	coins(a + 1, x - 1, g + 1)
	flat(2)
func turret(n := 1) -> void:
	room("turret")
	flat(10)
	for i in n: ent("turret", x + 0.1, g + 1.0 + i * 4.0, {"d": [-1, 0], "per": 1.7, "ph": i * 0.8})
	b(["shieldgo", x - 1.3])
	b(["hop", x - 1.3, x + 0.8])
	up(2)
	block(x, g - 2, 1, 2, 2)
	flat(3)
func boulder(n := 14) -> void:
	room("boulder")
	flat(3)
	hint("上面有东西在响……快跑！")
	flat(2)
	var a := x
	ent("ball", a - 5.0, g + 9.0, {"s": 1.9, "trig": a + 1.5})
	slope(n, -n / 3)
	flat(3)
	b(["go", x - 2.0])
	var p := x
	b(["hop", x - 0.4, x + 4.8])
	pit(4)
	coins(p, x, g + 1.5, 1.2)
	flat(3)
func logs(n: int, kind := "ink") -> void:
	room("logs")
	flat(2)
	var a := x
	for i in n:
		var cx := a + 2.8 + i * 4.2
		ent("log", cx, g - 0.8, {"sw": 2.8, "sh": 0.7})
		b(["hop", (a - 0.35) if i == 0 else (cx - 4.2 + 0.9), cx])
		coins(cx - 1, cx + 1, g + 0.8)
	pit(ceili(n * 4.2 + 1.4), kind)
	b(["hop", a + 2.8 + (n - 1) * 4.2 + 0.9, x + 0.9])
	flat(2)
func dive(w: int) -> void:
	room("dive")
	flat(2)
	var a := x
	pit(w + 6, "water")
	block(a + 3, g - 3, w, 12, 2)
	for i in w: ent("coin", a + 3.5 + i, g - 4.4)
	b(["swim", [[a + 1.5, g - 1.0], [a + 1.6, g - 4.9], [a + 3 + w + 1.4, g - 4.9], [a + 3 + w + 1.4, g - 1.2]], x + 0.8])
	flat(2)
func pool(w: int) -> void:
	room("pool")
	flat(2)
	var a := x
	pit(w, "water")
	for i in 3: ent("coin", a + w * (i + 1) / 4.0, g - 3)
	b(["swim", [[a + 1.5, g - 1.0], [x - 1.0, g - 1.2]], x + 0.8])
	flat(2)
func mirror(n := 1) -> void: # 光束 + 转镜
	room("mirror")
	var c := ch()
	flat(4)
	var a := x
	flat(12)
	ent("emit", a - 1.5, g + 1.3, {"d": [1, 0]})
	if n == 1:
		var m := ent("mirror", a + 6.0, g + 1.3, {"rot": 3, "leg": 1.3})
		ent("recv", a + 6.0, g + 7.5, {"c": c})
		b(["go", a + 6.0])
		b(["use", m, c])
	else:
		var m := ent("mirror", a + 4.0, g + 1.3, {"rot": 4, "leg": 1.3})
		var m2 := ent("mirror", a + 4.0, g + 5.1, {"rot": 4, "leg": 1.3})
		plat(a + 2.6, g + 3.8, 2.8)
		ent("recv", a + 10.6, g + 5.1, {"c": c})
		b(["go", a + 4.0])
		b(["use", m, c + "a"])
		b(["go", a - 1.0])
		b(["box", a + 1.6, g + 0.9])
		b(["hop", a + 0.0, a + 1.6])
		b(["hop", a + 1.6, a + 3.6])
		b(["use", m2, c])
		ents[m]["hit"] = c + "a"
		ents[m]["hitd"] = [0, 1]
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func beam() -> void: # 用盾牌反射光
	room("beam")
	var c := ch()
	flat(5)
	var a := x
	flat(10)
	ent("emit", a + 2.0, g + 8.5, {"d": [0, -1]})
	ent("recv", a + 8.6, g + 5.0, {"c": c})
	b(["shield", a + 2.0, a + 8.6, g + 5.0, c])
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func key(h := 4) -> void:
	room("key")
	var c := ch()
	flat(3)
	var a := x
	flat(9)
	plat(a + 3.4, g + h - 0.2, 3.0)
	ent("key", a + 5.0, g + h + 0.6, {"c": c})
	ent("ring", a + 7.5, g + h + 3.5)
	b(["box", a + 2.4, g + 0.9])
	b(["hop", a + 0.6, a + 2.4])
	b(["hop", a + 2.4, a + 4.3])
	b(["go", a + 5.0])
	b(["ch", c])
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func gust(n: int, kind := "") -> void:
	room("gust")
	flat(2)
	for i in n:
		var a := x
		var id := ent("wind", a + 1.5, g - 1, {"w": 6.0, "h": 7, "f": [-1, 0], "per": 4.4, "duty": 0.5, "ph": i * 0.4})
		pit(3, kind)
		b(["passhop", id, a - 0.4, x + 1.0])
		flat(3)
		block(x - 1, g, 1, 1, 2)
	b(["go", x + 0.5])
	flat(2)
func chase(n: int) -> void:
	room("chase")
	flat(4)
	var a := x
	var id := ent("chase", a - 12.0, g, {"trig": a, "x1": 0, "v": 3.4 + diff * 0.5})
	hint("影潮来了——别回头，往前跑！")
	rng.seed = x * 31 + n
	flat(3)
	for i in n:
		match rng.randi() % 3:
			0:
				b(["hop", x - 0.4, x + 3 + 1.0])
				pit(3)
			1:
				up(1)
				flat(1)
			2:
				g -= 1
		flat(4)
		coins(x - 3, x, g + 1)
	ents[id]["x1"] = x + 1.0
	b(["go", x])
	flat(4)
func updraft_gap(kind := "") -> void: # 上升气流托着滑过大坑
	room("updraft")
	flat(3)
	var a := x
	pit(13, kind)
	ent("wind", a + 2.8, g - 5, {"w": 3.2, "h": 12, "f": [0, 1]})
	ent("wind", a + 9.0, g - 5, {"w": 3.4, "h": 12, "f": [0, 1]})
	for i in 4: ent("coin", a + 2 + i * 3, g + 3.5)
	b(["glide", a - 0.4, [[a + 2.8, g + 5.0], [a + 9.0, g + 5.0]], x + 1.0])
	flat(2)

# ---------- 战斗 ----------
func foes(arr: Array) -> void:
	room("foes")
	var a := x
	flat(5 + arr.size() * 3)
	for i in arr.size(): ent("foe", a + 6.0 + i * 3.0, g, {"k": arr[i]})
	b(["fight", a - 1.0, x + 2.0])
	b(["go", x - 0.5])
func arena(waves: Array) -> void:
	room("arena")
	var c := ch()
	var o := ch()
	flat(1)
	gate(o)
	var a := x
	flat(18)
	plat(a + 3.0, g + 2.3, 3.4)
	plat(a + 11.6, g + 2.3, 3.4)
	ent("arena", a + 9.0, g, {"x0": a, "x1": x, "waves": waves, "c": c, "o": o})
	ent("heart", a + 9.0, g + 0.8)
	b(["go", a + 6.0])
	b(["fightch", a, x, c])
	gate(c)
	b(["go", x + 1.0])
	flat(2)
func boss(k: String) -> void:
	room("boss")
	var c := ch()
	var o := ch()
	flat(1)
	gate(o)
	var a := x
	flat(26, 2)
	plat(a + 3.6, g + 2.4, 3.6)
	plat(a + 18.8, g + 2.4, 3.6)
	ent("ring", a + 9.0, g + 7.0)
	ent("ring", a + 17.0, g + 7.0)
	ent("arena", a + 13.0, g, {"x0": a, "x1": x, "waves": [["!" + k]], "c": c, "o": o, "boss": k})
	b(["go", a + 6.0])
	b(["fightch", a, x, c])
	gate(c)
	b(["go", x + 1.0])
	flat(2)
