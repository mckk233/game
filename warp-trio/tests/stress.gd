extends Node
## 角色碰撞压力测试：随机贴墙走动，检测卡死/下沉
var g: Game
var n := 0
var stuck := 0
var sink := 0
var dirs := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var last := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var still := [0, 0, 0]
var seen := []
func _ready() -> void:
	Net.solo(); Net.ctrl = [1, 1, 1]
	g = Game.new(); g.visuals = false; add_child(g)
	var L := LevelData.new()
	L.map(0, 0, "WWWWWWWWWWWW\n".repeat(9))
	L.map(1, 3, "WWWWWWWWWWWW\nW....W.....W\nW.A..W..W..W\nW.......W..W\nW.B.W......W\nW...W..WW..W\nW.C........W\nW....W.....W\nWWWWWWWWWWWW")
	Levels.override = L
	g.start(0)
func _physics_process(_d: float) -> void:
	n += 1
	for i in 3:
		var p: Player = g.w.players[i]
		if n % 45 == i * 7:
			dirs[i] = Vector2.from_angle(randf() * TAU)
			if randf() < 0.2: p.jump_edge = true
		p.in_move = dirs[i]; p.yaw = 0.0
		if p.global_position.distance_to(last[i]) < 0.002 and dirs[i].length() > 0.5: still[i] += 1
		else: still[i] = 0
		if still[i] == 20:
			# 真卡死：换四个方向都动不了
			var free := 0
			for a in 8:
				var v := Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 8) * 0.2
				if not p.test_move(p.global_transform.translated(Vector3(0, 0.05, 0)), v): free += 1
			var want := Vector3(dirs[i].x, 0, -dirs[i].y)
			var slide := false
			for ax in [Vector3(signf(want.x), 0, 0), Vector3(0, 0, signf(want.z))]:
				if absf(want.dot(ax)) > 0.25 and not p.test_move(p.global_transform.translated(Vector3(0, 0.05, 0)), ax * 0.2): slide = true
			if slide:
				stuck += 1
				if seen.size() < 6: seen.append([p.global_position, dirs[i], free])
		if p.grounded and p.global_position.y < 1.999: sink += 1
		last[i] = p.global_position
	if n > 20000:
		print("卡死 %d 次  下沉帧 %d / %d  %s" % [stuck, sink, n * 3, seen])
		get_tree().quit()
