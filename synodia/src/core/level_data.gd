class_name LevelData
extends RefCounted
## 关卡文件（.lvl）解析。格式见 docs/关卡格式.md，与 tools/solver/src/level.rs 保持一致。

enum Kind { WALL, FLOOR, ALTAR, GRILLE, WATER, BLOCK }
enum Dev { GATE, DOOR, EMITTER, FIRE, PAD, VENT, EYE }
enum Item { BOX, JAMMER, CONNECTOR, EMBER }

const COLORS := {"none": 0, "red": 1, "blue": 2, "violet": 3}
const ITEM_NAMES := {"box": Item.BOX, "jammer": Item.JAMMER, "connector": Item.CONNECTOR, "ember": Item.EMBER}
const DIRS := {"E": Vector2i(1, 0), "W": Vector2i(-1, 0), "N": Vector2i(0, -1), "S": Vector2i(0, 1)}

class Cell:
	var kind: int = Kind.FLOOR
	var h: int = 0
	var veil := false
	var nodrop := false
	var goal := false
	var gate := -1
	var plate := -1
	var pad := -1
	var vent := -1
	var fire := -1
	var node := -1
	var scale := -1
	var side := 0
	var ch := "."

class Device:
	var name := ""
	var kind := 0
	var expr = true
	var cells: Array[int] = []
	var color := 0
	var dir := Vector2i.ZERO
	var h := 0
	var to := -1

class Plate:
	var name := ""
	var need := 1
	var cells: Array[int] = []
	var chronos := false

class LightNode:
	var name := ""
	var cell := 0
	var z := 3
	var color := 0
	var emitter := -1

class ScaleDef:
	var name := ""
	var lo := 0
	var hi := 2
	var cells := [[], []]

class ItemDef:
	var kind := 0
	var cell := 0
	var color := 0

var id := ""
var title := ""
var world := 1
var insight := ""
var stele := ""
var w := 0
var h := 0
var cells: Array[Cell] = []
var devs: Array[Device] = []
var plates: Array[Plate] = []
var nodes: Array[LightNode] = []
var scales: Array[ScaleDef] = []
var items: Array[ItemDef] = []
var presets: Array = [] ## [物品编号, 目标字符]
var spawns: Array[int] = []
var goals: Array[int] = []
var sigs: Array = [] ## ["plate"|"recv"|"scale", 编号, 状态]
var error := ""

static func load_file(path: String) -> LevelData:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return parse(f.get_as_text())

static func parse(txt: String) -> LevelData:
	var lv := LevelData.new()
	lv._parse(txt)
	return lv

func xy(c: int) -> Vector2i:
	return Vector2i(c % w, c / w)

func idx(x: int, y: int) -> int:
	return y * w + x

func _parse(txt: String) -> void:
	var rows: PackedStringArray = []
	var legend := {}
	var inmap := false
	for raw in txt.split("\n"):
		var line := raw.trim_suffix("\r")
		if inmap:
			if line.strip_edges() == "end":
				inmap = false
			else:
				rows.append(line.rstrip(" \t"))
			continue
		var l := line.strip_edges()
		if l == "" or l.begins_with("//"):
			continue
		if l == "map":
			inmap = true
			continue
		if l.length() > 3 and l.substr(1, 3) == " = ":
			legend[l[0]] = l.substr(4)
			continue
		var sp := l.find(" ")
		var k := l if sp < 0 else l.substr(0, sp)
		var v := "" if sp < 0 else l.substr(sp + 1).strip_edges()
		match k:
			"id": id = v
			"name": title = v
			"world": world = int(v)
			"insight": insight = v
			"stele": stele = v
	h = rows.size()
	for r in rows:
		w = maxi(w, r.length())
	var first := {}
	for y in h:
		for x in w:
			var ch := _at(rows, x, y)
			if not first.has(ch):
				first[ch] = idx(x, y)
	var dev_on := []
	var dev_to := []
	for y in h:
		for x in w:
			var ch := _at(rows, x, y)
			var ci := idx(x, y)
			var c := Cell.new()
			c.ch = ch
			var spec: String = legend.get(ch, _builtin(ch))
			if spec == "":
				error = "未知字符 '%s'" % ch
				return
			var clauses := spec.split(",")
			for cl in clauses:
				var t0 := cl.strip_edges().split(" ", false)
				if t0[0] == "h":
					c.h = int(t0[1])
			for cl in clauses:
				_clause(cl.strip_edges().split(" ", false), c, ci, dev_on, dev_to)
			cells.append(c)
	var names := {}
	for i in plates.size():
		names[plates[i].name] = sigs.size()
		sigs.append(["plate", i, 0])
	for i in nodes.size():
		if nodes[i].emitter < 0:
			names[nodes[i].name] = sigs.size()
			sigs.append(["recv", i, 0])
	for i in scales.size():
		for k in 3:
			names["%s.%s" % [scales[i].name, ["E", "L", "R"][k]]] = sigs.size()
			sigs.append(["scale", i, k])
	for i in devs.size():
		if dev_on[i] != "":
			devs[i].expr = _expr(dev_on[i], names)
		if dev_to[i] != "":
			devs[i].to = first[dev_to[i]]

func _at(rows: PackedStringArray, x: int, y: int) -> String:
	return rows[y][x] if x < rows[y].length() else " "

func _builtin(ch: String) -> String:
	match ch:
		"#", " ": return "wall"
		".": return "h 0"
		"~": return "water"
		"=": return "grille"
		"S": return "spawn"
		"G": return "goal"
		"+": return "altar"
		"v": return "veil"
	if ch >= "1" and ch <= "9":
		return "h " + ch
	return ""

func _opt(t: PackedStringArray, k: String, d := "") -> String:
	var i := t.find(k)
	return t[i + 1] if i >= 0 else d

func _dev(kind: int, t: PackedStringArray, ci: int, dev_on: Array, dev_to: Array) -> int:
	for i in devs.size():
		if devs[i].name == t[1]:
			if devs[i].kind != kind:
				error = "装置重名 " + t[1]
			devs[i].cells.append(ci)
			return i
	var d := Device.new()
	d.name = t[1]
	d.kind = kind
	d.cells.append(ci)
	devs.append(d)
	dev_on.append(_opt(t, "on"))
	dev_to.append("")
	return devs.size() - 1

func _clause(t: PackedStringArray, c: Cell, ci: int, dev_on: Array, dev_to: Array) -> void:
	match t[0]:
		"h": pass
		"wall": c.kind = Kind.WALL
		"grille": c.kind = Kind.GRILLE
		"water": c.kind = Kind.WATER
		"block": c.kind = Kind.BLOCK
		"altar": c.kind = Kind.ALTAR
		"veil": c.veil = true
		"nodrop": c.nodrop = true
		"goal":
			c.goal = true
			goals.append(ci)
		"spawn": spawns.append(ci)
		"plate", "chronos":
			for i in plates.size():
				if plates[i].name == t[1]:
					plates[i].cells.append(ci)
					c.plate = i
					return
			var p := Plate.new()
			p.name = t[1]
			p.need = int(_opt(t, "need", "1"))
			p.cells.append(ci)
			p.chronos = t[0] == "chronos"
			plates.append(p)
			c.plate = plates.size() - 1
		"gate": c.gate = _dev(Dev.GATE, t, ci, dev_on, dev_to)
		"door": c.gate = _dev(Dev.DOOR, t, ci, dev_on, dev_to)
		"item":
			var it := ItemDef.new()
			it.kind = ITEM_NAMES[t[1]]
			it.cell = ci
			it.color = COLORS[t[2]] if t.size() > 2 and t[2] != "to" else 0
			var to := _opt(t, "to")
			if to != "":
				presets.append([items.size(), to])
			items.append(it)
		"emitter", "receiver":
			c.kind = Kind.WALL
			var n := LightNode.new()
			n.name = t[1]
			n.cell = ci
			n.color = COLORS[t[2]]
			n.z = 2 * int(_opt(t, "z", "0")) + 3
			if t[0] == "emitter":
				n.emitter = _dev(Dev.EMITTER, t, ci, dev_on, dev_to)
				devs[n.emitter].color = n.color
			c.node = nodes.size()
			nodes.append(n)
		"fire":
			c.kind = Kind.ALTAR
			c.fire = _dev(Dev.FIRE, t, ci, dev_on, dev_to)
			devs[c.fire].color = COLORS[t[2]]
		"pad": c.pad = _dev(Dev.PAD, t, ci, dev_on, dev_to)
		"vent":
			c.vent = _dev(Dev.VENT, t, ci, dev_on, dev_to)
			dev_to[c.vent] = _opt(t, "to")
		"eye":
			c.kind = Kind.WALL
			var e := _dev(Dev.EYE, t, ci, dev_on, dev_to)
			devs[e].dir = DIRS[t[2]]
			devs[e].h = int(_opt(t, "z", "0"))
		"scale":
			c.side = 0 if t[2] == "L" else 1
			for i in scales.size():
				if scales[i].name == t[1]:
					c.scale = i
			if c.scale < 0:
				var s := ScaleDef.new()
				s.name = t[1]
				s.lo = int(t[3])
				s.hi = int(t[4])
				scales.append(s)
				c.scale = scales.size() - 1
			scales[c.scale].cells[c.side].append(ci)
		_: error = "未知子句 " + t[0]

# —— 信号表达式：信号编号 | ["!",a] | ["&",a,b] | ["|",a,b] | true ——
var _s := ""
var _i := 0

func _expr(s: String, names: Dictionary):
	_s = s
	_i = 0
	return _or(names)

func _or(n: Dictionary):
	var a = _and(n)
	while _i < _s.length() and _s[_i] == "|":
		_i += 1
		a = ["|", a, _and(n)]
	return a

func _and(n: Dictionary):
	var a = _un(n)
	while _i < _s.length() and _s[_i] == "&":
		_i += 1
		a = ["&", a, _un(n)]
	return a

func _un(n: Dictionary):
	if _s[_i] == "!":
		_i += 1
		return ["!", _un(n)]
	if _s[_i] == "(":
		_i += 1
		var e = _or(n)
		_i += 1
		return e
	var st := _i
	while _i < _s.length() and not (_s[_i] in "!&|()"):
		_i += 1
	var nm := _s.substr(st, _i - st)
	return ["!", true] if nm == "off" else n[nm]
