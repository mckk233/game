class_name ReplayOps
extends RefCounted
## 执行求解器输出的操作脚本（测试与“演示解法”共用）

static func cell(core: PuzzleCore, s: String) -> int:
	var p := s.split(",")
	return core.lv.idx(int(p[0]), int(p[1]))

## 连续可走的路径（不经过会触发机关的格子；终点除外）。空数组表示走不到
static func find_path(core: PuzzleCore, b: int, to: int) -> PackedInt32Array:
	var from := core.body_cell[b]
	if from == to:
		return [to]
	var hold := core.body_hold[b] != PuzzleCore.NO
	var dg := core.danger()
	var prev := {from: from}
	var q := [from]
	while not q.is_empty():
		var v: int = q.pop_front()
		for t in core.neighbors(v):
			if prev.has(t) or not core.step_ok(v, t, hold, dg):
				continue
			prev[t] = v
			if t == to:
				var r: PackedInt32Array = [t]
				while prev[r[0]] != r[0]:
					r.insert(0, prev[r[0]])
				return r
			var c := core.lv.cells[t]
			if c.plate < 0 and c.vent < 0 and c.scale < 0:
				q.append(t)
	return []

## 把脚本里的 place 行翻译成 [节点掩码, 物品掩码, 装置编号]
static func parse_place(core: PuzzleCore, t: PackedStringArray) -> Array:
	var f := 0
	var m := 0
	var j := PuzzleCore.NO
	for a in t:
		if a.begins_with("links=") and a != "links=-":
			for s in a.substr(6).split(";"):
				var c := cell(core, s)
				if core.lv.cells[c].node >= 0:
					f |= 1 << core.lv.cells[c].node
				else:
					for i in core.item_cell.size():
						if core.item_cell[i] == c and core.kind(i) in [LevelData.Item.CONNECTOR, LevelData.Item.EMBER]:
							m |= 1 << i
		elif a.begins_with("jam=") and a != "jam=-":
			for d in core.lv.devs.size():
				if core.lv.devs[d].name == a.substr(4):
					j = d
	return [f, m, j]

static func apply(core: PuzzleCore, t: PackedStringArray) -> bool:
	var b := int(t[1])
	match t[0]:
		"goto":
			var path := find_path(core, b, cell(core, t[2]))
			if path.is_empty():
				return false
			# 离开机关格后世界会变，因此逐格移动并重新结算
			for c in path:
				core.move_body(b, c)
			return true
		"pick": return core.pick(b, cell(core, t[2]))
		"place":
			var p := parse_place(core, t)
			return core.place(b, cell(core, t[2]), p[0], p[1], p[2])
		"mount": return core.mount(b, int(t[2]))
		"dismount": return core.dismount(b, cell(core, t[2]))
		"swap": return core.swap(b)
	return false
