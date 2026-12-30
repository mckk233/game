extends Node
func _ready() -> void:
	_scan("res://")
	get_tree().quit()
func _scan(p: String) -> void:
	for f in DirAccess.get_files_at(p):
		if f.ends_with(".gd") and f != "check.gd":
			var s = load(p.path_join(f))
			if s == null or not s.can_instantiate(): print("BAD ", p.path_join(f))
	for d in DirAccess.get_directories_at(p):
		if d != "android" and not d.begins_with("."): _scan(p.path_join(d))
