class_name World
extends Node3D
## 把一关的规则状态画出来。只读 PuzzleCore，不改它。

const T := 2.0 ## 每格边长（米）
const H := 1.0 ## 每单位高度（米）
const GLYPHS := "αβγδεζηθλμπσφψω"
const PAIRS := "甲乙丙丁"

var core: PuzzleCore
var lv: LevelData
var wall_h := 3.6
var item_nodes: Array[Node3D] = []
var hold_xf := Callable() ## (body) -> Transform3D，由 Game 提供

var _gates := [] ## {dev, node, mat, kind, v, cells}
var _plates := [] ## {i, disc, mat, label, y}
var _nodes := []
var _scales := [] ## {k, side, node, y, label}
var _pads := []
var _vents := []
var _eyes := []
var _fires := []
var _goals := []
var _conds := [] ## {node, toks}
var _beams: Array[MeshInstance3D] = []
var _beam_n := 0
var _gaze := []
var _tall: Node3D ## 墙体等高物，俯瞰时压矮成剖面
var _tall_parts := [] ## 单独压矮的构件（根部在原点）
var _cut := 1.0
var cutaway := false
var _anim := [] ## 物品动画 {from, t, dur, arc}
var _item_cell_old: PackedInt32Array = []
var _sig_glyph := []
var _labels: Array[Label3D] = []
var _t := 0.0

static func at(l: LevelData, c: int, y := 0.0) -> Vector3:
	return Vector3((c % l.w) * T, y, (c / l.w) * T)

func pos(c: int, y := 0.0) -> Vector3:
	return at(lv, c, y)

func cell_at(p: Vector3) -> int:
	var x := roundi(p.x / T)
	var y := roundi(p.z / T)
	if x < 0 or y < 0 or x >= lv.w or y >= lv.h:
		return -1
	return lv.idx(x, y)

func center() -> Vector3:
	return Vector3((lv.w - 1) * T * 0.5, 0, (lv.h - 1) * T * 0.5)

func build(c: PuzzleCore) -> void:
	core = c
	lv = c.lv
	var mh := 0
	for i in lv.cells.size():
		if lv.cells[i].kind != LevelData.Kind.WALL:
			mh = maxi(mh, lv.cells[i].h)
	for s in lv.scales:
		mh = maxi(mh, s.hi)
	for nd in lv.nodes:
		mh = maxi(mh, (nd.z - 3) / 2)
	wall_h = maxf(3.6, mh * H + 3.2)
	_name_signals()
	_build_static()
	_build_devices()
	_build_items()
	sync(true)

# ———————————————————————— 信号符号 ————————————————————————

func _name_signals() -> void:
	var k := 0
	var sc := {}
	for s in lv.sigs:
		if s[0] == "scale":
			if not sc.has(s[1]):
				sc[s[1]] = GLYPHS[k]
				k += 1
			_sig_glyph.append(sc[s[1]] + ["＝", "◁", "▷"][s[2]])
		else:
			_sig_glyph.append(GLYPHS[k])
			k += 1

func _sig_of(kind: String, i: int, st := 0) -> int:
	for k in lv.sigs.size():
		if lv.sigs[k][0] == kind and lv.sigs[k][1] == i and lv.sigs[k][2] == st:
			return k
	return -1

func sig_true(k: int) -> bool:
	var s: Array = lv.sigs[k]
	match s[0]:
		"plate": return core.plate_down(s[1])
		"recv": return core.lit >> s[1] & 1 == 1
	return (core.tilt >> (2 * s[1]) & 3) == s[2]

func _tokens(e, out: Array, top := true) -> void:
	if e is bool:
		return
	if e is int:
		out.append([_sig_glyph[e], e])
		return
	match e[0]:
		"!":
			if e[1] is bool:
				out.append(["封", -1])
			else:
				out.append(["非", -1])
				_tokens(e[1], out, false)
		"&":
			_tokens(e[1], out, false)
			out.append(["+", -1])
			_tokens(e[2], out, false)
		_:
			if not top:
				out.append(["(", -1])
			_tokens(e[1], out, false)
			out.append(["或", -1])
			_tokens(e[2], out, false)
			if not top:
				out.append([")", -1])

func _label(parent: Node3D, txt: String, p: Vector3, size := 48, flat := false, serif := false) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = Mats.serif() if serif else Mats.sans()
	l.font_size = size
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.65)
	l.pixel_size = 0.0065
	l.position = p
	l.shaded = false
	if flat:
		l.rotation.x = -PI / 2
	parent.add_child(l)
	return l

func _cond(d: int, p: Vector3) -> void:
	var tk := []
	_tokens(lv.devs[d].expr, tk)
	if tk.is_empty():
		return
	var nd := Node3D.new()
	nd.position = p
	add_child(nd)
	var toks := []
	var x := 0.0
	for t in tk:
		var wd: float = 0.34 if t[1] >= 0 else 0.26
		if t[0].length() > 1:
			wd = 0.56
		var l := _label(nd, t[0], Vector3(x + wd * 0.5, 0, 0.3), 56 if t[1] >= 0 else 36)
		x += wd
		toks.append([l, t[1]])
	for t in toks:
		t[0].position.x -= x * 0.5
	var bg := Shapes.inst(nd, Shapes.block(Vector3(x + 0.24, 0.56, 0.04), 0.01), Mats.plain(Color(0.05, 0.06, 0.08), 0.4, 0.5), Vector3(0, -0.28, 0.24), Vector3.ZERO, false)
	bg.name = "bg"
	_conds.append({"node": nd, "toks": toks, "dev": d})

# ———————————————————————— 静态部分 ————————————————————————

func _is(c: int, dx: int, dy: int, f: Callable) -> bool:
	var x := c % lv.w + dx
	var y := c / lv.w + dy
	if x < 0 or y < 0 or x >= lv.w or y >= lv.h:
		return false
	return f.call(lv.idx(x, y))

func _solid(c: int) -> bool:
	return lv.cells[c].kind == LevelData.Kind.WALL

## 门类构件的朝向：true = 墙在左右两侧，通行方向为南北
func _spans_x(c: int) -> bool:
	var f := func(o): return lv.cells[o].kind != LevelData.Kind.FLOOR or (lv.cells[c].gate >= 0 and lv.cells[o].gate == lv.cells[c].gate)
	var e := int(_is(c, -1, 0, f)) + int(_is(c, 1, 0, f))
	var s := int(_is(c, 0, -1, f)) + int(_is(c, 0, 1, f))
	return e >= s

func _build_static() -> void:
	_tall = Node3D.new()
	add_child(_tall)
	var ancient := []
	var modern := []
	var fa := []
	var fb := []
	var fd := []
	var ledges := {}
	var bars := []
	var rails := []
	var wat := []
	var blk := {}
	var W := lv.w
	for c in lv.cells.size():
		var ce := lv.cells[c]
		var p := pos(c)
		var x := c % W
		var y := c / W
		match ce.kind:
			LevelData.Kind.WALL:
				var vis := false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if _is(c, dx, dy, func(o): return not _solid(o)):
							vis = true
				if vis:
					var edge := x == 0 or y == 0 or x == W - 1 or y == lv.h - 1
					(ancient if edge else modern).append(Transform3D(Basis(), p + Vector3.DOWN * 0.3))
				continue
			LevelData.Kind.WATER:
				wat.append(Transform3D(Basis(), p + Vector3.UP * -0.14))
				continue
			LevelData.Kind.BLOCK:
				if not blk.has(ce.h):
					blk[ce.h] = []
				blk[ce.h].append(Transform3D(Basis(), p + Vector3.DOWN * 0.2))
				continue
			LevelData.Kind.GRILLE:
				var sx := _spans_x(c)
				for i in 7:
					var o := (i - 3) * T / 7.0
					bars.append(Transform3D(Basis(), p + (Vector3(o, 0, 0) if sx else Vector3(0, 0, o))))
				for hh in [0.12, wall_h * 0.5, wall_h - 0.12]:
					rails.append(Transform3D(Basis() if sx else Basis(Vector3.UP, PI / 2), p + Vector3.UP * hh))
		if ce.scale >= 0:
			fd.append(Transform3D(Basis(), p + Vector3.DOWN * 0.45))
			continue
		var top := ce.h * H
		var tr := Transform3D(Basis(), p + Vector3.UP * (top - 0.2))
		if ce.nodrop:
			fd.append(tr)
		elif (x + y) % 2 == 0:
			fa.append(tr)
		else:
			fb.append(tr)
		if ce.h > 0:
			if not ledges.has(ce.h):
				ledges[ce.h] = []
			ledges[ce.h].append(Transform3D(Basis(), p + Vector3.DOWN * 0.2))
		if ce.kind == LevelData.Kind.ALTAR and ce.fire < 0:
			Shapes.inst(self, Shapes.block(Vector3(1.1, 0.8, 1.1), 0.04), Mats.marble_plain(), p + Vector3.UP * top)
			Shapes.inst(self, Shapes.block(Vector3(1.45, 0.2, 1.45), 0.05), Mats.bronze(), p + Vector3.UP * (top + 0.8))
	var slab := Shapes.block(Vector3(T, 0.2, T), 0.025)
	Shapes.multi(self, slab, Mats.floor_a(), fa)
	Shapes.multi(self, slab, Mats.floor_b(), fb)
	Shapes.multi(self, slab, Mats.dark_steel(), fd)
	for k in ledges:
		Shapes.multi(self, Shapes.block(Vector3(T - 0.02, k * H, T - 0.02), 0.01), Mats.ledge(), ledges[k])
	for k in blk:
		Shapes.multi(self, Shapes.block(Vector3(T * 0.96, k * H + 0.2, T * 0.96), 0.12), Mats.marble(), blk[k])
	var ws := Shapes.block(Vector3(T, wall_h + 0.3, T), 0.02)
	Shapes.multi(_tall, ws, Mats.marble(), ancient)
	Shapes.multi(_tall, ws, Mats.concrete(), modern)
	var cap := []
	var plinth := []
	for t in ancient:
		cap.append(t.translated(Vector3.UP * (wall_h + 0.3)))
		plinth.append(t.translated(Vector3.UP * 0.3))
	Shapes.multi(_tall, Shapes.block(Vector3(T + 0.24, 0.28, T + 0.24), 0.05), Mats.marble_plain(), cap)
	Shapes.multi(self, Shapes.block(Vector3(T + 0.12, 0.32, T + 0.12), 0.04), Mats.marble_plain(), plinth)
	var mcap := []
	for t in modern:
		mcap.append(t.translated(Vector3.UP * (wall_h + 0.3)))
	Shapes.multi(_tall, Shapes.block(Vector3(T + 0.04, 0.1, T + 0.04), 0.02), Mats.coping(), mcap)
	Shapes.multi(_tall, Shapes.cyl(0.045, 0.045, wall_h, 10), Mats.dark_steel(), bars)
	Shapes.multi(_tall, Shapes.block(Vector3(T, 0.08, 0.1), 0.01), Mats.bronze(), rails)
	Shapes.multi(self, Shapes.block(Vector3(T, 0.02, T), 0.0), Mats.water(), wat, false)
	for c in lv.cells.size():
		if lv.cells[c].veil:
			_veil(c)
		if lv.cells[c].goal:
			_goal(c)

func _veil(c: int) -> void:
	var p := pos(c, lv.cells[c].h * H)
	var isv := func(o): return lv.cells[o].veil
	var alone := not (_is(c, 1, 0, isv) or _is(c, -1, 0, isv) or _is(c, 0, 1, isv) or _is(c, 0, -1, isv))
	var tint := Shapes.inst(self, Shapes.block(Vector3(T * 0.98, 0.02, T * 0.98), 0.0), Mats.ghost(Color(0.32, 0.1, 0.5, 1.0) * 0.5), p + Vector3.UP * 0.03, Vector3.ZERO, false)
	tint.name = "veiltint"
	var hh := minf(2.9, wall_h)
	var pl := PlaneMesh.new()
	pl.orientation = PlaneMesh.FACE_Z
	pl.size = Vector2(T, hh)
	var m: ShaderMaterial = _shared_veil()
	var open := func(o): return lv.cells[o].kind != LevelData.Kind.WALL and not lv.cells[o].veil
	var n := 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _is(c, d.x, d.y, open):
			# 单格门洞只画一层居中的帘子
			if alone and n > 0 and _spans_x(c) == (d.y != 0) and _corridor(c):
				continue
			var off := 0.0 if alone and _corridor(c) else T * 0.5 - 0.03
			var mi := Shapes.inst(_stub(p + Vector3(d.x * off, 0, d.y * off)), pl, m, Vector3.UP * hh * 0.5, Vector3(0, PI / 2 if d.x != 0 else 0.0, 0), false)
			mi.sorting_offset = 1.0
			n += 1

## 根部在地面、俯瞰时会被压矮的挂点
func _stub(p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	_tall_parts.append(n)
	return n

func _corridor(c: int) -> bool:
	var a := _is(c, 1, 0, _solid) and _is(c, -1, 0, _solid)
	var b := _is(c, 0, 1, _solid) and _is(c, 0, -1, _solid)
	return a or b

var _vm: ShaderMaterial
func _shared_veil() -> ShaderMaterial:
	if _vm == null:
		_vm = Mats.field(Mats.VEIL, 1, 0.9)
	return _vm

func _goal(c: int) -> void:
	var p := pos(c, lv.cells[c].h * H)
	Shapes.inst(self, Shapes.ring(0.72, 0.86, 0.05), Mats.bronze(), p)
	var m := Mats.glow(Mats.LIT, 0.8)
	Shapes.inst(self, Shapes.ring(0.6, 0.66, 0.03), m, p, Vector3.ZERO, false)
	for i in 3:
		var a := TAU * i / 3.0 - PI / 2
		Shapes.inst(self, Shapes.disc(0.09, 0.03), m, p + Vector3(cos(a), 0, sin(a)) * 0.36, Vector3.ZERO, false)
	var col := Shapes.inst(self, Shapes.cyl(0.6, 0.6, 5.0, 32), Mats.ghost(Color(1.0, 0.75, 0.3) * 0.12), p, Vector3.ZERO, false)
	_goals.append({"c": c, "mat": m, "col": col, "v": 0.0})

# ———————————————————————— 机关 ————————————————————————

func _build_devices() -> void:
	for d in lv.devs.size():
		var dv := lv.devs[d]
		match dv.kind:
			LevelData.Dev.GATE, LevelData.Dev.DOOR: _build_gate(d)
			LevelData.Dev.PAD:
				for c in dv.cells:
					var p := pos(c, lv.cells[c].h * H)
					var m := Mats.glow(Color(0.35, 0.95, 0.9), 1.0)
					Shapes.inst(self, Shapes.disc(0.86, 0.05), Mats.dark_steel(), p)
					Shapes.inst(self, Shapes.ring(0.7, 0.78, 0.07), m, p, Vector3.ZERO, false)
					Shapes.inst(self, Shapes.ring(0.4, 0.44, 0.07), m, p, Vector3.ZERO, false)
					_labels.append(_label(self, "⇄" + PAIRS[_pads.size() / 2 % 4], p + Vector3(0, 1.5, 0), 44))
					_pads.append({"d": d, "mat": m})
				_cond(d, pos(dv.cells[0], lv.cells[dv.cells[0]].h * H + 2.1))
			LevelData.Dev.VENT: _build_vent(d)
			LevelData.Dev.EYE: _build_eye(d)
			LevelData.Dev.FIRE:
				var c := dv.cells[0]
				var p := pos(c, lv.cells[c].h * H)
				Shapes.inst(self, Shapes.lathe([[0.0, 0.0], [0.5, 0.0], [0.42, 0.12], [0.2, 0.25], [0.18, 0.6], [0.55, 0.85], [0.7, 1.0], [0.62, 1.0], [0.4, 0.88], [0.0, 0.85]], 32), Mats.bronze(), p)
				var fl := _flame(Mats.LIGHT[dv.color], 1.0)
				fl.position = p + Vector3.UP * 0.92
				add_child(fl)
				_fires.append({"d": d, "n": fl})
				_cond(d, p + Vector3.UP * 2.4)
	for i in lv.plates.size():
		_build_plate(i)
	for i in lv.nodes.size():
		_build_node(i)
	for k in lv.scales.size():
		_build_scale(k)

func _build_gate(d: int) -> void:
	var dv := lv.devs[d]
	var stone := dv.kind == LevelData.Dev.DOOR
	var m := Mats.field(Mats.GATE, 0, 1.0)
	var g := {"d": d, "stone": stone, "mat": m, "v": 1.0 if core.is_on(d) else 0.0, "slabs": []}
	for c in dv.cells:
		var p := pos(c, lv.cells[c].h * H)
		var sx := _spans_x(c)
		var rot := Vector3(0, 0.0 if sx else PI / 2, 0)
		if stone:
			var s := Shapes.inst(_stub(p), Shapes.block(Vector3(T - 0.04, wall_h, 1.3), 0.06), Mats.marble_plain(), Vector3.ZERO, rot)
			for o in [-0.66, 0.66]:
				Shapes.inst(s, Shapes.block(Vector3(T * 0.7, 0.1, 0.05), 0.01), Mats.bronze(), Vector3(0, 0.55, o))
				Shapes.inst(s, Shapes.block(Vector3(T * 0.7, 0.1, 0.05), 0.01), Mats.bronze(), Vector3(0, 2.3, o))
			s.set_meta("y", 0.0)
			g.slabs.append(s)
			Shapes.inst(self, Shapes.block(Vector3(T, 0.03, 1.5), 0.005), Mats.bronze(), p, rot)
		else:
			var pl := PlaneMesh.new()
			pl.orientation = PlaneMesh.FACE_Z
			pl.size = Vector2(T, wall_h)
			var b := Basis.from_euler(rot)
			var st := _stub(p)
			for o in [-0.7, 0.7]:
				Shapes.inst(st, pl, m, b * Vector3(0, wall_h * 0.5, o), rot, false)
				Shapes.inst(self, Shapes.block(Vector3(T, 0.05, 0.1), 0.01), Mats.steel(), p + b * Vector3(0, 0, o), rot)
				for sd in [-1.0, 1.0]:
					Shapes.inst(st, Shapes.block(Vector3(0.08, wall_h, 0.16), 0.01), Mats.dark_steel(), b * Vector3(sd * (T * 0.5 - 0.02), 0, o), rot)
	var mid := Vector3.ZERO
	for c in dv.cells:
		mid += pos(c, lv.cells[c].h * H) / dv.cells.size()
	_cond(d, mid + Vector3.UP * 2.55)
	_gates.append(g)

func _build_plate(i: int) -> void:
	var pl := lv.plates[i]
	for c in pl.cells:
		var p := pos(c, _static_h(c))
		var m := Mats.glow(Mats.DIM, 0.3)
		var r := 0.82
		var nd := Node3D.new()
		nd.position = p
		add_child(nd)
		Shapes.inst(nd, Shapes.disc(r, 0.07), Mats.bronze() if pl.chronos else Mats.steel(), Vector3.ZERO)
		Shapes.inst(nd, Shapes.ring(r - 0.16, r - 0.08, 0.085), m, Vector3.ZERO, Vector3.ZERO, false)
		if pl.chronos:
			Shapes.inst(nd, Shapes.block(Vector3(0.04, 0.5, 0.62), 0.01), Mats.bronze(), Vector3(0, 0.05, 0), Vector3(0.5, 0, 0))
			for h in 12:
				var a := TAU * h / 12.0
				Shapes.inst(nd, Shapes.block(Vector3(0.03, 0.02, 0.12), 0.0), m, Vector3(cos(a) * 0.5, 0.07, sin(a) * 0.5), Vector3(0, -a + PI / 2, 0), false)
		var sg := _sig_of("plate", i)
		var used := pl.chronos or _sig_used(sg)
		var l := _label(self, _sig_glyph[sg], p + Vector3(0, 1.25 if not pl.chronos else 1.5, 0), 60)
		l.visible = used
		_labels.append(l)
		_plates.append({"i": i, "n": nd, "mat": m, "l": l, "y": p.y, "v": 0.0, "c": c})

func _sig_used(k: int) -> bool:
	for d in lv.devs:
		if _expr_has(d.expr, k):
			return true
	return false

func _expr_has(e, k: int) -> bool:
	if e is bool:
		return false
	if e is int:
		return e == k
	return _expr_has(e[1], k) or (e.size() > 2 and _expr_has(e[2], k))

func _static_h(c: int) -> float:
	return core.ground(c) * H if lv.cells[c].scale < 0 else lv.cells[c].h * H

func _build_node(i: int) -> void:
	var nd := lv.nodes[i]
	var y := nd.z * 0.5 * H
	var em := nd.emitter >= 0
	var col: Color = Mats.LIGHT[nd.color]
	var m := Mats.glow(col, 1.0)
	var c := nd.cell
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not _is(c, d.x, d.y, func(o): return not _solid(o)):
			continue
		var dir := Vector3(d.x, 0, d.y)
		var fr := Node3D.new()
		add_child(fr)
		fr.position = pos(c, y) + dir * (T * 0.5)
		fr.basis = Basis.looking_at(-dir) * Basis(Vector3.RIGHT, PI / 2)
		# 局部 +Y 指向房间
		Shapes.inst(fr, Shapes.ring(0.4, 0.55, 0.14), Mats.bronze())
		if em:
			Shapes.inst(fr, Shapes.lathe([[0.0, 0.0], [0.4, 0.0], [0.38, 0.05], [0.0, 0.05]], 32), Mats.dark_steel())
			Shapes.inst(fr, Shapes.ball(0.24), m, Vector3(0, 0.06, 0), Vector3.ZERO, false)
			for k in 3:
				var a := TAU * k / 3.0
				Shapes.inst(fr, Shapes.block(Vector3(0.05, 0.34, 0.05), 0.01), Mats.bronze(), Vector3(cos(a) * 0.36, 0.08, sin(a) * 0.36), Vector3(sin(a) * -0.5, 0, cos(a) * 0.5))
		else:
			Shapes.inst(fr, Shapes.lathe([[0.0, 0.02], [0.36, 0.1], [0.4, 0.1], [0.4, 0.0], [0.0, 0.0]], 6), Mats.dark_steel())
			Shapes.inst(fr, Shapes.lathe([[0.0, 0.22], [0.16, 0.14], [0.22, 0.05], [0.0, 0.04]], 6), m, Vector3.ZERO, Vector3.ZERO, false)
			var l := _label(self, _sig_glyph[_sig_of("recv", i)], fr.position + dir * 0.3 + Vector3.UP * 0.8, 56)
			_labels.append(l)
	_nodes.append({"i": i, "mat": m, "col": col})
	if em:
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			if _is(c, d.x, d.y, func(o): return not _solid(o)):
				_cond(nd.emitter, pos(c, y + 1.0) + Vector3(d.x, 0, d.y) * (T * 0.5))
				break

func _build_scale(k: int) -> void:
	var s := lv.scales[k]
	for side in 2:
		for c in s.cells[side]:
			var nd := Node3D.new()
			var y := core.ground(c) * H
			nd.position = pos(c, y)
			add_child(nd)
			Shapes.inst(nd, Shapes.block(Vector3(T - 0.08, 0.22, T - 0.08), 0.04), Mats.steel(), Vector3(0, -0.22, 0))
			Shapes.inst(nd, Shapes.ring(0.62, 0.7, 0.02), Mats.glow(Color(0.9, 0.6, 0.25), 1.0), Vector3.ZERO, Vector3.ZERO, false)
			Shapes.inst(nd, Shapes.cyl(0.22, 0.22, 6.0, 16), Mats.bronze(), Vector3(0, -6.2, 0))
			var sg := _sig_of("scale", k, 1 + side)
			var l := _label(nd, _sig_glyph[sg], Vector3(0, 1.4, 0), 50)
			_labels.append(l)
			_scales.append({"k": k, "side": side, "c": c, "n": nd, "y": y, "l": l})

func _build_vent(d: int) -> void:
	var dv := lv.devs[d]
	var to := pos(dv.to, _static_h(dv.to))
	for c in dv.cells:
		var p := pos(c, lv.cells[c].h * H)
		Shapes.inst(self, Shapes.ring(0.62, 0.84, 0.08), Mats.dark_steel(), p)
		for i in 5:
			var o := (i - 2) * 0.24
			Shapes.inst(self, Shapes.block(Vector3(0.05, 0.05, 2.0 * sqrt(maxf(0.0, 0.39 - o * o))), 0.01), Mats.steel(), p + Vector3(o, 0.02, 0))
		var pt := CPUParticles3D.new()
		pt.amount = 36
		pt.lifetime = 0.9
		pt.mesh = Shapes.ball(0.03)
		pt.material_override = Mats.ghost(Color(0.7, 0.9, 1.0) * 0.5)
		pt.direction = Vector3.UP
		pt.spread = 6.0
		pt.gravity = Vector3.ZERO
		pt.initial_velocity_min = 4.0
		pt.initial_velocity_max = 6.0
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pt.emission_sphere_radius = 0.5
		pt.scale_amount_min = 0.4
		pt.scale_amount_max = 1.2
		pt.position = p
		add_child(pt)
		var xf := []
		var n := maxi(8, roundi(p.distance_to(to) * 1.4))
		for i in range(1, n):
			xf.append(Transform3D(Basis(), arc(p, to, float(i) / n) + Vector3.UP * 0.4))
		var mt := Mats.ghost(Color(0.5, 0.8, 1.0) * 0.5)
		var line := Shapes.multi(self, Shapes.ball(0.055), mt, xf, false)
		Shapes.inst(self, Shapes.ring(0.88, 0.93, 0.03), mt, to, Vector3.ZERO, false)
		_vents.append({"d": d, "p": pt, "line": line, "mat": mt})
		_cond(d, p + Vector3.UP * 2.2)

static func arc(a: Vector3, b: Vector3, t: float) -> Vector3:
	var h := maxf(1.6, a.distance_to(b) * 0.28) + maxf(0.0, b.y - a.y) * 0.5
	return a.lerp(b, t) + Vector3.UP * h * 4.0 * t * (1.0 - t)

func _build_eye(d: int) -> void:
	var dv := lv.devs[d]
	var dir := Vector3(dv.dir.x, 0, dv.dir.y)
	var nd := Node3D.new()
	nd.position = pos(dv.cells[0], (dv.h + 0.75) * H) + dir * (T * 0.5)
	nd.basis = Basis.looking_at(-dir)
	add_child(nd)
	# 局部 +Z 指向房间
	Shapes.inst(nd, Shapes.lathe([[0.0, 0.0], [0.78, 0.0], [0.8, 0.1], [0.62, 0.2], [0.5, 0.12], [0.0, 0.12]], 40), Mats.bronze(), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for k in 9:
		var a := TAU * k / 9.0
		Shapes.inst(nd, Shapes.cyl(0.07, 0.015, 0.42, 8), Mats.bronze(), Vector3(cos(a) * 0.74, sin(a) * 0.74, 0.08), Vector3(0.5, 0, a - PI / 2))
	Shapes.inst(nd, Shapes.ball(0.42), Mats.marble_plain(), Vector3(0, 0, 0.02))
	var m := Mats.glow(Color(1.0, 0.45, 0.08), 4.0)
	var pu := Shapes.inst(nd, Shapes.ball(0.2), m, Vector3(0, 0, 0.3), Vector3.ZERO, false)
	pu.scale = Vector3(0.45, 1.3, 0.8)
	_eyes.append({"d": d, "mat": m, "pu": pu})
	_cond(d, nd.position + dir * 0.2 + Vector3.UP * 1.3)

func eye_cells(k: int) -> Array:
	var dv := lv.devs[k]
	var r := []
	var p := lv.xy(dv.cells[0])
	while true:
		p += dv.dir
		if p.x < 0 or p.y < 0 or p.x >= lv.w or p.y >= lv.h:
			break
		var c := lv.idx(p.x, p.y)
		var kd := lv.cells[c].kind
		if core.opaque(c) or (kd != LevelData.Kind.WATER and kd != LevelData.Kind.GRILLE and core.surf(c) > dv.h):
			break
		r.append(c)
	return r

func _flame(col: Color, s: float) -> Node3D:
	var n := Node3D.new()
	var p := CPUParticles3D.new()
	p.amount = 28
	p.lifetime = 0.8
	p.mesh = Shapes.ball(0.12)
	p.material_override = Mats.ghost(col * 0.55)
	p.direction = Vector3.UP
	p.spread = 14.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.7))
	cv.add_point(Vector2(0.3, 1.0))
	cv.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = cv
	p.local_coords = true
	n.add_child(p)
	Shapes.inst(n, Shapes.ball(0.11), Mats.glow(col.lerp(Color.WHITE, 0.4), 5.0), Vector3.UP * 0.1, Vector3.ZERO, false)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.6
	l.omni_range = 5.0
	l.position.y = 0.4
	n.add_child(l)
	n.scale = Vector3.ONE * s
	return n

# ———————————————————————— 物品 ————————————————————————

func _build_items() -> void:
	for i in lv.items.size():
		var nd := Node3D.new()
		add_child(nd)
		match lv.items[i].kind:
			LevelData.Item.BOX:
				Shapes.inst(nd, Shapes.block(Vector3(1.36, 0.98, 1.36), 0.05), Mats.marble_plain(), Vector3(0, 0.01, 0))
				for sx in [-1, 1]:
					for sz in [-1, 1]:
						Shapes.inst(nd, Shapes.block(Vector3(0.16, 1.0, 0.16), 0.02), Mats.bronze(), Vector3(sx * 0.64, 0, sz * 0.64))
				for r in 4:
					var b := Basis(Vector3.UP, r * PI / 2)
					for yy in [0.0, 0.88]:
						Shapes.inst(nd, Shapes.block(Vector3(1.3, 0.12, 0.08), 0.01), Mats.bronze(), b * Vector3(0, yy, 0.67), Vector3(0, r * PI / 2, 0))
					Shapes.inst(nd, Shapes.ring(0.2, 0.27, 0.03), Mats.bronze(), b * Vector3(0, 0.5, 0.68), Vector3(PI / 2, r * PI / 2, 0))
			LevelData.Item.JAMMER:
				_tripod(nd, 1.15)
				var hd := Node3D.new()
				hd.name = "head"
				hd.position.y = 1.35
				nd.add_child(hd)
				Shapes.inst(hd, Shapes.block(Vector3(0.34, 0.24, 0.4), 0.05), Mats.dark_steel(), Vector3(0, -0.12, 0))
				Shapes.inst(hd, Shapes.lathe([[0.1, 0.0], [0.3, 0.2], [0.27, 0.2], [0.08, 0.02]], 24), Mats.steel(), Vector3(0, 0, -0.16), Vector3(-PI / 2, 0, 0))
				Shapes.inst(hd, Shapes.ball(0.07), Mats.glow(Mats.JAM, 4.0), Vector3(0, 0, -0.32), Vector3.ZERO, false)
			LevelData.Item.CONNECTOR:
				_tripod(nd, 1.2)
				Shapes.inst(nd, Shapes.ring(0.17, 0.21, 0.06), Mats.bronze(), Vector3(0, 1.2, 0))
				var m := Mats.glow(Mats.LIGHT[0], 0.5)
				var cr := Shapes.inst(nd, Shapes.lathe([[0.0, 0.0], [0.15, 0.18], [0.17, 0.3], [0.0, 0.56]], 6), m, Vector3(0, 1.22, 0), Vector3.ZERO, false)
				cr.name = "crystal"
				nd.set_meta("mat", m)
			LevelData.Item.EMBER:
				Shapes.inst(nd, Shapes.lathe([[0.0, 0.0], [0.26, 0.0], [0.22, 0.05], [0.05, 0.12], [0.035, 1.1], [0.12, 1.2], [0.26, 1.36], [0.22, 1.38], [0.0, 1.25]], 24), Mats.bronze())
				var f := _flame(Mats.LIGHT[1], 0.8)
				f.name = "flame"
				f.position.y = 1.36
				nd.add_child(f)
		item_nodes.append(nd)
		_anim.append({"t": 1.0, "from": Transform3D(), "dur": 0.3, "arc": 0.0})
	_item_cell_old = core.item_cell.duplicate()

func _tripod(nd: Node3D, h: float) -> void:
	for k in 3:
		var a := TAU * k / 3.0
		var foot := Vector3(cos(a) * 0.36, 0.02, sin(a) * 0.36)
		var top := Vector3(cos(a) * 0.05, h * 0.8, sin(a) * 0.05)
		_strut(nd, foot, top, 0.028)
		Shapes.inst(nd, Shapes.ball(0.05), Mats.bronze(), foot + Vector3.UP * 0.03)
	Shapes.inst(nd, Shapes.cyl(0.05, 0.04, h * 0.5, 12), Mats.steel(), Vector3(0, h * 0.55, 0))
	Shapes.inst(nd, Shapes.ring(0.04, 0.11, 0.08), Mats.bronze(), Vector3(0, h * 0.76, 0))

func _strut(nd: Node3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var mi := Shapes.inst(nd, Shapes.cyl(1.0, 1.0, 1.0, 8), Mats.dark_steel(), a)
	var up := d.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x * r, d, x.cross(up) * r)

## 物品应在的位置
func item_target(i: int) -> Transform3D:
	var c := core.item_cell[i]
	if c >= PuzzleCore.HELD:
		return hold_xf.call(c - PuzzleCore.HELD) if hold_xf.is_valid() else Transform3D()
	var lvl := 0
	if core.kind(i) == LevelData.Item.BOX:
		for j in range(i):
			if core.item_cell[j] == c and core.kind(j) == LevelData.Item.BOX:
				lvl += 1
	else:
		lvl = core.boxes(c)
	var rot := 0.0
	if core.kind(i) == LevelData.Item.JAMMER and core.jam_target[i] >= 0:
		var q := dev_point(core.jam_target[i], c)
		var p := pos(c)
		rot = atan2(p.x - q.x, p.z - q.z)
	return Transform3D(Basis(Vector3.UP, rot), pos(c, floor_y(c) + lvl * H))

func floor_y(c: int) -> float:
	if lv.cells[c].scale >= 0:
		for s in _scales:
			if s.c == c:
				return s.y
	return core.ground(c) * H + (0.07 if lv.cells[c].plate >= 0 else 0.0)

func surf_y(c: int) -> float:
	return floor_y(c) + core.boxes(c) * H

## 装置上用于连线/标记的点
func dev_point(d: int, from_cell := -1) -> Vector3:
	var dv := lv.devs[d]
	var c := dv.cells[0]
	if from_cell >= 0:
		var z := 2 * core.surf(from_cell) + 3
		for k in dv.cells:
			if core.los(from_cell, z, k, core.dev_z(d, k)):
				c = k
				break
	match dv.kind:
		LevelData.Dev.EMITTER: return node_point(lv.cells[c].node, from_cell)
		LevelData.Dev.EYE: return pos(c, (dv.h + 0.75) * H) + Vector3(dv.dir.x, 0, dv.dir.y) * (T * 0.5 + 0.2)
		LevelData.Dev.VENT: return pos(c, lv.cells[c].h * H + 0.4)
	return pos(c, (lv.cells[c].h + 1.5) * H)

## 光节点朝向 from 一侧的墙面中心
func node_point(k: int, from_cell := -1) -> Vector3:
	var nd := lv.nodes[k]
	var best := pos(nd.cell, nd.z * 0.5 * H)
	var bd := -1e9
	var o := best
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _is(nd.cell, d.x, d.y, func(q): return not _solid(q)):
			var dir := Vector3(d.x, 0, d.y)
			var s := dir.dot((pos(from_cell) - pos(nd.cell)).normalized()) if from_cell >= 0 else 0.0
			if s > bd:
				bd = s
				o = best + dir * (T * 0.5 + 0.15)
	return o

func item_point(i: int) -> Vector3:
	return item_nodes[i].position + Vector3.UP * 1.5

# ———————————————————————— 与规则状态同步 ————————————————————————

func sync(instant := false) -> void:
	for i in item_nodes.size():
		if core.item_cell[i] != _item_cell_old[i] and not instant:
			var a: Dictionary = _anim[i]
			a.from = item_nodes[i].transform
			a.t = 0.0
			var tg := item_target(i)
			var dist: float = a.from.origin.distance_to(tg.origin)
			a.dur = 0.28 if dist < 3.5 else 0.85
			a.arc = 0.0 if dist < 3.5 else 1.0
		_item_cell_old[i] = core.item_cell[i]
	_sync_beams()
	_sync_gaze()
	var frozen := core.frozen()
	for p in _plates:
		var pl := lv.plates[p.i]
		var w := core.weight_sum(pl.cells)
		var dn: bool = w >= pl.need
		p.v = 1.0 if dn else 0.0
		var col := (Color(0.5, 1.0, 0.95) if pl.chronos else Mats.LIT) if dn else Mats.DIM
		p.mat.emission = col
		p.mat.emission_energy_multiplier = 3.0 if dn else 0.4
		p.l.modulate = col.lerp(Color.WHITE, 0.25 if dn else 0.7)
		p.l.position.y = p.y + (2.45 if core.body_cell.has(p.c) else 1.25)
		var g: String = _sig_glyph[_sig_of("plate", p.i)]
		if pl.chronos:
			p.l.text = "日晷" + (" 停" if dn else "")
		elif pl.need > 1:
			p.l.text = "%s %d/%d" % [g, mini(w, pl.need), pl.need]
	for nd in _nodes:
		var on: bool = core.is_on(lv.nodes[nd.i].emitter) if lv.nodes[nd.i].emitter >= 0 else core.lit >> nd.i & 1 == 1
		nd.mat.emission_energy_multiplier = 4.0 if on else 0.25
		nd.mat.albedo_color = nd.col * (0.4 if on else 0.25)
	for s in _scales:
		s.l.modulate = Mats.LIT if (core.tilt >> (2 * s.k) & 3) == 1 + s.side else Color(0.9, 0.9, 0.93)
	for p in _pads:
		p.mat.emission_energy_multiplier = 2.2 if core.is_on(p.d) else 0.1
	for v in _vents:
		var on := core.is_on(v.d)
		v.p.emitting = on
		v.mat.albedo_color = Color(0.5, 0.8, 1.0) * (0.75 if on else 0.16)
	for e in _eyes:
		var on := core.is_on(e.d)
		e.mat.emission_energy_multiplier = 4.0 if on else 0.05
		e.pu.scale.x = 0.45 if on else 0.12
	for f in _fires:
		f.n.visible = core.is_on(f.d)
	for g in _goals:
		g.v = 1.0 if core.body_cell.has(g.c) else 0.0
	for c in _conds:
		var on := core.is_on(c.dev)
		for t in c.toks:
			if t[1] >= 0:
				t[0].modulate = Mats.LIT if sig_true(t[1]) else Color(0.8, 0.82, 0.86)
			else:
				t[0].modulate = Color(0.8, 0.95, 1.0) if on else Color(0.75, 0.75, 0.78)
	for i in item_nodes.size():
		if core.kind(i) == LevelData.Item.CONNECTOR:
			var l := core.item_light[i] if core.placed(i) else 0
			var m: StandardMaterial3D = item_nodes[i].get_meta("mat")
			m.emission = Mats.LIGHT[l]
			m.albedo_color = Mats.LIGHT[l] * 0.5
			m.emission_energy_multiplier = 4.0 if l > 0 else 0.35
		elif core.kind(i) == LevelData.Item.EMBER:
			var col: Color = Mats.LIGHT[core.ember_color[i]]
			var f := item_nodes[i].get_node("flame")
			f.visible = core.ember_color[i] > 0
			f.get_child(0).material_override.albedo_color = col * 0.55
			f.get_child(1).material_override.emission = col.lerp(Color.WHITE, 0.3)
			f.get_child(2).light_color = col
	if instant:
		for g in _gates:
			g.v = 1.0 if core.is_on(g.d) else 0.0
			_pose_gate(g)
		for s in _scales:
			s.y = core.ground(s.c) * H
		for i in item_nodes.size():
			item_nodes[i].transform = item_target(i)
	var _f := frozen

func _pose_gate(g: Dictionary) -> void:
	if g.stone:
		var e: float = smoothstep(0.0, 1.0, g.v)
		for s in g.slabs:
			s.position.y = s.get_meta("y") - e * (wall_h - 0.02)
			s.visible = e < 0.995
	else:
		g.mat.set_shader_parameter("open", g.v)

func _beam(a: Vector3, b: Vector3, col: Color, r := 0.1, power := 1.0, dash := 0.0) -> void:
	if a.distance_to(b) < 0.02:
		return
	if _beam_n >= _beams.size():
		var mi := Shapes.inst(self, Shapes.cyl(1.0, 1.0, 1.0, 16), Mats.beam(), Vector3.ZERO, Vector3.ZERO, false)
		var cy := CylinderMesh.new()
		cy.top_radius = 1.0
		cy.bottom_radius = 1.0
		cy.height = 1.0
		cy.radial_segments = 14
		cy.rings = 0
		cy.cap_top = false
		cy.cap_bottom = false
		mi.mesh = cy
		_beams.append(mi)
	var m := _beams[_beam_n]
	_beam_n += 1
	m.visible = true
	var d := b - a
	var up := d.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	m.transform = Transform3D(Basis(x * r, d, x.cross(up) * r), (a + b) * 0.5)
	var sm: ShaderMaterial = m.material_override
	sm.set_shader_parameter("col", col)
	sm.set_shader_parameter("power", power)
	sm.set_shader_parameter("dash", dash)
	sm.set_shader_parameter("len", d.length())

func _light_end(c: int, z: int, from: int) -> Vector3:
	if lv.cells[c].node >= 0:
		return node_point(lv.cells[c].node, from)
	return pos(c, z * 0.5 * H)

func _sync_beams() -> void:
	_beam_n = 0
	for e in core.beams:
		var a := _light_end(e.a, e.za, e.b)
		var b := _light_end(e.b, e.zb, e.a)
		var cut: bool = e.ta < 1.0 or e.tb > 0.0
		if e.ca == 0 and e.cb == 0:
			_beam(a, b, Color(0.6, 0.65, 0.7), 0.02, 0.35, 2.5)
			continue
		if not cut:
			_beam(a, b, Mats.LIGHT[e.ca if e.ca != 0 else e.cb])
			continue
		if e.ca != 0:
			_beam(a, a.lerp(b, e.ta), Mats.LIGHT[e.ca])
		if e.cb != 0:
			_beam(b, a.lerp(b, e.tb), Mats.LIGHT[e.cb])
	for i in lv.items.size():
		if core.kind(i) == LevelData.Item.JAMMER and core.placed(i) and core.jam_target[i] >= 0:
			var c := core.item_cell[i]
			if core.dev_los(c, core.item_z(i), core.jam_target[i]):
				_beam(pos(c, core.item_z(i) * 0.5 * H - 0.12), dev_point(core.jam_target[i], c), Mats.JAM, 0.05, 0.9, 3.0)
	for k in range(_beam_n, _beams.size()):
		_beams[k].visible = false

func _sync_gaze() -> void:
	for n in _gaze:
		n.queue_free()
	_gaze = []
	for e in _eyes:
		if not core.is_on(e.d):
			continue
		var dv := lv.devs[e.d]
		var ax := dv.dir.x != 0
		for c in eye_cells(e.d):
			var g := core.surf(c) * H
			var top := (dv.h + 0.92) * H
			var sz := Vector3(T if ax else 1.7, top - g, 1.7 if ax else T)
			_gaze.append(Shapes.inst(self, Shapes.block(sz, 0.0), Mats.gaze(Vector2(dv.dir)), pos(c, g + 0.02), Vector3.ZERO, false))

func _process(dt: float) -> void:
	_t += dt
	if core == null:
		return
	var cut := 0.22 if cutaway else 1.0
	if _cut != cut:
		_cut = move_toward(_cut, cut, dt * 3.0)
		_tall.scale.y = _cut
		for q in _tall_parts:
			q.scale.y = _cut
	for g in _gates:
		var tg := 1.0 if core.is_on(g.d) else 0.0
		if g.v != tg:
			g.v = move_toward(g.v, tg, dt * (2.6 if g.stone else 3.5))
			_pose_gate(g)
	for s in _scales:
		s.y = move_toward(s.y, core.ground(s.c) * H, dt * 2.6)
		s.n.position.y = s.y
	for p in _plates:
		p.n.position.y = lerpf(p.n.position.y, p.y - p.v * 0.045, minf(1.0, dt * 12))
	for g in _goals:
		g.mat.emission_energy_multiplier = lerpf(g.mat.emission_energy_multiplier, 4.0 if g.v > 0 else 0.8 + 0.4 * sin(_t * 2.0), minf(1.0, dt * 6))
		g.col.visible = g.v > 0.0
	for i in item_nodes.size():
		var a: Dictionary = _anim[i]
		var tg := item_target(i)
		if a.t < 1.0:
			a.t = minf(1.0, a.t + dt / a.dur)
			var e: float = smoothstep(0.0, 1.0, a.t) if a.arc == 0.0 else a.t
			var x: Transform3D = a.from.interpolate_with(tg, e)
			if a.arc > 0.0:
				x.origin = arc(a.from.origin, tg.origin, e)
			item_nodes[i].transform = x
		else:
			item_nodes[i].transform = tg
		var cr := item_nodes[i].get_node_or_null("crystal")
		if cr:
			cr.rotation.y = _t * 0.8
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cp := cam.global_position
		var up := cam.global_basis.y
		var top_down := cam.global_basis.z.y > 0.8
		for l in _labels:
			_face(l, cp, top_down, up)
		for c in _conds:
			_face(c.node, cp, top_down, up)

func _face(n: Node3D, cp: Vector3, top_down: bool, up: Vector3) -> void:
	if top_down:
		# 俯瞰时放大并朝天，盖过墙体，当作平面图上的标注
		n.global_basis = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP).scaled(Vector3.ONE * 2.1)
		for l in ([n] if n is Label3D else n.get_children()):
			if l is Label3D:
				l.no_depth_test = true
		return
	if n.scale.x > 1.5:
		for l in ([n] if n is Label3D else n.get_children()):
			if l is Label3D:
				l.no_depth_test = false
	var d := cp - n.global_position
	d.y *= 0.4
	if d.length() > 0.1:
		n.global_basis = Basis.looking_at(-d)
