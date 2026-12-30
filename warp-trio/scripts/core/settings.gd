extends Node
## 本地设置与进度 (autoload "Settings")
const PATH := "user://warp_trio.cfg"
var player_name := ""
var uid := ""
var sens := 1.0
var fov := 80.0
var gfx := 1            # 0省电 1均衡 2精致
var sfx := 0.9
var music := 0.45
var shake := true
var invert := false
var left_hand := false
var btn_scale := 1.0
var last_ips: Array = []
var unlocked := 1       # 已解锁关卡数
var unlock_all := false
var best := {}          # 关卡 -> 秒
var seen_help := false

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in ["player_name", "uid", "sens", "fov", "gfx", "sfx", "music", "shake", "invert", "left_hand", "btn_scale", "last_ips", "unlocked", "unlock_all", "best", "seen_help"]:
			set(k, c.get_value("s", k, get(k)))
	if uid == "":
		randomize()
		uid = "%08x%08x" % [randi(), randi()]
		player_name = ["小折", "小跃", "小门", "阿光", "阿胶"][randi() % 5] + str(randi() % 90 + 10)
		save()
	Net.uid = uid; Net.my_name = player_name

var save_off := false      # 测试时不写存档
func save() -> void:
	if save_off: return
	var c := ConfigFile.new()
	for k in ["player_name", "uid", "sens", "fov", "gfx", "sfx", "music", "shake", "invert", "left_hand", "btn_scale", "last_ips", "unlocked", "unlock_all", "best", "seen_help"]:
		c.set_value("s", k, get(k))
	c.save(PATH)
	Net.my_name = player_name

func quality() -> Dictionary:
	return [
		{"slots": 2, "height": 560, "recurse": false, "scale": 0.7, "msaa": 0, "fx": 0},
		{"slots": 4, "height": 820, "recurse": true, "scale": 0.85, "msaa": 1, "fx": 1},
		{"slots": 7, "height": 1080, "recurse": true, "scale": 1.0, "msaa": 1, "fx": 1},
	][gfx]
