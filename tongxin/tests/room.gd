extends SceneTree
# 单房间调试：-- 房间名 参数JSON [trace] [n=次数] [diff=难度段]
const World := preload("res://src/world.gd")
const Bot := preload("res://tests/bot.gd")
const Lv := preload("res://src/lv.gd")
func _init() -> void: run.call_deferred()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	var tr := "trace" in a
	var df := 0
	for s in a: if s.begins_with("diff="): df = int(s.substr(5))
	var specs := []
	for s in a: if s.begins_with("["): specs.append(JSON.parse_string(s))
	var bad := 0
	for sp in specs:
		var args: Array = sp.slice(1).map(func(v): return int(v) if v is float and v == floor(v) else v)
		if sp[0] == "stones": args = [sp[1].map(func(q): return q.map(func(v): return int(v) if v == floor(v) else v))] + sp.slice(2)
		var w := World.new()
		root.add_child(w)
		var L = Lv.new()
		L.diff = df
		L.start()
		L.callv(sp[0], args)
		L.fin()
		w.set_meta("L", L)
		w.setup_custom(L, true)
		w.god = not "hard" in a
		if "smash" in a: for e in w.ents.values(): if e.t == "seesaw": w.later(1.0, func(): e.body.angular_velocity = 25.0) # 猛撞一下
		var h = w.add_hero(0, "bot", true, {}, 0)
		var b := Bot.new()
		var done := [false]
		var f := func(): await b.play(w, h, self); done[0] = true
		f.call()
		var n := 0
		while not done[0]:
			await physics_frame
			n += 1
			if "ents" in a and n % 20 == 0:
				var o := "%.1f " % w.time
				for e in w.ents.values(): if e.dyn: o += "%s%d%s%s " % [e.t + "%.2f " % e.rot, e.st, e.pos.snapped(Vector2(0.01, 0.01)), "" if e.t != "scale" else " L%.1f R%.1f" % [e.load_on(e.L, e.d.y + e.d.h * (1 - e.k)), e.load_on(e.R, e.d.y + e.d.h * e.k)]]
				print(o)
			if tr and n % 6 == 0: print("%.2f %s v%s on%s fl%d hero%d hook%s wt%d mx%.1f | %s" % [w.time, h.pos().snapped(Vector2(0.01, 0.01)), h.v.snapped(Vector2(0.1, 0.1)), int(h.on), h.floor_id, h.hero, h.hook, h.pad.get("wt", 0), h.pad.get("mx", 0), b.cur])
		print("%s %s %.0f秒 跌落%d" % ["通过" if b.fails.is_empty() else "失败", sp, w.time, w.falls])
		for q in b.fails: print("    ", q)
		if not b.fails.is_empty(): bad += 1
		w.queue_free()
		await process_frame
	quit(bad)
