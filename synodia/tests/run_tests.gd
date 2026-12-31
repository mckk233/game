extends SceneTree
## 规则一致性测试：逐条回放求解器生成的脚本，每一步都比对完整状态。
## 用法: godot --headless --path synodia -s tests/run_tests.gd -- [sol|walk] [关卡前缀]

var fails := 0
var checks := 0

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ext := args[0] if args.size() > 0 else "sol"
	var pre := args[1] if args.size() > 1 else ""
	var dir := "res://tests/scripts"
	for f in DirAccess.get_files_at(dir):
		if f.ends_with("." + ext) and f.begins_with(pre):
			_run(dir + "/" + f, f.get_basename(), ext == "sol")
	print("%s: %d 次状态比对, %d 处不一致" % [ext, checks, fails])
	quit(1 if fails > 0 else 0)

func _run(path: String, name: String, must_win: bool) -> void:
	var lv := LevelData.load_file("res://levels/%s.lvl" % name)
	if lv == null or lv.error != "":
		print("%s 解析失败 %s" % [name, lv.error if lv else ""])
		fails += 1
		return
	var core: PuzzleCore
	var bad := false
	var ln := 0
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		ln += 1
		var t := line.split(" ", false)
		match t[0]:
			"level":
				core = PuzzleCore.new(lv)
				bad = false
			"steps", "states": pass
			"expect":
				if bad:
					continue
				checks += 1
				var got := core.fingerprint()
				if got != line.substr(7):
					print("%s:%d 不一致\n  期望 %s\n  实际 %s" % [name, ln, line.substr(7), got])
					fails += 1
					bad = true
			_:
				if not bad and not ReplayOps.apply(core, t):
					print("%s:%d 操作被拒绝: %s" % [name, ln, line])
					fails += 1
					bad = true
	if must_win and not bad and not core.won():
		print("%s 回放结束但没有过关" % name)
		fails += 1
