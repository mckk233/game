extends Node
## 本地设置与存档
const P := "user://settings.json"
const SAVE := "user://run_%d.json"
var s := {name="", uid="", ips=[], sens=1.0, fov=78, vol=.9, mus=.6, q=1, fps=60, btn=1.0, vib=true, shadow=false, tips={}, invert=false}
signal changed
func _ready() -> void:
	var d = _read(P)
	if d is Dictionary:
		for k in d:
			if s.has(k):
				s[k] = d[k]
	if s.uid == "":
		s.uid = str(randi()) + str(Time.get_ticks_usec())
	if s.name == "":
		s.name = ["阿灯", "小满", "老潮", "三更", "雾生", "渡渡"][randi() % 6]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--name="):
			s.name = a.substr(7)
			s.uid = "t_" + s.name
	apply()
	save()
func _read(p: String) -> Variant:
	if not FileAccess.file_exists(p):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(p))
func _write(p: String, d: Variant) -> void:
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()
		DirAccess.rename_absolute(p + ".tmp", p)
func save() -> void:
	if not ("--bot" in OS.get_cmdline_user_args()):
		_write(P, s)
func apply() -> void:
	Engine.max_fps = int(s.fps)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(.001, s.vol)))
	if is_inside_tree():
		get_viewport().scaling_3d_scale = [.6, .8, 1.0][int(s.q)]
	changed.emit()
func add_ip(ip: String) -> void:
	s.ips.erase(ip)
	s.ips.push_front(ip)
	s.ips = s.ips.slice(0, 5)
	save()
func load_run(i: int) -> Dictionary:
	var d = _read(SAVE % i)
	return d if d is Dictionary else {}
func save_run(i: int, d: Dictionary) -> void:
	_write(SAVE % i, d)
func del_run(i: int) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE % i))
func vib(ms: int) -> void:
	if s.vib:
		Input.vibrate_handheld(ms)
