extends Node
## 无头测试: godot --headless --fixed-fps 60 res://tests/run.tscn -- mech | levels=1-10 [v]
var g: Game
var bot: Bot
var queue: Array = []
var cur
var bad := []
var verbose := false
var limit := 0.0
var trk := ""      # trk=0,步号 打印某玩家在该步起的轨迹

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "v": verbose = true
		elif a.begins_with("trk="): trk = a.get_slice("=", 1)
		elif a.begins_with("mech"):
			var only := a.get_slice("=", 1) if a.contains("=") else ""
			for k in Mech.names():
				if only == "" or k == only: queue.append(["mech", k])
		elif a.begins_with("levels="):
			var r := a.get_slice("=", 1)
			for part in r.split(","):
				var lo := int(part.get_slice("-", 0)); var hi := int(part.get_slice("-", 1)) if part.contains("-") else lo
				for i in range(lo, hi + 1):
					if i <= Levels.count(): queue.append(["lv", i - 1])
	Net.solo()
	Net.ctrl = [1, 1, 1]
	g = Game.new(); g.visuals = false
	add_child(g)
	_next()

func _next() -> void:
	if queue.is_empty():
		print("==== 结束, 失败 %d 个: %s" % [bad.size(), bad])
		get_tree().quit(1 if bad else 0); return
	cur = queue.pop_front()
	var steps: Array
	if cur[0] == "mech":
		var m := Mech.make(cur[1])
		Levels.override = m[0]
		steps = m[1]
		g.start(0)
	else:
		Levels.override = null
		g.start(cur[1])
		steps = Solutions.get_steps(cur[1])
	bot = Bot.new(g, steps)
	bot.log_on = verbose
	limit = 0.0

func _physics_process(dt: float) -> void:
	if bot == null or g.w == null: return
	limit += dt
	bot.tick(dt)
	if trk != "" and bot.i >= int(trk.get_slice(",", 1)) and (bot.t < 1.0 or Engine.get_physics_frames() % 30 == 0):
		var tp: Player = g.w.players[int(trk.get_slice(",", 0))]
		print("    @%.2f 步%d %s v%s yaw %.2f %s hp%d %s" % [g.elapsed, bot.i, tp.global_position, tp.vel, tp.yaw, tp.grounded, tp.hp, bot.goals.get(tp.who, {}).get("pos", "")])
	if bot.fail != "" or bot.done() or limit > 600.0:
		var nm: String = str(cur[1]) if cur[0] == "mech" else "%d %s" % [cur[1] + 1, g.w.data.title]
		if bot.fail != "" or not bot.done():
			print("FAIL ", nm, " : ", bot.fail)
			bot._do("log", 0)
			bad.append(nm)
		else: print("PASS %s  (%.1fs, 死亡 %d)" % [nm, g.elapsed, g.w.stats.deaths])
		bot = null
		_next()
