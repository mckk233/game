extends SceneTree
func _init():
	for f in ["data", "world", "eco", "quest", "sim", "kit", "ship", "seaworld", "icons", "win", "hud", "sfx", "main"]:
		if FileAccess.file_exists("res://src/%s.gd" % f):
			var s = load("res://src/%s.gd" % f)
			print(f, " ", "OK" if s and s.can_instantiate() else "FAIL")
	quit()
