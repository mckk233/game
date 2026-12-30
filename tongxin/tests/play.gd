extends SceneTree
# 自动通关：godot --headless --fixed-fps 60 --path . -s tests/play.gd -- 1-5 [god] [diff=1] [endless=种子]
const World := preload("res://src/world.gd")
const Bot := preload("res://tests/bot.gd")
func _init() -> void: run.call_deferred()
func run() -> void:
	var list := []
	var god := false
	var diff := 1
	var seed_ := 0
	for a in OS.get_cmdline_user_args():
		if a == "god": god = true
		elif a.begins_with("diff="): diff = int(a.substr(5))
		elif a.begins_with("endless="): seed_ = int(a.substr(8))
		elif "-" in a: for i in range(int(a.get_slice("-", 0)), int(a.get_slice("-", 1)) + 1): list.append(i)
		elif a.is_valid_int(): list.append(int(a))
	var bad := 0
	for lv in list:
		var idx: int = lv - 1 if seed_ == 0 else 999 + lv
		seed(idx * 31 + 7)
		var w := World.new()
		root.add_child(w)
		w.setup(null, idx, seed_, true, {"lite": true, "diff": diff})
		w.god = god
		var dead := [0]
		var h = w.add_hero(0, "bot", true, {}, 0)
		var b := Bot.new()
		var t0 := Time.get_ticks_msec()
		if "trace" in OS.get_cmdline_user_args():
			physics_frame.connect(func():
				if is_instance_valid(w) and w.tick_n % 12 == 0 and is_instance_valid(h):
					var o := "%.1f %s on%d fl%d h%d %s |" % [w.time, h.pos().snapped(Vector2(0.01, 0.01)), int(h.on), h.floor_id, h.hero, b.cur]
					for q in w.pj.values(): o += " %s%s" % [q.k, q.p.snapped(Vector2(0.1, 0.1))]
					for e in w.ents.values(): if e.id >= 5000: o += " %s%s" % [e.t, e.pos.snapped(Vector2(0.1, 0.1))]
					print(o))
		await b.play(w, h, self)
		var sc := w.got.size()
		print("%s 第%d关 %s 用时%.0f秒(游戏) %.1f秒(实际) 残血%s 跌落%d 灯花%d 重做%d" % ["通过" if b.fails.is_empty() and w.done else "失败", lv, World.Levels.title(idx), w.time, (Time.get_ticks_msec() - t0) / 1000.0, h.hps.map(func(x): return int(x)), w.falls, w.xp, b.redos])
		for f in b.fails: print("   ", f)
		if not b.fails.is_empty() or not w.done: bad += 1
		w.queue_free()
		await process_frame
		await process_frame
	print("RESULT bad=%d/%d" % [bad, list.size()])
	quit(bad)
