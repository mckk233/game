extends Node
## 本机存档与设置

const PATH := "user://synodia.cfg"
var player_name := ""
var uid := "" ## 本机标识，掉线重连时用来认回自己的身体
var last_ips: Array = []
var done := {} ## 关卡编号 -> true
var seen := {} ## 已介绍过的机关
var unlock_all := false
var third_person := true
var look_sens := 1.0
var quality := 1 ## 0 流畅 1 均衡 2 精细
var _cfg := ConfigFile.new()

func _ready() -> void:
	_cfg.load(PATH)
	player_name = _cfg.get_value("me", "name", "旅人%d" % (randi() % 90 + 10))
	uid = _cfg.get_value("me", "uid", "")
	if uid == "":
		uid = "%x%x" % [randi(), randi()]
		save.call_deferred()
	last_ips = _cfg.get_value("me", "ips", [])
	third_person = _cfg.get_value("me", "third", true)
	look_sens = _cfg.get_value("me", "sens", 1.0)
	quality = _cfg.get_value("me", "quality", 1)
	done = _cfg.get_value("progress", "done", {})
	seen = _cfg.get_value("progress", "seen", {})
	unlock_all = _cfg.get_value("progress", "all", false)

func save() -> void:
	_cfg.set_value("me", "name", player_name)
	_cfg.set_value("me", "uid", uid)
	_cfg.set_value("me", "ips", last_ips)
	_cfg.set_value("me", "third", third_person)
	_cfg.set_value("me", "sens", look_sens)
	_cfg.set_value("me", "quality", quality)
	_cfg.set_value("progress", "done", done)
	_cfg.set_value("progress", "seen", seen)
	_cfg.set_value("progress", "all", unlock_all)
	_cfg.save(PATH)

func remember_ip(ip: String) -> void:
	last_ips.erase(ip)
	last_ips.push_front(ip)
	if last_ips.size() > 4:
		last_ips.resize(4)
	save()

func mark_done(id: String) -> void:
	done[id] = true
	save()
