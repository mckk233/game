class_name LevelData
extends RefCounted
## 关卡描述。用 ASCII 分层地图 + 实体列表搭建，每格 2m。
## 地图字符: '#'黑墙(不可开门) 'W'白墙(可开门) '.'空 '~'酸液坑  其余字母/数字=空格+标记

const C := 2.0
const DIRS := {
	"E": Vector3i(1, 0, 0), "W": Vector3i(-1, 0, 0),
	"U": Vector3i(0, 1, 0), "D": Vector3i(0, -1, 0),
	"S": Vector3i(0, 0, 1), "N": Vector3i(0, 0, -1),
}

var index := 0
var title := ""
var intro := ""
var hints: Array = []
var theme := 0
var size := Vector3i.ZERO
var solid := {}      # Vector3i -> 1黑 2白   (仅存非空)
var open := {}       # Vector3i -> true 明确挖空的格子
var goo := {}        # Vector3i -> true
var marks := {}      # char -> Array[Vector3i]
var face_mat := {}   # [cell,dir] -> 1黑 2白
var blocked_faces := {}  # 被设备占据，不能开门
var ents: Array[Dictionary] = []
var panes: Array[Dictionary] = []

func map(y0: int, y1: int, txt: String) -> void:
	var z := 0
	for raw in txt.split("\n"):
		var line := raw.strip_edges()
		if line == "":
			continue
		for x in line.length():
			var ch := line[x]
			for y in range(y0, y1 + 1):
				var c := Vector3i(x, y, z)
				size = Vector3i(maxi(size.x, x + 1), maxi(size.y, y + 1), maxi(size.z, z + 1))
				solid.erase(c); open.erase(c); goo.erase(c)
				match ch:
					"#": solid[c] = 1
					"W": solid[c] = 2
					".": open[c] = true
					"~":
						open[c] = true
						goo[c] = true
					_:
						open[c] = true
						if y == y0:
							if not marks.has(ch):
								marks[ch] = []
							marks[ch].append(c)
		z += 1

func is_open(c: Vector3i) -> bool:
	return open.has(c)

func mat_at(c: Vector3i, d: Vector3i) -> int:
	## 空格 c 朝 d 方向的墙面材质；0=没有墙
	var n := c + d
	if open.has(n):
		return 0
	var k := [c, d]
	if face_mat.has(k):
		return face_mat[k]
	return solid.get(n, 1)

## 标记 -> 格子；支持 "a", "a+2"(向上2层), "a:1"(第2个同名标记)
func cell(m) -> Vector3i:
	if m is Vector3i:
		return m
	var s: String = m
	var up := 0
	if s.contains("+"):
		up = int(s.get_slice("+", 1)); s = s.get_slice("+", 0)
	var idx := 0
	if s.contains(":"):
		idx = int(s.get_slice(":", 1)); s = s.get_slice(":", 0)
	if not marks.has(s):
		push_error("关卡%d 缺少标记 %s" % [index, s])
		return Vector3i.ONE
	return marks[s][idx] + Vector3i(0, up, 0)

func cells_of(m: String) -> Array:
	return marks.get(m, [])

static func floor_pos(c: Vector3i) -> Vector3:
	return Vector3(c.x * C + 1.0, c.y * C, c.z * C + 1.0)

static func center(c: Vector3i) -> Vector3:
	return Vector3(c) * C + Vector3.ONE

func pos(m) -> Vector3:
	return floor_pos(cell(m))

func paint(mat: String, dir: String, a, b = null) -> void:
	var c0 := cell(a)
	var c1 := c0 if b == null else cell(b)
	var lo := Vector3i(mini(c0.x, c1.x), mini(c0.y, c1.y), mini(c0.z, c1.z))
	var hi := Vector3i(maxi(c0.x, c1.x), maxi(c0.y, c1.y), maxi(c0.z, c1.z))
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				face_mat[[Vector3i(x, y, z), DIRS[dir]]] = 2 if mat == "W" else 1

func block_face(c: Vector3i, d: Vector3i) -> void:
	blocked_faces[[c, d]] = true

func add(type: String, id: String, m, p := {}) -> Dictionary:
	var e := p.duplicate()
	e["type"] = type
	e["id"] = id
	e["cell"] = cell(m)
	e["pos"] = floor_pos(e["cell"])
	if p.has("off"):
		e["pos"] += p["off"]
	ents.append(e)
	return e

# ---------- 快捷构造 ----------
func pane(kind: String, m, axis: String, w := 1, h := 1, off := 0.0) -> void:
	## glass玻璃/grate格栅，立在格子中间，axis=穿过方向("x"/"z"/"y")
	var c := cell(m)
	var ctr := center(c)
	var sz: Vector3
	if axis == "x":
		sz = Vector3(0.12, h * C, w * C); ctr += Vector3(off, h - 1.0, w - 1.0)
	elif axis == "z":
		sz = Vector3(w * C, h * C, 0.12); ctr += Vector3(w - 1.0, h - 1.0, off)
	else:
		sz = Vector3(w * C, 0.12, h * C); ctr += Vector3(w - 1.0, off, h - 1.0)
	panes.append({"kind": kind, "center": ctr, "size": sz, "axis": axis})

func door(id: String, m, axis: String, expr: String, p := {}) -> void:
	p["axis"] = axis; p["expr"] = expr
	add("door", id, m, p)

func exit(m: String) -> void:
	add("exit", "exit", m, {"cells": cells_of(m)})

func button(id: String, m, kind := "any") -> void:
	add("button", id, m, {"kind": kind})

func pedestal(id: String, m, time := 0.0) -> void:
	add("pedestal", id, m, {"time": time})

func obj(id: String, m, kind := "cube", p := {}) -> void:
	p["kind"] = kind
	add("obj", id, m, p)

func _mount(type: String, id: String, m, dir: String, p: Dictionary) -> void:
	## 贴墙设备：dir=朝向，装在反方向的墙上
	p["dir"] = DIRS[dir]
	var e := add(type, id, m, p)
	block_face(e["cell"], -DIRS[dir])

func laser(id: String, m, dir: String, expr := "", p := {}) -> void:
	p["expr"] = expr
	_mount("laser", id, m, dir, p)

func catcher(id: String, m, dir: String, p := {}) -> void:
	_mount("catcher", id, m, dir, p)

func relay(id: String, m, p := {}) -> void:
	add("relay", id, m, p)

func bridge(id: String, m, dir: String, expr := "", p := {}) -> void:
	p["expr"] = expr
	_mount("bridge", id, m, dir, p)

func funnel(id: String, m, dir: String, expr := "", rev := "", p := {}) -> void:
	p["expr"] = expr; p["rev"] = rev
	_mount("funnel", id, m, dir, p)

func gel(id: String, m, kind: String, expr := "", p := {}) -> void:
	p["expr"] = expr; p["kind"] = kind; p["dir"] = DIRS[p.get("face", "D")]
	var e := add("gel", id, m, p)
	block_face(e["cell"], -p["dir"])

func plate_cells() -> Array:
	return ents.filter(func(e): return e.type == "plate").map(func(e): return e.cell)

func plate(m, target, apex := 2.0, p := {}) -> void:
	p["target"] = pos(target) if not (target is Vector3) else target
	p["apex"] = apex
	add("plate", "pl_%d" % ents.size(), m, p)

func field(kind: String, m: String, axis: String, expr := "", h := 1) -> void:
	## fizz=净化场 death=激光栅
	var i := 0
	for c in cells_of(m):
		add("field", "f_%s_%d" % [m, i], c, {"kind": kind, "axis": axis, "expr": expr, "h": h})
		i += 1

func launcher(id: String, m, dir: String, expr := "", p := {}) -> void:
	p["expr"] = expr
	_mount("launcher", id, m, dir, p)

func orb_catcher(id: String, m, dir: String, p := {}) -> void:
	_mount("orb_catcher", id, m, dir, p)

func platform(id: String, m, target, expr: String, p := {}) -> void:
	p["expr"] = expr
	p["to"] = pos(target)
	add("platform", id, m, p)

func crusher(id: String, m, expr := "", p := {}) -> void:
	p["expr"] = expr
	add("crusher", id, m, p)

func ramp(m, dir: String) -> void:
	## 45 度斜板(白)，法线=(dir+上)
	add("ramp", "ramp_%d" % ents.size(), m, {"dir": DIRS[dir]})

func flip(id: String, m, dir: String, expr: String) -> void:
	## 翻转面板：expr 为真时变白
	add("flip", id, m, {"dir": DIRS[dir], "expr": expr, "cells": cells_of(m) if m is String and marks.has(m) else [cell(m)]})

func gate(id: String, expr: String, p := {}) -> void:
	## 逻辑门 latch=锁存 hold=延时断开(秒) delay=延时接通
	p["expr"] = expr
	p["type"] = "gate"; p["id"] = id; p["cell"] = Vector3i.ZERO; p["pos"] = Vector3.ZERO
	ents.append(p)

func checkpoint(m: String) -> void:
	add("checkpoint", "cp_" + m, m, {"cells": cells_of(m)})
