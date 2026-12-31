extends Node
## 关卡目录。关卡文件是纯文本，放在 res://levels/ 下即可被发现

const WORLDS := ["", "门槛", "缄默", "光", "天平", "双子", "风与目光", "时停", "塔"]
const WORLD_NOTES := ["", "重量 · 门 · 石头", "干扰器", "连接器与光", "托举与天平", "双子座台", "风井与石化之眼", "日晷", "一切"]
var all: Array[LevelData] = []
var by_id := {}

func _ready() -> void:
	var files := Array(ResourceLoader.list_directory("res://levels")) if false else Array(DirAccess.get_files_at("res://levels"))
	files.sort()
	for f in files:
		if not f.ends_with(".lvl"):
			continue
		var lv := LevelData.load_file("res://levels/" + f)
		if lv == null or lv.error != "":
			push_error("关卡 %s 解析失败: %s" % [f, lv.error if lv else "?"])
			continue
		all.append(lv)
		by_id[lv.id] = lv

func in_world(w: int) -> Array:
	return all.filter(func(l): return l.world == w)

## 每个世界完成 3 关即可进入下一个世界
func unlocked(w: int) -> bool:
	if w <= 1 or Prefs.unlock_all:
		return true
	var k := 0
	for l in in_world(w - 1):
		if Prefs.done.has(l.id):
			k += 1
	return k >= 3

func next_after(id: String) -> String:
	for i in all.size():
		if all[i].id == id and i + 1 < all.size():
			return all[i + 1].id
	return ""
