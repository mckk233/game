class_name Bot
extends RefCounted
## 自动通关：用真实的走位、镜头朝向与界面操作执行求解器的解法。
## 三个实例各控制自己的身体，由主机逐步推进并与求解器的预期状态比对。

var g: Game
var ops := [] ## [tokens, expect]
var i := -1
var path: PackedInt32Array = []
var k := 0
var t := 0.0
var sent := false
var ok_t := 0.0
var fails := []
var ended := false
var ui_miss := 0
var _told := false
var ep: Array = [0, 0, 0]

func _init(game: Game) -> void:
	g = game
	var f := FileAccess.open("res://tests/scripts/%s.sol" % g.lv.id.replace("-", "").insert(0, "0").insert(2, "0"), FileAccess.READ)
	if f == null:
		fails.append("没有脚本")
		ended = true
		return
	for l in f.get_as_text().split("\n", false):
		var s := l.split(" ", false)
		if s[0] in ["level", "steps", "states"]:
			continue
		if s[0] == "expect":
			ops[-1][1] = l.substr(7)
		else:
			ops.append([s, ""])
	Net.bot.connect(_go)
	if Net.is_host() and not Net.solo:
		# 有人掉线重连后，把当前步骤再告诉他一次
		Net.roster_changed.connect(_again)

func _again() -> void:
	if i >= 0 and i < ops.size() and not ended and is_instance_valid(g) and not g.won:
		Net.bot_step(i)

func _go(n: int) -> void:
	if n == i:
		# 重发：自己没做成就再做一次
		if t > 3.0:
			sent = false
			path = []
		return
	i = n
	_told = false
	ep = g._epoch.duplicate()
	t = 0.0
	ok_t = 0.0
	sent = false
	path = []
	k = 0

func tick(dt: float) -> void:
	g.wish = Vector2.ZERO
	if ended:
		return
	t += dt
	if Net.is_host():
		_judge(dt)
	if i < 0 or i >= ops.size() or ended:
		return
	var o: PackedStringArray = ops[i][0]
	var b := int(o[1])
	if Net.solo and g.me != b:
		Net.take_body(b)
		return
	if b == g.me and t > 20.0 and not _told:
		_told = true
		print("  迟滞 %s 第%d步 sent=%s 走位%d 核心%s 路径%s@%d 编号%s 飞%.2f 实时%d" % [g.lv.id, i, sent, g.mover.cell, g.core.body_cell, path, k, g._epoch, g.mover.fly_t, Time.get_ticks_msec()])
	if b != g.me or sent or g.mover.flying():
		return
	if o[0] == "goto":
		_walk(ReplayOps.cell(g.core, o[2]))
	else:
		_act(o)

func _judge(dt: float) -> void:
	if i < 0:
		if t > 0.8:
			Net.bot_step(0)
		return
	if i >= ops.size():
		return
	var o: PackedStringArray = ops[i][0]
	var b := int(o[1])
	var there := true
	match o[0]:
		"pick": there = g.core.body_hold[b] != PuzzleCore.NO
		"place": there = g.core.body_hold[b] == PuzzleCore.NO
		"mount": there = g.core.body_ride[b] != PuzzleCore.NO
		"dismount": there = g.core.body_ride[b] == PuzzleCore.NO
		"swap": there = g._epoch[b] != ep[b]
	if o[0] == "goto":
		there = g.core.body_cell[b] == ReplayOps.cell(g.core, o[2]) or g._epoch[b] != ep[b] and g._why[b] == "launch" and t > 1.0
	if there and t > 0.15 and (ops[i][1] == "" or g.core.fingerprint() == ops[i][1]):
		ok_t += dt
		if ok_t > 0.25:
			if i + 1 < ops.size():
				Net.bot_step(i + 1)
			else:
				i = ops.size()
		return
	ok_t = 0.0
	if not Net.solo and int(t / 6.0) != int((t - dt) / 6.0):
		_again()
	if t > (22.0 if Net.solo else 45.0):
		fails.append("第 %d 步 [%s] 超时：%s 期望 %s  位置 %s  路径 %s@%d 走位 %s@%d 骑 %s 飞 %s" % [i, " ".join(o), g.core.fingerprint(), ops[i][1], g.core.body_cell, path, k, g.mover.p, g.mover.cell, g.core.body_ride, g.mover.fly_t])
		ended = true

func _walk(to: int) -> void:
	if path.is_empty():
		path = ReplayOps.find_path(g.core, g.me, to)
		k = 0
		if path.is_empty():
			return
	var c := path[k]
	var d := g.world.pos(c) - g.mover.p
	var v := Vector2(d.x, d.z)
	if g.mover.cell == c and v.length() < 0.22:
		k += 1
		if k >= path.size():
			sent = true
		return
	# 偏离路线（被弹开）时重新寻路
	if g.mover.cell != c and v.length() > 3.2:
		path = []
		return
	g.yaw = atan2(-v.x, -v.y)
	g.pitch = -0.15
	g.wish = Vector2(0, 1) * clampf(v.length() * 3.0, 0.3, 1.0)

func _face(c: int) -> void:
	var d := g.world.pos(c) - g.world.pos(g.core.cell_of(g.me))
	if d.length() > 0.1:
		g.yaw = atan2(-d.x, -d.z)
		g.pitch = -0.3
	else:
		g.pitch = -1.2

func _act(o: PackedStringArray) -> void:
	var op: Array
	match o[0]:
		"pick": op = ["pick", ReplayOps.cell(g.core, o[2])]
		"place":
			var p := ReplayOps.parse_place(g.core, o)
			op = ["place", ReplayOps.cell(g.core, o[2]), p[0], p[1], p[2]]
			g.sel_nodes = p[0]
			g.sel_items = p[1]
			g.sel_dev = p[2]
		"mount": op = ["mount", int(o[2])]
		"dismount": op = ["dismount", ReplayOps.cell(g.core, o[2])]
		"swap": op = ["swap"]
	if o[0] in ["pick", "place", "dismount"]:
		_face(op[1])
	if g.acts.has(o[0]) and g.acts[o[0]] == op:
		g.do_act(o[0])
		sent = true
	elif t > 6.0:
		ui_miss += 1
		print("  界面给不出操作 %s 第%d步 %s，界面给出 %s" % [g.lv.id, i, " ".join(o), g.acts])
		g._send(op)
		sent = true
