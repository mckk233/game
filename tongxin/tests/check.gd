extends SceneTree
# 编译检查 + 关卡数据检查：godot --headless --path . -s tests/check.gd
func _init() -> void:
	var bad := 0
	for f in DirAccess.get_files_at("res://src"):
		if f.ends_with(".gd"):
			var s = load("res://src/" + f)
			if s == null or not s.can_instantiate():
				print("FAIL ", f); bad += 1
	var Ls = load("res://src/levels.gd")
	for i in Ls.count():
		var l = Ls.build(i)
		var kinds := {}
		for r in l.rooms: kinds[r[0]] = 1
		print("%2d %s 宽%d 实体%d 房间%d 秘密%d 种类%d" % [i + 1, Ls.title(i), l.x, l.ents.size(), l.rooms.size(), l.secrets, kinds.size()])
		if l.secrets != 1: print("  秘密数", l.secrets)
		if l.prof.size() != l.x: print("FAIL prof ", l.prof.size()); bad += 1
	for i in 12:
		var l = Ls.build(1000 + i, 42)
		print("无尽 %d 宽%d 房间%d" % [i, l.x, l.rooms.size()])
	print("CHECK ", "OK" if bad == 0 else "BAD %d" % bad)
	quit(bad)
