extends Node3D
# 角色模型和动作。全部用代码捏出来，模型默认面朝 +z，再整体转向左右
const C := preload("res://src/c.gd")
const Art := preload("res://src/art.gd")
const SKIN := Color("ffd9b8")
const HAIR := Color("22202e")
const SH := Color("33264f")     # 影子的身体
const SH2 := Color("4b3a72")
const PAPER := Color("f3e6c8")
const EYE := Color(1.0, 0.35, 0.25, 0.05)
var k := ""
var turn := Node3D.new()
var p := {}          # 部件
var mat: ShaderMaterial
var ph := 0.0
var ang := 1.0
var yaw := 62.0
var tilt := 0.0
var last_st := 0
var stt := 0.0
var sq := 0.0
var rib: MeshInstance3D
var ribp := []
var ribc := Color.WHITE
var ghost := false

func part(n: String, par: Node3D, pos: Vector3, f: Callable) -> Node3D:
	var i := MeshInstance3D.new()
	i.mesh = Art.mesh("pu_%s_%s" % [k, n], f)
	i.material_override = mat
	i.position = pos
	par.add_child(i)
	p[n] = i
	return i
func face_(s, y: float, z: float, r := 1.0) -> void:
	for q in [-1, 1]:
		s.ball(Vector3(q * 0.115 * r, y, z), Vector3(0.042, 0.062, 0.025) * r, Color("241c2c"), 7, 5)
		s.ball(Vector3(q * 0.115 * r + 0.012, y + 0.022 * r, z + 0.02 * r), Vector3.ONE * 0.014 * r, Color(1, 1, 1, 0.6), 5, 3)
		s.ball(Vector3(q * 0.185 * r, y - 0.075 * r, z - 0.03 * r), Vector3(0.045, 0.028, 0.02) * r, Color("ff9f8c"), 6, 4)
func make(kind: String) -> void:
	k = kind
	mat = Art.own_toon()
	add_child(turn)
	match k:
		"h0": _painter()
		"h1": _thief()
		"h2": _knight()
		"grunt", "archer", "shield", "bomber", "mage": _shade()
		"moth": _moth()
		"brute", "general": _clay()
		"nian": _nian()
		"kite": _kite()
		"jiao": _jiao()
		"ape": _ape()
		"forge": _forge()
		"umbra": _umbra()
func _painter() -> void:
	var robe := Color("e4eef4")
	var navy := Color("2f4a78")
	part("body", turn, Vector3.ZERO, func(s):
		s.lathe(Vector3.ZERO, [Vector2(0.36, 0.04), Vector2(0.34, 0.1), Vector2(0.27, 0.38), Vector2(0.21, 0.6), Vector2(0.23, 0.78), Vector2(0.12, 0.9), Vector2(0, 0.92)], [navy, robe, robe, robe, robe, navy, navy], 14, 0.85)
		s.lathe(Vector3(0, 0.55, 0), [Vector2(0.235, 0), Vector2(0.235, 0.1)], navy, 14, 0.88)
		s.box(Vector3(0.05, 0.4, 0.27), Vector3(0.1, 0.34, 0.03), Color("6fd6ff"))
		s.rod(Vector3(-0.05, 0.86, 0.17), Vector3(0.1, 0.62, 0.2), 0.03, 0.03, navy, 5))
	part("head", p.body, Vector3(0, 0.92, 0), func(s):
		s.ball(Vector3(0, 0.27, 0), Vector3(0.29, 0.28, 0.27), SKIN, 14, 9)
		s.ball(Vector3(0, 0.33, -0.05), Vector3(0.31, 0.27, 0.28), HAIR, 14, 9)
		s.ball(Vector3(-0.2, 0.36, 0.14), Vector3(0.11, 0.12, 0.13), HAIR, 8, 5)
		s.ball(Vector3(0.17, 0.4, 0.15), Vector3(0.14, 0.1, 0.12), HAIR, 8, 5)
		s.ball(Vector3(0, 0.64, -0.06), Vector3(0.13, 0.12, 0.13), HAIR, 9, 6)
		s.lathe(Vector3(0, 0.55, -0.06), [Vector2(0.1, 0), Vector2(0.1, 0.05)], Color("6fd6ff"), 10)
		s.rod(Vector3(-0.3, 0.7, -0.06), Vector3(0.28, 0.62, -0.06), 0.02, 0.025, Color("b87a4a"), 5)
		s.ball(Vector3(0.32, 0.615, -0.06), Vector3(0.06, 0.035, 0.035), Color("1c2030"), 6, 4)
		face_(s, 0.24, 0.245)
		s.rod(Vector3(-0.17, 0.335, 0.25), Vector3(-0.07, 0.345, 0.265), 0.012, 0.012, HAIR, 4)
		s.rod(Vector3(0.17, 0.35, 0.25), Vector3(0.07, 0.335, 0.265), 0.012, 0.012, HAIR, 4))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.2, 0.8, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(q * 0.03, -0.34, 0.03), 0.075, 0.15, robe, 9)
			s.rod(Vector3(q * 0.03, -0.31, 0.03), Vector3(q * 0.03, -0.35, 0.03), 0.155, 0.158, navy, 9)
			s.ball(Vector3(q * 0.03, -0.39, 0.03), Vector3.ONE * 0.065, SKIN, 7, 5))
	part("wp", p["arm1"], Vector3(0.03, -0.39, 0.05), func(s):
		s.rod(Vector3(0, -0.35, 0), Vector3(0, 0.62, 0), 0.028, 0.034, Color("a8663c"), 7)
		s.rod(Vector3(0, 0.62, 0), Vector3(0, 0.7, 0), 0.055, 0.055, C.GOLD, 7)
		s.lathe(Vector3(0, 0.7, 0), [Vector2(0.05, 0), Vector2(0.095, 0.08), Vector2(0.075, 0.18), Vector2(0.0, 0.34)], [Color("f4f0e4"), Color("e8e4dc"), Color("243048"), Color(0.3, 0.85, 1.0, 0.1)], 9))
	for q in [-1, 1]:
		part("leg%d" % q, turn, Vector3(q * 0.12, 0.14, 0), func(s): s.ball(Vector3(0, -0.08, 0.05), Vector3(0.09, 0.07, 0.15), Color("2a2a3a"), 7, 5))
	ribbon(Color("6fd6ff"))
func _thief() -> void:
	var red := Color("c93f4c")
	var dark := Color("3a2c40")
	part("body", turn, Vector3.ZERO, func(s):
		s.lathe(Vector3.ZERO, [Vector2(0.3, 0.34), Vector2(0.25, 0.45), Vector2(0.17, 0.58), Vector2(0.21, 0.78), Vector2(0.1, 0.9), Vector2(0, 0.92)], [red.darkened(0.2), red, red, red, dark, dark], 12, 0.8)
		s.lathe(Vector3(0, 0.55, 0), [Vector2(0.19, 0), Vector2(0.19, 0.08)], C.GOLD, 12, 0.85)
		s.box(Vector3(0, 0.44, 0.2), Vector3(0.14, 0.26, 0.03), Color("f0dcb8"))
		s.rod(Vector3(-0.16, 0.5, -0.2), Vector3(0.12, 0.95, -0.24), 0.075, 0.085, Color("7a4a30"), 7)
		for i in 3: s.rod(Vector3(0.12 + i * 0.03, 0.93, -0.24), Vector3(0.17 + i * 0.04, 1.1, -0.24), 0.012, 0.012, Color("f0e8d8"), 4))
	part("head", p.body, Vector3(0, 0.92, 0), func(s):
		s.ball(Vector3(0, 0.27, 0), Vector3(0.28, 0.27, 0.26), SKIN, 14, 9)
		s.ball(Vector3(0, 0.32, -0.05), Vector3(0.3, 0.27, 0.27), Color("4a2430"), 14, 9)
		s.ball(Vector3(-0.17, 0.4, 0.14), Vector3(0.15, 0.1, 0.13), Color("4a2430"), 8, 5)
		s.ball(Vector3(0.18, 0.37, 0.13), Vector3(0.12, 0.13, 0.12), Color("4a2430"), 8, 5)
		s.ball(Vector3(0, 0.5, -0.24), Vector3(0.11, 0.11, 0.11), Color("4a2430"), 8, 5)
		s.lathe(Vector3(0, 0.47, -0.27), [Vector2(0.085, 0), Vector2(0.085, 0.05)], C.GOLD, 9)
		s.lathe(Vector3(0, -0.02, 0), [Vector2(0.17, 0), Vector2(0.2, 0.05), Vector2(0.15, 0.1)], Color("ff5a5a"), 12)
		s.rod(Vector3(0.22, 0.52, 0.02), Vector3(0.34, 0.68, -0.04), 0.03, 0.0, Color("5ab0c0"), 5)
		face_(s, 0.24, 0.235)
		s.rod(Vector3(-0.17, 0.35, 0.235), Vector3(-0.07, 0.33, 0.25), 0.013, 0.013, Color("4a2430"), 4)
		s.rod(Vector3(0.17, 0.35, 0.235), Vector3(0.07, 0.33, 0.25), 0.013, 0.013, Color("4a2430"), 4))
	part("tail", p.head, Vector3(0, 0.5, -0.32), func(s): s.lathe(Vector3(0, -0.56, 0), [Vector2(0.0, 0), Vector2(0.07, 0.12), Vector2(0.09, 0.35), Vector2(0.05, 0.56)], Color("4a2430"), 8))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.19, 0.8, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(q * 0.02, -0.17, 0), 0.07, 0.06, red, 8)
			s.rod(Vector3(q * 0.02, -0.17, 0), Vector3(q * 0.03, -0.34, 0.03), 0.055, 0.06, dark, 8)
			s.ball(Vector3(q * 0.03, -0.38, 0.03), Vector3.ONE * 0.06, SKIN, 7, 5))
		part("leg%d" % q, turn, Vector3(q * 0.09, 0.42, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(0, -0.2, 0), 0.08, 0.07, dark, 8)
			s.rod(Vector3(0, -0.2, 0), Vector3(0, -0.36, 0), 0.075, 0.08, Color("7a4a30"), 8)
			s.ball(Vector3(0, -0.36, 0.05), Vector3(0.075, 0.06, 0.13), Color("7a4a30"), 7, 5))
	part("wp", p["arm-1"], Vector3(-0.03, -0.38, 0.06), func(s):
		var pts := []
		for i in 9:
			var a := -1.15 + 2.3 * i / 8.0
			pts.append(Vector3(0, sin(a) * 0.5, cos(a) * 0.34 - 0.2))
		for i in 8: s.rod(pts[i], pts[i + 1], 0.03, 0.03, Color("8a4a2c"), 6, false)
		s.rod(pts[0], pts[8], 0.007, 0.007, Color(1, 1, 0.9, 0.5), 3, false))
	ribbon(Color("ff5a5a"))
func _knight() -> void:
	var gold := Color("d9a441")
	var steel := Color("6d7690")
	part("body", turn, Vector3.ZERO, func(s):
		s.lathe(Vector3.ZERO, [Vector2(0.34, 0.3), Vector2(0.36, 0.42), Vector2(0.28, 0.5), Vector2(0.34, 0.75), Vector2(0.2, 0.92), Vector2(0, 0.95)], [gold, steel.darkened(0.2), steel, steel, gold, gold], 14, 0.85)
		s.lathe(Vector3(0, 0.46, 0), [Vector2(0.31, 0), Vector2(0.31, 0.09)], Color("8a2f28"), 14, 0.87)
		s.ball(Vector3(0, 0.7, 0.25), Vector3(0.13, 0.13, 0.05), gold, 10, 6)
		for q in [-1, 1]: s.ball(Vector3(q * 0.33, 0.84, 0), Vector3(0.15, 0.12, 0.16), gold, 10, 6)
		s.poly([Vector2(-0.24, 0.8), Vector2(0.24, 0.8), Vector2(0.32, 0.12), Vector2(-0.32, 0.12)], -0.34, -0.3, Color("a83a32")))
	part("head", p.body, Vector3(0, 0.94, 0), func(s):
		s.ball(Vector3(0, 0.25, 0), Vector3(0.28, 0.27, 0.26), SKIN.darkened(0.08), 14, 9)
		s.lathe(Vector3(0, 0.3, -0.02), [Vector2(0.33, 0), Vector2(0.32, 0.08), Vector2(0.25, 0.22), Vector2(0.1, 0.32), Vector2(0, 0.34)], [gold, steel, steel, steel, gold], 14)
		s.rod(Vector3(0, 0.6, -0.02), Vector3(0, 0.74, -0.02), 0.035, 0.02, gold, 6)
		s.lathe(Vector3(0, 0.7, -0.05), [Vector2(0.02, 0), Vector2(0.09, 0.1), Vector2(0.06, 0.25), Vector2(0, 0.34)], Color("e2503a"), 8)
		for q in [-1, 1]: s.box(Vector3(q * 0.27, 0.2, 0.0), Vector3(0.05, 0.25, 0.24), steel)
		s.ball(Vector3(0, 0.1, 0.16), Vector3(0.2, 0.13, 0.13), Color("4a3628"), 9, 6)
		s.ball(Vector3(0, 0.2, 0.27), Vector3(0.05, 0.04, 0.04), SKIN.darkened(0.15), 6, 4)
		face_(s, 0.26, 0.24)
		for q in [-1, 1]: s.rod(Vector3(q * 0.18, 0.345, 0.235), Vector3(q * 0.06, 0.33, 0.26), 0.02, 0.02, Color("4a3628"), 4))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.33, 0.8, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(q * 0.03, -0.2, 0), 0.09, 0.085, Color("5a3a34"), 8)
			s.rod(Vector3(q * 0.03, -0.18, 0), Vector3(q * 0.03, -0.36, 0.03), 0.1, 0.09, steel, 8)
			s.ball(Vector3(q * 0.03, -0.41, 0.03), Vector3.ONE * 0.08, SKIN.darkened(0.08), 7, 5))
		part("leg%d" % q, turn, Vector3(q * 0.14, 0.4, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(0, -0.2, 0), 0.11, 0.1, Color("5a3a34"), 8)
			s.rod(Vector3(0, -0.17, 0), Vector3(0, -0.34, 0), 0.115, 0.11, steel, 8)
			s.ball(Vector3(0, -0.33, 0.06), Vector3(0.11, 0.07, 0.17), steel.darkened(0.2), 7, 5))
	part("wp", p["arm1"], Vector3(0.03, -0.41, 0.06), func(s):
		s.rod(Vector3(0, -0.16, 0), Vector3(0, 0.12, 0), 0.03, 0.03, Color("5a3a34"), 6)
		s.box(Vector3(0, 0.14, 0), Vector3(0.08, 0.06, 0.28), gold)
		s.box(Vector3(0, 0.62, 0), Vector3(0.035, 0.92, 0.15), Color("cdd8ec"))
		s.box(Vector3(0, 0.62, 0), Vector3(0.045, 0.86, 0.05), Color(0.85, 0.92, 1.0, 0.7))
		s.rod(Vector3(0, 1.07, 0), Vector3(0, 1.24, 0), 0.075, 0.0, Color("cdd8ec"), 4))
	part("sh", turn, Vector3(-0.3, 0.72, 0.28), func(s):
		s.at(Vector3.ZERO, Vector3(PI / 2, 0, 0))
		s.lathe(Vector3.ZERO, [Vector2(0.46, 0), Vector2(0.48, 0.05), Vector2(0.4, 0.09), Vector2(0.16, 0.12), Vector2(0.12, 0.19), Vector2(0, 0.21)], [steel, gold, Color("a83a32"), Color("a83a32"), gold, gold], 18)
		for i in 8: s.ball(Vector3(cos(i * PI / 4) * 0.33, 0.1, sin(i * PI / 4) * 0.33), Vector3.ONE * 0.035, gold, 5, 3))
	ribbon(Color("ffc55a"))
func mask(s, y: float, z: float, r: float, style := 0) -> void: # 纸面具
	s.at(Vector3(0, y, z)).ball(Vector3.ZERO, Vector3(0.23, 0.27, 0.08) * r, PAPER, 12, 7)
	for q in [-1, 1]:
		s.at(Vector3(0, y, z)).ball(Vector3(q * 0.09, 0.05, 0.07) * r, Vector3(0.05, 0.03 + 0.025 * (style % 2), 0.02) * r, EYE, 7, 4)
		s.rod(Vector3(q * 0.16, 0.14 - 0.04 * style, 0.05) * r, Vector3(q * 0.04, 0.1, 0.075) * r, 0.014 * r, 0.018 * r, Color("a02a2a"), 4)
	s.rod(Vector3(-0.07, -0.12, 0.065) * r, Vector3(0.07, -0.12 + 0.03 * style, 0.065) * r, 0.014 * r, 0.014 * r, Color("a02a2a"), 4)
	s.at(Vector3.ZERO)
func _shade() -> void:
	part("body", turn, Vector3.ZERO, func(s):
		var c1 := Color(0.30, 0.2, 0.52, 0.85)
		if k == "bomber":
			s.lathe(Vector3(0, 0.12, 0), [Vector2(0.1, 0), Vector2(0.36, 0.14), Vector2(0.42, 0.42), Vector2(0.34, 0.74), Vector2(0.14, 0.86), Vector2(0, 0.88)], [Color("5a2a2a"), Color(1, 0.3, 0.15, 0.55), Color(1, 0.4, 0.2, 0.45), Color(1, 0.3, 0.15, 0.55), Color("5a2a2a"), Color("5a2a2a")], 12)
			for i in 6: s.rod(Vector3(cos(i * PI / 3) * 0.3, 0.2, sin(i * PI / 3) * 0.3), Vector3(cos(i * PI / 3) * 0.3, 0.9, sin(i * PI / 3) * 0.3), 0.015, 0.015, Color("3a1a1a"), 4)
			s.rod(Vector3(0, 0.98, 0), Vector3(0.1, 1.2, 0), 0.02, 0.02, Color("e8d8b8"), 5)
			s.ball(Vector3(0.1, 1.22, 0), Vector3.ONE * 0.05, Color(1, 0.8, 0.3, 0.02), 6, 4)
			mask(s, 0.55, 0.4, 0.85, 1)
		else:
			s.lathe(Vector3.ZERO, [Vector2(0.04, 0.0), Vector2(0.24, 0.12), Vector2(0.32, 0.4), Vector2(0.26, 0.75), Vector2(0.16, 0.95), Vector2(0, 1.0)], [c1, SH, SH, SH, SH2, SH2], 12, 0.85)
			for i in 7: s.rod(Vector3(cos(i * 0.9) * 0.22, 0.2, sin(i * 0.9) * 0.2), Vector3(cos(i * 0.9 + 0.2) * 0.26, -0.02, sin(i * 0.9) * 0.24), 0.09, 0.0, c1, 5)
			if k == "mage":
				s.lathe(Vector3(0, 0.3, 0), [Vector2(0.38, 0), Vector2(0.3, 0.3), Vector2(0.2, 0.62)], Color("5a7a3a"), 12, 0.85))
	part("head", p.body, Vector3(0, 0.95, 0), func(s):
		if k == "bomber": return
		s.ball(Vector3(0, 0.22, 0), Vector3(0.25, 0.27, 0.24), SH2, 12, 8)
		mask(s, 0.21, 0.2, 1.0, {"grunt": 0, "archer": 1, "shield": 2, "mage": 1}.get(k, 0))
		if k == "archer": s.lathe(Vector3(0, 0.34, 0), [Vector2(0.5, 0), Vector2(0.28, 0.13), Vector2(0, 0.3)], Color("b8975a"), 14)
		elif k == "shield": s.lathe(Vector3(0, 0.3, 0), [Vector2(0.3, 0), Vector2(0.25, 0.18), Vector2(0.06, 0.28), Vector2(0.03, 0.5)], Color("5b6070"), 10)
		elif k == "mage":
			s.lathe(Vector3(0, 0.38, 0), [Vector2(0.42, 0), Vector2(0.24, 0.05), Vector2(0.24, 0.24), Vector2(0, 0.26)], Color("2a2a3a"), 12)
			s.box(Vector3(0, 0.24, 0.3), Vector3(0.14, 0.42, 0.02), Color(1.0, 0.85, 0.4, 0.6))
		elif k == "grunt":
			for q in [-1, 1]: s.rod(Vector3(q * 0.13, 0.42, 0), Vector3(q * 0.24, 0.62, 0), 0.06, 0.0, SH, 6))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.24, 0.78, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(q * 0.05, -0.36, 0.03), 0.075, 0.05, SH2, 7)
			for i in 3: s.rod(Vector3(q * 0.05, -0.36, 0.03), Vector3(q * 0.05 + (i - 1) * 0.05, -0.47, 0.07), 0.025, 0.0, SH2, 4))
	match k:
		"grunt":
			part("wp", p["arm1"], Vector3(0.05, -0.38, 0.05), func(s):
				s.rod(Vector3(0, -0.1, 0), Vector3(0, 0.7, 0), 0.04, 0.11, Color("6d4228"), 7)
				s.ball(Vector3(0, 0.72, 0), Vector3.ONE * 0.13, Color("5b6070"), 7, 5))
		"archer": part("wp", p["arm-1"], Vector3(-0.05, -0.38, 0.06), func(s):
			for i in 6: s.rod(Vector3(0, sin(-1.2 + i * 0.4) * 0.45, cos(-1.2 + i * 0.4) * 0.3 - 0.15), Vector3(0, sin(-0.8 + i * 0.4) * 0.45, cos(-0.8 + i * 0.4) * 0.3 - 0.15), 0.025, 0.025, Color("8a5a3a"), 5, false))
		"shield":
			part("wp", p["arm1"], Vector3(0.05, -0.38, 0.05), func(s): s.box(Vector3(0, 0.4, 0), Vector3(0.04, 0.8, 0.13), Color("8890a4")))
			part("sh", turn, Vector3(-0.1, 0.62, 0.42), func(s):
				s.poly([Vector2(-0.36, -0.55), Vector2(0.36, -0.55), Vector2(0.4, 0.45), Vector2(0, 0.62), Vector2(-0.4, 0.45)], -0.05, 0.05, Color("6a4a3a"))
				s.box(Vector3(0, 0, 0.06), Vector3(0.12, 1.0, 0.03), Color("5b6070"))
				s.ball(Vector3(0, 0.08, 0.08), Vector3(0.14, 0.14, 0.06), Color(1, 0.35, 0.25, 0.5), 8, 5))
		"mage":
			part("wp", p["arm1"], Vector3(0.05, -0.38, 0.05), func(s):
				s.rod(Vector3(0, -0.4, 0), Vector3(0, 0.55, 0), 0.025, 0.025, Color("6d4228"), 5)
				s.ball(Vector3(0, 0.65, 0), Vector3.ONE * 0.12, Color(0.5, 1.0, 0.5, 0.1), 8, 5))
func _moth() -> void:
	part("body", turn, Vector3(0, 0.4, 0), func(s):
		s.lathe(Vector3(0, -0.25, 0), [Vector2(0.06, 0), Vector2(0.2, 0.12), Vector2(0.2, 0.34), Vector2(0.06, 0.46)], Color(1, 0.65, 0.3, 0.25), 9)
		s.ball(Vector3(0, 0.3, 0.05), Vector3.ONE * 0.16, SH2, 9, 6)
		for q in [-1, 1]:
			s.ball(Vector3(q * 0.08, 0.33, 0.17), Vector3.ONE * 0.045, EYE, 6, 4)
			s.rod(Vector3(q * 0.06, 0.42, 0.05), Vector3(q * 0.2, 0.66, 0.1), 0.014, 0.01, SH2, 4))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.1, 0.05, -0.05), func(s):
			s.poly([Vector2(0, 0.1), Vector2(q * 0.4, 0.5), Vector2(q * 0.72, 0.42), Vector2(q * 0.6, 0.05), Vector2(q * 0.42, -0.3), Vector2(q * 0.15, -0.22)], -0.015, 0.015, Color("8a6ab0"))
			s.ball(Vector3(q * 0.44, 0.22, 0), Vector3(0.12, 0.12, 0.03), Color(1.0, 0.8, 0.4, 0.4), 8, 4))
func _clay() -> void:
	var g := k == "general"
	var c1 := Color("8d7a66") if g else Color("7a6a78")
	var c2 := Color("5d4c40") if g else Color("4a3c50")
	part("body", turn, Vector3.ZERO, func(s):
		s.lathe(Vector3(0, 0.7, 0), [Vector2(0.55, 0), Vector2(0.6, 0.2), Vector2(0.62, 0.6), Vector2(0.75, 1.0), Vector2(0.35, 1.35), Vector2(0, 1.4)], [c2, c1, c2, c1, c1, c1], 12, 0.8)
		for i in 5: for j in 3: s.box(Vector3(-0.4 + i * 0.2, 0.95 + j * 0.22, 0.5 + 0.04 * j - 0.05 * absf(i - 2)), Vector3(0.18, 0.2, 0.06), c1.lightened(0.1 * ((i + j) % 2)))
		for q in [-1, 1]: s.ball(Vector3(q * 0.72, 1.75, 0), Vector3(0.32, 0.26, 0.32), c2, 9, 6)
		if g: s.poly([Vector2(-0.6, 1.8), Vector2(0.6, 1.8), Vector2(0.8, 0.2), Vector2(-0.8, 0.2)], -0.66, -0.6, Color("7a2a2a")))
	part("head", p.body, Vector3(0, 2.0, 0.05), func(s):
		s.ball(Vector3(0, 0.25, 0), Vector3(0.32, 0.34, 0.3), c1, 11, 7)
		for q in [-1, 1]: s.ball(Vector3(q * 0.12, 0.27, 0.27), Vector3(0.06, 0.035, 0.03), EYE, 7, 4)
		s.box(Vector3(0, 0.06, 0.28), Vector3(0.22, 0.05, 0.06), c2)
		if g:
			s.lathe(Vector3(0, 0.36, 0), [Vector2(0.38, 0), Vector2(0.32, 0.2), Vector2(0.1, 0.36), Vector2(0.05, 0.7), Vector2(0, 0.72)], C.GOLD.darkened(0.2), 12)
			s.lathe(Vector3(0, 0.95, 0), [Vector2(0.03, 0), Vector2(0.14, 0.15), Vector2(0, 0.45)], Color("b83a2a"), 8)
		else: s.rod(Vector3(0, 0.5, -0.05), Vector3(0, 0.75, -0.1), 0.14, 0.09, c2, 8))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.75, 1.7, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(q * 0.08, -0.5, 0), 0.19, 0.17, c1, 8)
			s.rod(Vector3(q * 0.08, -0.5, 0), Vector3(q * 0.06, -0.95, 0.1), 0.2, 0.22, c2, 8)
			s.ball(Vector3(q * 0.06, -1.05, 0.1), Vector3.ONE * 0.2, c1, 8, 5))
		part("leg%d" % q, turn, Vector3(q * 0.32, 0.85, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(0, -0.72, 0), 0.24, 0.22, c2, 8)
			s.ball(Vector3(0, -0.75, 0.1), Vector3(0.24, 0.13, 0.34), c1, 8, 5))
	part("wp", p["arm1"], Vector3(0.06, -1.05, 0.15), func(s):
		s.rod(Vector3(0, -0.3, 0), Vector3(0, 1.3, 0), 0.06, 0.06, Color("6d4228"), 7)
		s.box(Vector3(0, 1.4, 0), Vector3(0.5, 0.55, 0.9), Color("5b6070"))
		for q in [-1, 1]: s.box(Vector3(0, 1.4, q * 0.42), Vector3(0.56, 0.6, 0.12), C.GOLD.darkened(0.25)))
	if g: part("sh", turn, Vector3(-0.35, 1.25, 0.85), func(s):
		s.poly([Vector2(-0.6, -1.0), Vector2(0.6, -1.0), Vector2(0.66, 0.8), Vector2(0, 1.05), Vector2(-0.66, 0.8)], -0.07, 0.07, Color("5d6a58"))
		s.ring(Vector3(0, 0.1, 0.09), 0.36, 0.05, C.GOLD.darkened(0.1)); s.ball(Vector3(0, 0.1, 0.08), Vector3(0.2, 0.2, 0.08), Color(1, 0.4, 0.2, 0.4), 9, 5))
	scale = Vector3.ONE * (1.25 if g else 0.95)
func _nian() -> void:
	yaw = 72
	var r := Color("c8352b")
	part("body", turn, Vector3(0, 1.0, 0), func(s):
		s.at(Vector3(0, 0, -0.4), Vector3(PI / 2, 0, 0)).lathe(Vector3(0, -1.1, 0), [Vector2(0.1, 0), Vector2(0.55, 0.25), Vector2(0.62, 0.9), Vector2(0.72, 1.6), Vector2(0.5, 2.0), Vector2(0, 2.1)], [r, r, r.lightened(0.1), r, r, r], 12)
		s.at(Vector3.ZERO)
		for i in 6: s.at(Vector3(0, 0.62 - 0.02 * i, 0.4 - i * 0.32), Vector3(-0.5, 0, 0)).rod(Vector3.ZERO, Vector3(0, 0.42, 0), 0.13, 0.0, C.GOLD, 5)
		s.at(Vector3.ZERO))
	part("head", p.body, Vector3(0, 0.35, 0.75), func(s):
		s.ball(Vector3(0, 0.1, 0.1), Vector3(0.68, 0.6, 0.6), r, 13, 9)
		for i in 14: s.at(Vector3(cos(i * TAU / 14) * 0.62, 0.1 + sin(i * TAU / 14) * 0.6, -0.12), Vector3(0, 0, i * TAU / 14 - PI / 2)).lathe(Vector3.ZERO, [Vector2(0.2, 0), Vector2(0.16, 0.25), Vector2(0, 0.5)], [C.GOLD, Color("ff8a3a"), Color(1, 0.4, 0.2, 0.5)], 6)
		s.at(Vector3.ZERO)
		for q in [-1, 1]:
			s.ball(Vector3(q * 0.28, 0.3, 0.58), Vector3(0.17, 0.17, 0.1), Color("fff4dc"), 9, 6)
			s.ball(Vector3(q * 0.27, 0.29, 0.67), Vector3(0.08, 0.09, 0.05), Color(1, 0.5, 0.1, 0.05), 7, 5)
			s.rod(Vector3(q * 0.45, 0.52, 0.5), Vector3(q * 0.12, 0.44, 0.68), 0.07, 0.05, C.GOLD, 6)
			s.rod(Vector3(q * 0.3, 0.6, 0.15), Vector3(q * 0.42, 1.1, -0.1), 0.1, 0.0, C.GOLD, 7)
		s.ball(Vector3(0, 0.08, 0.68), Vector3(0.2, 0.14, 0.14), C.GOLD, 9, 6)
		s.box(Vector3(0, -0.12, 0.58), Vector3(0.8, 0.12, 0.3), Color("fff4dc"))
		s.rod(Vector3(0, 0.65, 0.3), Vector3(0, 1.2, 0.45), 0.12, 0.0, Color(1, 0.8, 0.4, 0.5), 8))
	part("jaw", p.head, Vector3(0, -0.2, 0.3), func(s):
		s.box(Vector3(0, -0.1, 0.18), Vector3(0.78, 0.16, 0.5), r.darkened(0.2))
		s.box(Vector3(0, 0.0, 0.22), Vector3(0.62, 0.08, 0.4), Color("ff9a8a"))
		s.lathe(Vector3(0, -0.42, 0.3), [Vector2(0.0, 0), Vector2(0.13, 0.1), Vector2(0.2, 0.3)], C.GOLD, 8))
	for q in [-1, 1]:
		for z in [0, 1]:
			part(["leg%d", "arm%d"][z] % q, turn, Vector3(q * 0.42, 0.75, -0.95 + z * 1.4), func(s):
				s.rod(Vector3.ZERO, Vector3(0, -0.55, 0), 0.24, 0.17, r.darkened(0.1), 8)
				s.lathe(Vector3(0, -0.62, 0), [Vector2(0.22, 0), Vector2(0.27, 0.16), Vector2(0.2, 0.3)], C.GOLD, 9)
				s.ball(Vector3(0, -0.64, 0.08), Vector3(0.22, 0.12, 0.28), r, 8, 5))
	part("tail", p.body, Vector3(0, 0.2, -1.5), func(s):
		for i in 5: s.at(Vector3.ZERO, Vector3(-0.9 + 0.12 * i, (i - 2) * 0.35, 0)).lathe(Vector3.ZERO, [Vector2(0.08, 0), Vector2(0.16, 0.4), Vector2(0, 0.9)], [r, C.GOLD, Color(1, 0.5, 0.2, 0.5)], 6))
func _kite() -> void:
	yaw = 40
	part("body", turn, Vector3(0, 0.9, 0), func(s):
		s.poly([Vector2(0, 1.0), Vector2(1.5, 0.35), Vector2(0.9, 0.0), Vector2(0, -0.95), Vector2(-0.9, 0.0), Vector2(-1.5, 0.35)], -0.04, 0.04, Color("e8dcc0"))
		s.poly([Vector2(0, 0.85), Vector2(0.55, 0.3), Vector2(0, -0.75), Vector2(-0.55, 0.3)], 0.04, 0.08, Color("c8402e"))
		s.rod(Vector3(-1.5, 0.35, 0.06), Vector3(1.5, 0.35, 0.06), 0.035, 0.035, Color("8a5a3a"), 5)
		s.rod(Vector3(0, 1.0, 0.06), Vector3(0, -0.95, 0.06), 0.035, 0.035, Color("8a5a3a"), 5)
		for q in [-1, 1]:
			s.ball(Vector3(q * 0.24, 0.32, 0.12), Vector3(0.17, 0.12, 0.05), Color("fff4dc"), 9, 5)
			s.ball(Vector3(q * 0.24, 0.32, 0.16), Vector3(0.07, 0.09, 0.03), EYE, 7, 5)
			s.poly([Vector2(q * 0.75, 0.32), Vector2(q * 1.3, 0.34), Vector2(q * 0.85, 0.08)], 0.04, 0.07, Color("3a6a9a"))
		for i in 5: s.rod(Vector3(-0.24 + i * 0.12, -0.05, 0.1), Vector3(-0.2 + i * 0.12, -0.2, 0.1), 0.05, 0.0, Color("fff4dc"), 4))
	for i in 4: part("t%d" % i, p.body if i == 0 else p["t%d" % (i - 1)], Vector3(0, -0.95 if i == 0 else -0.6, 0), func(s):
		s.rod(Vector3.ZERO, Vector3(0, -0.6, 0), 0.02, 0.02, Color("e8d8b8"), 4)
		s.poly([Vector2(0, -0.45), Vector2(0.3, -0.3), Vector2(0.3, -0.6)], -0.02, 0.02, Color(1, 0.6, 0.3, 0.6))
		s.poly([Vector2(0, -0.45), Vector2(-0.3, -0.3), Vector2(-0.3, -0.6)], -0.02, 0.02, Color(1, 0.6, 0.3, 0.6)))
func _jiao() -> void:
	yaw = 70
	var ink := Color("2a3a5c")
	part("body", turn, Vector3.ZERO, func(s):
		for i in 7:
			var y := i * 0.36
			s.ball(Vector3(0, y, -0.5 * sin(i * 0.55)), Vector3(0.62 - 0.03 * i, 0.32, 0.62 - 0.03 * i), ink.lightened(0.06 * (i % 2)), 12, 6)
			s.rod(Vector3(0, y, -0.5 * sin(i * 0.55) - 0.5), Vector3(0, y + 0.25, -0.5 * sin(i * 0.55) - 0.95), 0.14, 0.0, Color(0.35, 0.7, 1.0, 0.45), 5)
			s.ball(Vector3(0, y, -0.5 * sin(i * 0.55) + 0.32), Vector3(0.4, 0.22, 0.3), Color("a8c4dc"), 9, 5))
	part("head", p.body, Vector3(0, 2.55, 0.1), func(s):
		s.ball(Vector3(0, 0.1, 0.0), Vector3(0.55, 0.45, 0.55), ink, 12, 8)
		s.ball(Vector3(0, 0.0, 0.62), Vector3(0.34, 0.24, 0.55), ink.lightened(0.08), 11, 7)
		for q in [-1, 1]:
			s.ball(Vector3(q * 0.34, 0.27, 0.32), Vector3(0.13, 0.13, 0.12), Color("e8f0f8"), 9, 6)
			s.rod(Vector3(q * 0.25, 0.42, -0.1), Vector3(q * 0.5, 1.05, -0.65), 0.09, 0.0, Color("d8c890"), 7)
			s.rod(Vector3(q * 0.36, 0.7, -0.34), Vector3(q * 0.7, 0.95, -0.3), 0.05, 0.0, Color("d8c890"), 5)
			s.rod(Vector3(q * 0.25, -0.02, 1.05), Vector3(q * 0.75, 0.15, 0.7), 0.03, 0.005, Color(0.5, 0.85, 1.0, 0.4), 4)
			s.ball(Vector3(q * 0.12, 0.17, 1.08), Vector3.ONE * 0.06, Color("16203a"), 6, 4)
		for i in 7: s.at(Vector3(cos(i * PI / 6) * 0.5, 0.1 + sin(i * PI / 6) * 0.42, -0.3), Vector3(-1.2, 0, i * PI / 6 - PI / 2)).lathe(Vector3.ZERO, [Vector2(0.14, 0), Vector2(0, 0.55)], Color(0.35, 0.7, 1.0, 0.5), 5)
		s.at(Vector3.ZERO))
	part("jaw", p.head, Vector3(0, -0.15, 0.2), func(s):
		s.ball(Vector3(0, -0.05, 0.4), Vector3(0.28, 0.1, 0.45), ink.darkened(0.15), 10, 5)
		for i in 4: s.rod(Vector3(-0.18 + 0.12 * i, 0.0, 0.72), Vector3(-0.18 + 0.12 * i, 0.14, 0.74), 0.03, 0.0, Color("fff4dc"), 4))
func _ape() -> void:
	var f := Color("dfe8f4")
	var d_ := Color("9fb0cc")
	part("body", turn, Vector3.ZERO, func(s):
		s.lathe(Vector3(0, 0.5, 0), [Vector2(0.5, 0), Vector2(0.7, 0.3), Vector2(0.85, 1.0), Vector2(0.75, 1.5), Vector2(0.3, 1.8), Vector2(0, 1.85)], [d_, f, f, f, f, f], 13, 0.85)
		s.ball(Vector3(0, 1.4, 0.45), Vector3(0.5, 0.42, 0.25), Color("8fa0c0"), 10, 6)
		for i in 12: s.rod(Vector3(cos(i * 0.52) * 0.72, 1.7 - 0.1 * (i % 3), sin(i * 0.52) * 0.6), Vector3(cos(i * 0.52) * 1.0, 1.45 - 0.1 * (i % 3), sin(i * 0.52) * 0.85), 0.16, 0.0, f, 5))
	part("head", p.body, Vector3(0, 2.1, 0.35), func(s):
		s.ball(Vector3(0, 0.2, 0), Vector3(0.45, 0.44, 0.42), f, 12, 8)
		s.ball(Vector3(0, 0.12, 0.26), Vector3(0.33, 0.3, 0.2), Color("6a7aa0"), 11, 7)
		s.ball(Vector3(0, -0.02, 0.38), Vector3(0.22, 0.14, 0.12), Color("8090b4"), 9, 5)
		for q in [-1, 1]:
			s.ball(Vector3(q * 0.13, 0.2, 0.44), Vector3(0.06, 0.05, 0.03), Color(0.4, 0.9, 1.0, 0.05), 7, 4)
			s.rod(Vector3(q * 0.24, 0.34, 0.4), Vector3(q * 0.05, 0.27, 0.47), 0.05, 0.04, f, 5)
			s.rod(Vector3(q * 0.1, -0.06, 0.46), Vector3(q * 0.1, 0.07, 0.49), 0.035, 0.0, Color("fff4dc"), 4)
			s.rod(Vector3(q * 0.3, 0.45, 0), Vector3(q * 0.55, 0.85, -0.1), 0.1, 0.0, Color(0.6, 0.9, 1.0, 0.7), 6))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.85, 1.95, 0.1), func(s):
			s.rod(Vector3.ZERO, Vector3(q * 0.18, -0.75, 0.05), 0.28, 0.22, f, 9)
			s.rod(Vector3(q * 0.18, -0.75, 0.05), Vector3(q * 0.1, -1.45, 0.2), 0.27, 0.3, f, 9)
			s.ball(Vector3(q * 0.1, -1.6, 0.22), Vector3(0.3, 0.26, 0.3), Color("6a7aa0"), 9, 6))
		part("leg%d" % q, turn, Vector3(q * 0.36, 0.7, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(0, -0.5, 0), 0.3, 0.26, f, 8)
			s.ball(Vector3(0, -0.58, 0.12), Vector3(0.28, 0.13, 0.4), Color("6a7aa0"), 8, 5))
func _forge() -> void:
	var b := Color("5a3a34")
	var hot := Color(1.0, 0.45, 0.12, 0.12)
	part("body", turn, Vector3.ZERO, func(s):
		s.lathe(Vector3(0, 0.55, 0), [Vector2(0.5, 0), Vector2(0.85, 0.35), Vector2(0.95, 0.95), Vector2(0.75, 1.5), Vector2(0.45, 1.8), Vector2(0.5, 2.0)], [b, b, b.lightened(0.08), b, b, b.darkened(0.2)], 13, 0.9)
		s.at(Vector3(0, 1.35, 0.72)).ball(Vector3.ZERO, Vector3(0.42, 0.46, 0.2), hot, 12, 7)
		s.at(Vector3.ZERO)
		for i in 5: s.rod(Vector3(-0.4 + i * 0.2, 0.95, 0.93), Vector3(-0.4 + i * 0.2, 1.75, 0.9), 0.045, 0.045, Color("2a2024"), 5)
		s.ring(Vector3(0, 1.35, 0.86), 0.5, 0.09, Color("2a2024"))
		for i in 9: s.rod(Vector3(cos(i * 0.7) * 0.9, 1.0 + 0.3 * sin(i * 2.0), sin(i * 0.7) * 0.8), Vector3(cos(i * 0.7 + 0.25) * 0.93, 1.35 + 0.3 * sin(i * 2.0), sin(i * 0.7 + 0.25) * 0.83), 0.03, 0.03, hot, 4))
	part("head", p.body, Vector3(0, 2.45, 0.05), func(s):
		s.lathe(Vector3(0, 0, 0), [Vector2(0.3, 0), Vector2(0.45, 0.15), Vector2(0.42, 0.45), Vector2(0.25, 0.6)], b.lightened(0.1), 11)
		for q in [-1, 1]: s.ball(Vector3(q * 0.16, 0.32, 0.4), Vector3(0.09, 0.06, 0.05), hot, 7, 5)
		s.box(Vector3(0, 0.13, 0.42), Vector3(0.4, 0.07, 0.08), hot)
		for i in 5: s.rod(Vector3(cos(i * TAU / 5) * 0.15, 0.55, sin(i * TAU / 5) * 0.15), Vector3(cos(i * TAU / 5) * 0.24, 0.95 + 0.12 * (i % 2), sin(i * TAU / 5) * 0.2), 0.12, 0.0, hot, 6))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.92, 2.0, 0), func(s):
			s.ball(Vector3.ZERO, Vector3.ONE * 0.32, b, 9, 6)
			s.rod(Vector3(q * 0.05, -0.2, 0), Vector3(q * 0.15, -0.8, 0.05), 0.17, 0.2, hot, 7)
			s.box(Vector3(q * 0.15, -1.15, 0.1), Vector3(0.55, 0.65, 0.6), b.lightened(0.06)))
		part("leg%d" % q, turn, Vector3(q * 0.4, 0.65, 0), func(s): s.box(Vector3(0, -0.3, 0.05), Vector3(0.42, 0.65, 0.55), b.darkened(0.1)))
func _umbra() -> void:
	var c1 := Color("2a2140")
	part("body", turn, Vector3.ZERO, func(s):
		s.lathe(Vector3.ZERO, [Vector2(0.72, 0), Vector2(0.6, 0.4), Vector2(0.38, 1.1), Vector2(0.44, 1.6), Vector2(0.2, 1.85), Vector2(0, 1.86)], [Color(0.45, 0.3, 0.8, 0.6), c1, c1, c1.lightened(0.05), Color("8a7ab0"), c1], 14, 0.85)
		s.lathe(Vector3(0, 1.02, 0), [Vector2(0.42, 0), Vector2(0.42, 0.12)], C.GOLD.darkened(0.3), 14, 0.87)
		s.box(Vector3(0, 0.6, 0.42), Vector3(0.24, 0.8, 0.04), Color("4a3a78")))
	part("head", p.body, Vector3(0, 1.85, 0), func(s): # 空灯笼脑袋
		s.lathe(Vector3(0, 0.02, 0), [Vector2(0.14, 0), Vector2(0.33, 0.12), Vector2(0.38, 0.35), Vector2(0.33, 0.6), Vector2(0.14, 0.72), Vector2(0.14, 0.78), Vector2(0, 0.78)], Color("5a5078"), 12)
		for i in 8: s.rod(Vector3(cos(i * PI / 4) * 0.35, 0.12, sin(i * PI / 4) * 0.35), Vector3(cos(i * PI / 4) * 0.35, 0.6, sin(i * PI / 4) * 0.35), 0.02, 0.02, Color("1a1428"), 4)
		for q in [-1, 1]: s.ball(Vector3(q * 0.13, 0.38, 0.35), Vector3(0.05, 0.09, 0.03), Color(0.75, 0.6, 1.0, 0.02), 7, 5)
		s.rod(Vector3(0, 0.78, 0), Vector3(0, 0.95, 0), 0.02, 0.02, C.GOLD, 4))
	for q in [-1, 1]:
		part("arm%d" % q, p.body, Vector3(q * 0.4, 1.6, 0), func(s):
			s.rod(Vector3.ZERO, Vector3(q * 0.08, -0.75, 0.05), 0.12, 0.28, c1, 9)
			s.ball(Vector3(q * 0.08, -0.82, 0.08), Vector3.ONE * 0.1, Color("8a7ab0"), 7, 5))
	part("wp", p["arm1"], Vector3(0.08, -0.82, 0.1), func(s):
		s.rod(Vector3(0, -1.0, 0), Vector3(0, 1.3, 0), 0.035, 0.035, Color("4a3a5a"), 6)
		s.ring(Vector3(0, 1.5, 0), 0.22, 0.04, C.GOLD.darkened(0.3))
		s.ball(Vector3(0, 1.5, 0), Vector3.ONE * 0.1, Color(0.6, 0.45, 1.0, 0.05), 7, 5))
func ribbon(c: Color) -> void:
	ribc = c
	rib = MeshInstance3D.new()
	rib.mesh = ImmediateMesh.new()
	rib.material_override = Art.mix_mat(Color.WHITE)
	(rib.material_override as StandardMaterial3D).vertex_color_use_as_albedo = true
	rib.top_level = true
	add_child(rib)
func _rib(dt: float) -> void:
	if not is_inside_tree(): return
	var o: Vector3 = p.head.global_transform * Vector3(0, 0.02, -0.18)
	if ribp.is_empty() or (ribp[0] as Vector3).distance_to(o) > 4:
		ribp.clear()
		for i in 8: ribp.append(o)
	ribp[0] = o
	for i in range(1, 8):
		var q: Vector3 = ribp[i]
		q += Vector3(-ang * 0.4, -1.5 + 0.6 * sin(ph * 0.7 + i * 0.8), 0) * dt
		var dd: Vector3 = q - ribp[i - 1]
		if dd.length() > 0.15: q = ribp[i - 1] + dd.normalized() * 0.15
		q.z = o.z - 0.02 * i
		ribp[i] = q
	var m := rib.mesh as ImmediateMesh
	m.clear_surfaces()
	if not visible: return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 8:
		var q: Vector3 = ribp[i]
		var wd := 0.085 * (1.0 - i / 11.0)
		var c := ribc.darkened(0.25 * (i % 2) * 0.5)
		m.surface_set_color(c)
		m.surface_add_vertex(q + Vector3(0, wd, 0))
		m.surface_set_color(c.darkened(0.25))
		m.surface_add_vertex(q - Vector3(0, wd, 0))
	m.surface_end()

func rx(n: String, a: float, s := 1.0) -> void:
	if p.has(n): p[n].rotation.x = lerp_angle(p[n].rotation.x, a, clampf(s, 0, 1))
func rz(n: String, a: float, s := 1.0) -> void:
	if p.has(n): p[n].rotation.z = lerp_angle(p[n].rotation.z, a, clampf(s, 0, 1))
# s: st vx vy face air flash slow t；英雄另有 hook shield(aim) atk cast swim dead
func anim(dt: float, s: Dictionary) -> void:
	var f: int = s.face
	ang = lerpf(ang, float(f), C.damp(14, dt))
	turn.rotation.y = deg_to_rad(yaw) * ang
	var sp := absf(s.vx)
	var t: float = s.t
	ph += dt * (2.0 + sp * 2.6)
	var e := C.damp(16, dt)
	mat.set_shader_parameter("flash", Color(1, 1, 1, s.flash) if not s.slow else Color(0.4, 0.7, 1.0, maxf(0.35, s.flash)))
	if s.st != last_st:
		last_st = s.st
		stt = 0.0
	stt += dt
	if k.begins_with("h"): _anim_hero(dt, s, sp, t, e)
	else: _anim_foe(dt, s, sp, t, e)
func _anim_hero(dt: float, s: Dictionary, sp: float, t: float, e: float) -> void:
	var run := clampf(sp / 5.0, 0, 1)
	var sw := sin(ph) * run
	var air: bool = s.air
	var body: Node3D = p.body
	sq = lerpf(sq, clampf(s.vy * 0.012, -0.12, 0.12) if air else 0.0, e)
	body.scale = Vector3(1 - sq, 1 + sq, 1 - sq)
	body.position.y = absf(sin(ph)) * 0.05 * run + sin(t * 2.4) * 0.012
	body.rotation.x = lerpf(body.rotation.x, 0.16 * run if not s.get("swim", false) else 0.9, e)
	p.head.rotation.x = lerpf(p.head.rotation.x, clampf(-s.vy * 0.03, -0.3, 0.3) - body.rotation.x * 0.5, e)
	if air:
		rx("leg1", -0.5 if s.vy > 0 else 0.35, e)
		rx("leg-1", 0.5 if s.vy > 0 else -0.25, e)
	else:
		rx("leg1", sw * 0.95, 0.6)
		rx("leg-1", -sw * 0.95, 0.6)
	var ra := -sw * 0.7 if not air else -0.9
	var la := sw * 0.7 if not air else -0.9
	var raz := 0.1
	var laz := -0.1
	if s.get("hook", false):
		ra = -PI + 0.25
		la = -2.4
	if s.get("cast", 0.0) > 0: ra = -1.9 + sin(t * 7) * 0.25
	if k == "h1" and s.get("draw", 0.0) > 0:
		var up: Vector2 = s.aim
		la = -PI / 2 - atan2(up.y, absf(up.x))
		ra = la + 0.3
	var atk: float = s.get("atk", 0.0) # 1 -> 0
	if atk > 0:
		var c: int = s.get("combo", 0)
		var q := 1.0 - atk
		if c == 1: ra = lerpf(0.6, -2.3, smoothstep(0, 0.45, q))
		else: ra = lerpf(-2.9, 0.4, smoothstep(0, 0.4, q))
		raz = 0.4 if c == 2 else 0.1
		body.rotation.x += 0.2 * sin(q * PI)
		rx("arm1", ra, 1.0)
	else: rx("arm1", ra, e)
	rx("arm-1", la, e)
	rz("arm1", raz, e)
	rz("arm-1", laz, e)
	if p.has("wp") and k == "h2": p.wp.rotation.x = 1.35 if atk <= 0 else 1.1
	if p.has("wp") and k == "h0": p.wp.rotation.x = 0.5 if s.get("cast", 0.0) <= 0 else 1.2
	if p.has("tail"): p.tail.rotation.x = lerpf(p.tail.rotation.x, -0.3 - run * 0.8 + clampf(s.vy * 0.06, -0.8, 1.2), e)
	if p.has("sh"):
		var sh: Node3D = p.sh
		if s.get("shield", false):
			var a: Vector2 = s.aim
			var el := atan2(a.y, absf(a.x))
			sh.position = sh.position.lerp(Vector3(-0.02, 0.78 + sin(el) * 0.55, 0.12 + cos(el) * 0.46), e)
			sh.rotation.x = lerp_angle(sh.rotation.x, -el, e)
			sh.scale = sh.scale.lerp(Vector3.ONE * 1.25, e)
		else:
			sh.position = sh.position.lerp(Vector3(-0.36, 0.6 + 0.04 * sin(ph), -0.05), e)
			sh.rotation = Vector3(lerpf(sh.rotation.x, 0.1, e), -0.9, 0)
			sh.scale = sh.scale.lerp(Vector3.ONE * 0.85, e)
	if rib: _rib(dt)
func _anim_foe(dt: float, s: Dictionary, sp: float, t: float, e: float) -> void:
	var st: int = s.st
	var fly := k in ["moth", "mage", "kite"]
	var body: Node3D = p.body
	var y0 := 0.0
	match k:
		"moth": y0 = 0.4
		"nian": y0 = 1.0
		"kite": y0 = 0.9
	var walk := clampf(sp / 2.0, 0, 1)
	body.position.y = y0 + (absf(sin(ph)) * 0.06 * walk if not fly else sin(t * 3) * 0.12)
	var ra := sin(ph) * 0.5 * walk
	var bx := 0.1 * walk
	match st:
		2:
			ra = -2.7
			bx = -0.22 - 0.03 * sin(t * 40)
		3:
			ra = 0.5
			bx = 0.4
		4: bx = -0.4
		5: bx = 0.35 + 0.1 * sin(t * 5)
	body.rotation.x = lerpf(body.rotation.x, bx, e)
	if k == "moth" :
		rz("arm1", sin(t * 26) * 0.8)
		rz("arm-1", -sin(t * 26) * 0.8)
	elif k == "kite":
		for i in 4: p["t%d" % i].rotation.z = sin(t * 4 - i * 0.8) * 0.35
		turn.rotation.z = sin(t * 1.3) * 0.12
		if st == 5: turn.rotation.x = lerpf(turn.rotation.x, -0.9, e)
		else: turn.rotation.x = lerpf(turn.rotation.x, 0.0, e)
	elif k == "nian":
		rx("leg1", sin(ph * 1.2) * 0.8 * walk)
		rx("leg-1", -sin(ph * 1.2) * 0.8 * walk)
		rx("arm1", -sin(ph * 1.2) * 0.8 * walk)
		rx("arm-1", sin(ph * 1.2) * 0.8 * walk)
		rx("tail", sin(t * 5) * 0.3)
		rz("tail", sin(t * 3) * 0.5)
	else:
		rx("arm1", ra, e if st != 3 else 0.6)
		rx("arm-1", (-ra * 0.6) if st != 2 and st != 3 or k in ["grunt", "shield", "archer", "mage"] else ra, e)
		rx("leg1", sin(ph) * 0.7 * walk, e)
		rx("leg-1", -sin(ph) * 0.7 * walk, e)
	if p.has("jaw"): p.jaw.rotation.x = lerpf(p.jaw.rotation.x, 0.55 if st in [2, 3] else 0.08 + 0.05 * sin(t * 3), e)
	if p.has("head"):
		p.head.rotation.x = lerpf(p.head.rotation.x, 0.3 if st == 5 else 0.0, e)
		p.head.rotation.z = sin(t * 2.0) * 0.05 if st != 5 else sin(t * 6) * 0.25
	if k == "bomber" and st == 2:
		var q := 1.0 + 0.18 * absf(sin(stt * 16))
		scale = Vector3.ONE * q
		mat.set_shader_parameter("flash", Color(1, 0.4, 0.2, absf(sin(stt * 16)) * 0.7))
	elif k == "bomber": scale = Vector3.ONE
	if k == "jiao":
		body.rotation.z = sin(t * 1.6) * 0.1
		if st == 3: body.rotation.x = lerpf(body.rotation.x, 0.75, e)
