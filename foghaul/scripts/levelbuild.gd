class_name LevelBuild
extends Node3D
## 由 LevelGen 数据构建网格(烘焙顶点光)、碰撞与寻路
const L_WORLD := 1
const L_LOOT := 2
const L_PLAYER := 4
const L_MON := 8
const L_DOOR := 16
const L_RAFT := 32
const SURF := "shader_type spatial;
uniform sampler2D tex:source_color,filter_linear_mipmap_anisotropic,repeat_enable; uniform vec4 tint:source_color; uniform float rough=0.9;
void fragment(){ vec3 a=texture(tex,UV).rgb*tint.rgb*1.5; ALBEDO=a; ROUGHNESS=rough; SPECULAR=0.2; EMISSION=a*COLOR.rgb; }"
const PROP := "shader_type spatial; varying vec3 lt;
void vertex(){ lt=vec3(UV,UV2.x); }
void fragment(){ vec3 a=pow(COLOR.rgb,vec3(2.2)); ALBEDO=a; ROUGHNESS=0.8; SPECULAR=0.3; EMISSION=a*lt+a*(1.0-COLOR.a)*4.0; }"
const WATER := "shader_type spatial; render_mode blend_mix,depth_draw_never,cull_disabled; uniform vec4 tint:source_color;
void fragment(){ vec2 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xz; float w=sin(p.x*3.1+TIME*1.3)*sin(p.y*2.7-TIME)+sin((p.x+p.y)*5.0+TIME*2.0)*0.4; ALBEDO=tint.rgb*(0.35+0.12*w); EMISSION=tint.rgb*(0.03+0.05*smoothstep(0.7,1.3,w)); ROUGHNESS=0.15; SPECULAR=0.7; ALPHA=0.72; }"
static var _sh := {}
var g: LevelGen
var astar := AStarGrid2D.new()
var astar_rat := AStarGrid2D.new()
var cell_nodes := []
var door_nodes := []
var lampcol: Color
var amb: Color
var th: Dictionary
var _fc := {}

static func shader(code: String) -> Shader:
	if not _sh.has(code):
		var s := Shader.new()
		s.code = code
		_sh[code] = s
	return _sh[code]
static func smat(texn: String, col: Color, rough := .9) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(SURF)
	m.set_shader_parameter("tex", load("res://assets/tex/%s.png" % texn))
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("rough", rough)
	return m

class Surf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var ix := PackedInt32Array()
	func q(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, ca: Color, cb: Color, cd: Color, ce: Color, ua: Vector2, ub: Vector2, ud: Vector2, ue: Vector2) -> void:
		var i := v.size()
		v.append_array([a, b, d, e])
		n.append_array([nn, nn, nn, nn])
		c.append_array([ca, cb, cd, ce])
		u.append_array([ua, ub, ud, ue])
		if (b - a).cross(e - a).dot(nn) > 0:
			ix.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
		else:
			ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	func add(am: ArrayMesh, m: Material) -> void:
		if v.is_empty():
			return
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[0] = v
		a[1] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_INDEX] = ix
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(am.get_surface_count() - 1, m)

func light(p: Vector3, n: Vector3) -> Color:
	var r := amb
	for l in g.lamps:
		var d: Vector3 = l - p
		var q := d.length_squared()
		if q > 90.0:
			continue
		var dl := sqrt(q)
		var nl := clampf(n.dot(d) / maxf(dl, .01) * .75 + .25, 0, 1)
		if nl <= 0 or not g.los(l, p + n * .1):
			continue
		var f := 1.0 - q / 90.0
		r += lampcol * (nl * f * f * 2.1 / (1.0 + q * .16))
	return r
func flight(x: int, z: int, h: float) -> Color:  # 地面角点(缓存)
	var k := Vector3i(x, z, int(h * 20))
	if _fc.has(k):
		return _fc[k]
	var s := 0
	for a in [-1, 0]:
		for b in [-1, 0]:
			if g.blocked(g.at(x + a, z + b)):
				s += 1
	var c: Color = light(Vector3(x, h + .05, z), Vector3.UP) * [1.0, .72, .55, .42, .4][s]
	_fc[k] = c
	return c

func build(gen: LevelGen, dark := false) -> void:
	g = gen
	th = g.theme
	var fog := Color(th.fog)
	lampcol = Color(th.lamp).lerp(Color("fff0d8"), .3)
	amb = fog * (.55 if not dark else .3) + Color(.012, .014, .02)
	var mats := [smat(th.floor[0], Color(th.floor[1]), .35 if th.get("slip", false) else .85), smat(th.wall[0], Color(th.wall[1])), smat(th.ceil[0], Color(th.ceil[1]))]
	var pm := ShaderMaterial.new()
	pm.shader = shader(PROP)
	var wm := ShaderMaterial.new()
	wm.shader = shader(WATER)
	wm.set_shader_parameter("tint", Color(th.acc).lerp(Color("2a7a80"), .7))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.albedo_texture = load("res://assets/tex/glow.png")
	glow.albedo_color = lampcol * .55
	glow.disable_fog = true
	glow.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	glow.distance_fade_min_distance = 24.0
	glow.distance_fade_max_distance = 12.0
	var qm := QuadMesh.new()
	qm.size = Vector2(2.2, 2.2)
	qm.material = glow
	for i in g.cells.size():
		_cell(i, mats, pm, wm, qm)
		if i % 3 == 2 and is_inside_tree():
			await get_tree().process_frame
	var body := StaticBody3D.new()
	body.collision_layer = L_WORLD
	body.collision_mask = 0
	_collide(body)
	add_child(body)
	_doors(pm)
	_nav()
	_fc.clear()

func _cell(ci: int, mats: Array, pm: Material, wm: Material, qm: Mesh) -> void:
	var c: Dictionary = g.cells[ci]
	var x0: int = c.x * 13
	var z0: int = c.z * 13
	var fl := Surf.new()
	var wa := Surf.new()
	var ce := Surf.new()
	var wt := Surf.new()
	var pb := MK.Buf.new()
	var pl := PackedColorArray()
	var N4 := LevelGen.DIRS
	for z in range(z0, z0 + 14):
		for x in range(x0, x0 + 14):
			# 每个格子只归属一个房间：左/上墙线归自己；右/下边界墙线仅在无邻居时
			if x == x0 + 13 and (g.cell_at.has(Vector2i(c.x + 1, c.z)) or (z == z0 and g.cell_at.has(Vector2i(c.x + 1, c.z - 1)))):
				continue
			if z == z0 + 13 and (g.cell_at.has(Vector2i(c.x, c.z + 1)) or (x == x0 and g.cell_at.has(Vector2i(c.x - 1, c.z + 1)))):
				continue
			var v := g.at(x, z)
			if v == 35:
				continue
			var i := g.idx(x, z)
			var h00 := g.hc[i * 4]
			var h10 := g.hc[i * 4 + 1]
			var h01 := g.hc[i * 4 + 2]
			var h11 := g.hc[i * 4 + 3]
			var cy := g.ch[i]
			var a := Vector3(x, h00, z)
			var b := Vector3(x + 1, h10, z)
			var d := Vector3(x + 1, h11, z + 1)
			var e := Vector3(x, h01, z + 1)
			var nn := (e - a).cross(b - a).normalized()
			fl.q(a, b, d, e, nn, flight(x, z, h00), flight(x + 1, z, h10), flight(x + 1, z + 1, h11), flight(x, z + 1, h01), Vector2(x, z) * .5, Vector2(x + 1, z) * .5, Vector2(x + 1, z + 1) * .5, Vector2(x, z + 1) * .5)
			var cl := light(Vector3(x + .5, cy - .1, z + .5), Vector3.DOWN)
			ce.q(Vector3(x, cy, z), Vector3(x + 1, cy, z), Vector3(x + 1, cy, z + 1), Vector3(x, cy, z + 1), Vector3.DOWN, cl, cl, cl, cl, Vector2(x, z) * .5, Vector2(x + 1, z) * .5, Vector2(x + 1, z + 1) * .5, Vector2(x, z + 1) * .5)
			if v == 126:
				var wy := .16
				wt.q(Vector3(x, wy, z), Vector3(x + 1, wy, z), Vector3(x + 1, wy, z + 1), Vector3(x, wy, z + 1), Vector3.UP, amb, amb, amb, amb, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			for di in 4:
				var o: Vector2i = N4[di]
				var nv := g.at(x + o.x, z + o.y)
				var pn := Vector3(-o.x, 0, -o.y)
				var p0: Vector3
				var p1: Vector3
				var ha: float
				var hb: float
				match di:
					0:
						p0 = Vector3(x, 0, z)
						p1 = Vector3(x + 1, 0, z)
						ha = h00
						hb = h10
					1:
						p0 = Vector3(x + 1, 0, z)
						p1 = Vector3(x + 1, 0, z + 1)
						ha = h10
						hb = h11
					2:
						p0 = Vector3(x + 1, 0, z + 1)
						p1 = Vector3(x, 0, z + 1)
						ha = h11
						hb = h01
					_:
						p0 = Vector3(x, 0, z + 1)
						p1 = Vector3(x, 0, z)
						ha = h01
						hb = h00
				if nv == 35:
					_wall(wa, p0, p1, minf(ha, hb), cy, pn)
				else:
					var j := g.idx(x + o.x, z + o.y)
					if g.ch[j] < cy - .01:
						_wall(wa, p0, p1, g.ch[j], cy, pn)
					var na := g.height_at(p0.x + o.x * .01 + (p1.x - p0.x) * .01, p0.z + o.y * .01 + (p1.z - p0.z) * .01)
					var nb := g.height_at(p1.x + o.x * .01 - (p1.x - p0.x) * .01, p1.z + o.y * .01 - (p1.z - p0.z) * .01)
					if na > ha + .05 or nb > hb + .05:
						_side(wa, p0, p1, ha, hb, maxf(na, ha), maxf(nb, hb), pn)
			_prop(v, x, z, cy, pb, pl)
	# 灯
	for l in g.lamps:
		if g.cell_index(l) != ci:
			continue
		var cy2: float = g.ch[g.idx(int(l.x), int(l.z))]
		var s0 := pb.v.size()
		pb.cyl(l + Vector3(0, .05, 0), .17, .17, .3, Color(lampcol, .35))
		pb.cyl(l + Vector3(0, .24, 0), .12, .08, .07, Color(th.wood))
		pb.cyl(l + Vector3(0, -.14, 0), .08, .12, .07, Color(th.wood))
		pb.cyl(Vector3(l.x, (cy2 + l.y + .25) / 2, l.z), .012, .012, cy2 - l.y - .25, Color("202020"))
		_pl(pb, pl, s0, lampcol * .4)
		var q := MeshInstance3D.new()
		q.mesh = qm
		q.position = l
		q.cast_shadow = 0
		add_child(q)
	if c.type == "scale":
		_scale_props(g.center(ci), pb, pl)
	if c.type == "ferry":
		_ferry_props(g.center(ci), pb, pl)
	var am := ArrayMesh.new()
	fl.add(am, mats[0])
	wa.add(am, mats[1])
	ce.add(am, mats[2])
	wt.add(am, wm)
	if pb.v.size():
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		var u1 := PackedVector2Array()
		var u2 := PackedVector2Array()
		u1.resize(pl.size())
		u2.resize(pl.size())
		for k in pl.size():
			u1[k] = Vector2(pl[k].r, pl[k].g)
			u2[k] = Vector2(pl[k].b, 0)
		ar[0] = pb.v
		ar[1] = pb.n
		ar[Mesh.ARRAY_COLOR] = pb.c
		ar[Mesh.ARRAY_TEX_UV] = u1
		ar[Mesh.ARRAY_TEX_UV2] = u2
		ar[Mesh.ARRAY_INDEX] = pb.ix
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		am.surface_set_material(am.get_surface_count() - 1, pm)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)
	cell_nodes.append({n=mi, c=g.center(ci)})

func _wall(s: Surf, p0: Vector3, p1: Vector3, lo: float, hi: float, n: Vector3) -> void:
	var y := lo
	if lo < -1.0:
		_side(s, p0, p1, lo, lo, 0, 0, n)
		y = 0.0
	var k := maxi(1, int(round((hi - y) / 1.2)))
	var st := (hi - y) / k
	var u0 := (p0.x + p0.z) * .5
	var u1 := (p1.x + p1.z) * .5
	for i in k:
		var a := y + st * i
		var b := a + st
		var lo_ao := .6 if i == 0 and lo > -1 else 1.0
		var A := Vector3(p0.x, a, p0.z)
		var B := Vector3(p1.x, a, p1.z)
		var C := Vector3(p1.x, b, p1.z)
		var D := Vector3(p0.x, b, p0.z)
		var m := (p0 + p1) * .5
		s.q(A, B, C, D, n, light(A.lerp(Vector3(m.x, a, m.z), .1), n) * lo_ao, light(B.lerp(Vector3(m.x, a, m.z), .1), n) * lo_ao, light(C.lerp(Vector3(m.x, b, m.z), .1), n), light(D.lerp(Vector3(m.x, b, m.z), .1), n), Vector2(u0, -a * .5), Vector2(u1, -a * .5), Vector2(u1, -b * .5), Vector2(u0, -b * .5))
func _side(s: Surf, p0: Vector3, p1: Vector3, a0: float, a1: float, b0: float, b1: float, n: Vector3) -> void:
	var A := Vector3(p0.x, a0, p0.z)
	var B := Vector3(p1.x, a1, p1.z)
	var C := Vector3(p1.x, b1, p1.z)
	var D := Vector3(p0.x, b0, p0.z)
	var u0 := (p0.x + p0.z) * .5
	var u1 := (p1.x + p1.z) * .5
	var top := light((C + D) * .5 + n * .1, n)
	var bot := top * (.05 if a0 < -1 else .6)
	s.q(A, B, C, D, n, bot, bot, top, top, Vector2(u0, -a0 * .5), Vector2(u1, -a1 * .5), Vector2(u1, -b1 * .5), Vector2(u0, -b0 * .5))
func _pl(pb: MK.Buf, pl: PackedColorArray, from: int, l: Color) -> void:
	for k in range(from, pb.v.size()):
		pl.append(l * (.85 + .3 * pb.n[k].y + .1 * pb.n[k].x))
func _prop(v: int, x: int, z: int, cy: float, pb: MK.Buf, pl: PackedColorArray) -> void:
	var p := Vector3(x + .5, 0, z + .5)
	var w := Color(th.wood)
	var ac := Color(th.acc)
	var s0 := pb.v.size()
	var hs := (x * 73856093) ^ (z * 19349663)
	var rot := Vector3(0, (hs % 40) - 20, 0)
	match char(v):
		"T":
			pb.box(p + Vector3(0, .8, 0), Vector3(1, .08, 1), w)
			for a in [-1, 1]:
				for b in [-1, 1]:
					if g.at(x + a, z) != 84 and g.at(x, z + b) != 84:
						pb.box(p + Vector3(a * .42, .38, b * .42), Vector3(.09, .76, .09), w * .7)
		"S":
			pb.box(p + Vector3(0, .45, 0), Vector3(.96, .9, .9), w)
			pb.box(p + Vector3(0, .95, 0), Vector3(1, .08, .96), w * 1.2)
			pb.box(p + Vector3(0, 2.0, 0), Vector3(1, .3, .96), w)
			for a in [-1, 1]:
				for b in [-1, 1]:
					pb.box(p + Vector3(a * .45, 1.4, b * .43), Vector3(.08, 1.0, .08), w * .75)
			pb.box(p + Vector3(0, .5, .46), Vector3(.7, .5, .02), w * 1.35)
			pb.box(p + Vector3(0, .5, -.46), Vector3(.7, .5, .02), w * 1.35)
			pb.box(p + Vector3(.2 * (hs % 3 - 1), 2.24, 0), Vector3(.4, .2, .5), ac * .7)
		"C":
			pb.box(p + Vector3(0, .48, 0), Vector3(.94, .96, .94), w * 1.25, Vector3(0, rot.y * .2, 0))
			pb.box(p + Vector3(0, .85, 0), Vector3(.99, .1, .99), w * .8, Vector3(0, rot.y * .2, 0))
			pb.box(p + Vector3(0, .1, 0), Vector3(.99, .1, .99), w * .8, Vector3(0, rot.y * .2, 0))
		"B":
			pb.rings(p, [[0, 0], [.32, 0], [.42, .45], [.34, .95], [0, .95]], w * 1.2, Basis.IDENTITY, 10)
			pb.tor(p + Vector3(0, .25, 0), .39, .025, Color("404448"))
			pb.tor(p + Vector3(0, .7, 0), .39, .025, Color("404448"))
		"P":
			pb.cyl(p + Vector3(0, cy / 2, 0), .3, .28, cy, w * 1.1, Vector3.ZERO, 10)
			pb.cyl(p + Vector3(0, .15, 0), .42, .36, .3, Color("70747a"))
			pb.cyl(p + Vector3(0, cy - .2, 0), .3, .46, .4, ac * .8)
		"|":
			pb.box(p + Vector3(0, 1.1, 0), Vector3(.98, 2.2, .98), w * .55)
			pb.box(p + Vector3(0, 1.2, 0), Vector3(1.0, 1.5, .8), ac * .55)
			pb.box(p + Vector3(0, 1.2, 0), Vector3(.8, 1.5, 1.0), ac * .55)
		"D":
			_decor(p, hs, pb)
	if pb.v.size() > s0:
		_pl(pb, pl, s0, _plight(x, z) * 1.35 + Color(.05, .05, .05))
func _plight(x: int, z: int) -> Color: # 实心摆件自身所在格会挡光，取四邻最亮处
	var best := light(Vector3(x + .5, 1.2, z + .5), Vector3.UP)
	for d in LevelGen.DIRS:
		if not g.blocked(g.at(x + d.x, z + d.y)):
			var c := light(Vector3(x + .5 + d.x, 1.2, z + .5 + d.y), Vector3.UP)
			if c.get_luminance() > best.get_luminance():
				best = c
	return best
func _decor(p: Vector3, hs: int, pb: MK.Buf) -> void:
	var w := Color(th.wood)
	var ac := Color(th.acc)
	var st := Color("7a7e84")
	match th.id:
		"kiln":
			pb.box(p + Vector3(0, .8, 0), Vector3(1, 1.6, 1), Color("7a3e28"))
			pb.box(p + Vector3(0, .5, 0), Vector3(1.02, .4, .5), Color("ff601020"))
			pb.box(p + Vector3(0, .5, 0), Vector3(.5, .4, 1.02), Color("ff601020"))
			pb.cyl(p + Vector3(0, 2.3, 0), .3, .22, 1.5, Color("5a3022"))
		"clock":
			pb.box(p + Vector3(0, .5, 0), Vector3(.9, 1, .9), Color("4a4438"))
			pb.cyl(p + Vector3(0, 1.6, 0), .44, .44, .16, ac, Vector3(90, hs % 180, 0), 8)
			pb.cyl(p + Vector3(0, 1.6, 0), .12, .12, .5, st, Vector3(90, hs % 180, 0))
			pb.box(p + Vector3(0, 1.3, 0), Vector3(.14, 1.2, .14), st)
		"aqua":
			pb.box(p + Vector3(0, .25, 0), Vector3(1, .5, 1), Color("203040"))
			pb.box(p + Vector3(0, 1.3, 0), Vector3(.92, 1.6, .92), Color("2a80b080"))
			pb.box(p + Vector3(0, 2.15, 0), Vector3(1, .12, 1), Color("203040"))
			pb.sph(p + Vector3(.47, 1.2, .1), Vector3(.03, .1, .16), ac)
		"temple":
			pb.box(p + Vector3(0, .3, 0), Vector3(.9, .6, .9), st)
			pb.cyl(p + Vector3(0, 1.2, 0), .34, .2, 1.2, st * 1.1)
			pb.sph(p + Vector3(0, 2, 0), Vector3(.2, .24, .2), st * 1.2)
		"herb":
			pb.box(p + Vector3(0, .95, 0), Vector3(.98, 1.9, .98), w)
		"library":
			pb.box(p + Vector3(0, .9, 0), Vector3(.98, 1.8, .98), w)
			pb.sph(p + Vector3(0, 2.1, 0), Vector3(.3, .3, .3), ac)
		_:
			pb.box(p + Vector3(0, .3, 0), Vector3(.86, .6, .86), st * .8)
			pb.rings(p + Vector3(0, .6, 0), [[.0, 0], [.2, 0], [.36, .4], [.26, .9], [.12, 1.2], [.18, 1.35], [0, 1.3]], ac * .8, Basis.IDENTITY, 10)
	if th.id == "herb":
		for k in 4:
			pb.box(p + Vector3(0, .35 + k * .42, 0), Vector3(1.01, .04, 1.01), ac)
func _scale_props(c: Vector3, pb: MK.Buf, pl: PackedColorArray) -> void:
	var s0 := pb.v.size()
	var g_ := Color("c89a48")
	pb.rings(c, [[2.45, 0], [2.4, .07], [2.2, .09], [0, .06]], g_, Basis.IDENTITY, 24)
	pb.tor(c + Vector3(0, .08, 0), 1.7, .03, Color("60401a"))
	for a in 4:
		var q := c + Vector3(cos(a * PI / 2 + PI / 4), 0, sin(a * PI / 2 + PI / 4)) * 2.9
		pb.cyl(q + Vector3(0, 1.9, 0), .09, .07, 3.8, g_ * .8)
	pb.tor(c + Vector3(0, 3.8, 0), 2.9, .07, g_ * .8)
	_pl(pb, pl, s0, light(c + Vector3(0, .5, 0), Vector3.UP))
func _ferry_props(c: Vector3, pb: MK.Buf, pl: PackedColorArray) -> void:
	var s0 := pb.v.size()
	var w := Color("7a5230")
	for k in 9:
		pb.box(c + Vector3(-2.4 + k * .6, .03, 0), Vector3(.56, .06, 7.4), w * (.9 + .1 * (k % 2)))
	for sx in [-1, 1]:
		for k in 7:
			pb.cyl(c + Vector3(sx * 2.85, .35, -3.6 + k * 1.2), .06, .06, .7, w * .7)
	pb.box(c + Vector3(-2.85, .72, 0), Vector3(.1, .08, 7.4), w * .8)
	pb.box(c + Vector3(2.85, .72, 0), Vector3(.1, .08, 7.4), w * .8)
	pb.cyl(c + Vector3(0, 1.6, -3.4), .1, .08, 3.2, w * .6)
	pb.sph(c + Vector3(0, 2.6, -3.4), Vector3(.26, .32, .26), Color("ff9a3c10"))
	_pl(pb, pl, s0, light(c + Vector3(0, .5, 0), Vector3.UP) + Color(.1, .08, .05))

func _box(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var s := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = b - a
	s.shape = bs
	s.position = (a + b) * .5
	body.add_child(s)
func _collide(body: StaticBody3D) -> void:
	# 整图贪心合并。所有形状放在同一个静态体里，物理引擎才能消除拼缝处的"隐形门槛"
	var W := g.W
	var H := g.H
	var cat := PackedByteArray()
	cat.resize(W * H)
	for z in H:
		for x in W:
			var v := g.at(x, z)
			var k := 0
			if v == 35:
				k = 1
			elif v == 88:
				k = 2
			elif g._ish(v):
				k = 3
			elif LevelGen.RAMP.has(v):
				k = 4
			cat[z * W + x] = k
			match char(v):
				"T":
					_box(body, Vector3(x, .72, z), Vector3(x + 1, .84, z + 1))
				"S":
					_box(body, Vector3(x, 0, z), Vector3(x + 1, .99, z + 1))
					_box(body, Vector3(x, 1.85, z), Vector3(x + 1, 2.3, z + 1))
				"C", "B":
					_box(body, Vector3(x + .03, 0, z + .03), Vector3(x + .97, .96, z + .97))
				"P":
					_box(body, Vector3(x + .2, 0, z + .2), Vector3(x + .8, 6, z + .8))
				"|", "D":
					_box(body, Vector3(x, 0, z), Vector3(x + 1, 2.3, z + 1))
			if k == 4:
				var i := (z * W + x) * 4
				var cs := CollisionShape3D.new()
				var cp := ConvexPolygonShape3D.new()
				cp.points = PackedVector3Array([Vector3(x, -1, z), Vector3(x + 1, -1, z), Vector3(x, -1, z + 1), Vector3(x + 1, -1, z + 1), Vector3(x, g.hc[i], z), Vector3(x + 1, g.hc[i + 1], z), Vector3(x, g.hc[i + 2], z + 1), Vector3(x + 1, g.hc[i + 3], z + 1)])
				cs.shape = cp
				body.add_child(cs)
	# 地面：除深坑外都铺满(墙和高台下面也铺)，拼缝最少
	_merge(body, cat, [0, 1, 3, 4], -9.0, 0.0)
	_merge(body, cat, [1], -9.0, 6.0)
	_merge(body, cat, [3], -1.0, LevelGen.HP)
	for c in g.cells:
		_box(body, Vector3(c.x * 13, c.ceil, c.z * 13), Vector3(c.x * 13 + 14, c.ceil + 1, c.z * 13 + 14))
func _merge(body: StaticBody3D, cat: PackedByteArray, ks: Array, y0: float, y1: float) -> void:
	var W := g.W
	var H := g.H
	var free := PackedByteArray()
	free.resize(W * H)
	for i in cat.size():
		free[i] = 1 if cat[i] in ks else 0
	for z in H:
		for x in W:
			if free[z * W + x] == 0:
				continue
			var w := 1
			while x + w < W and free[z * W + x + w]:
				w += 1
			var h := 1
			var ok := true
			while ok and z + h < H:
				for a in w:
					if free[(z + h) * W + x + a] == 0:
						ok = false
						break
				if ok:
					h += 1
			for b in h:
				for a in w:
					free[(z + b) * W + x + a] = 0
			_box(body, Vector3(x, y0, z), Vector3(x + w, y1, z + h))
func _doors(pm: Material) -> void:
	for i in g.doors.size():
		var d: Dictionary = g.doors[i]
		var b := AnimatableBody3D.new()
		b.collision_layer = L_DOOR
		b.collision_mask = 0
		b.sync_to_physics = false
		var hinge := Vector3(0, 0, -1) if d.ax == 1 else Vector3(-1, 0, 0)
		b.position = d.p + hinge
		b.rotation.y = 0.0 if d.ax == 1 else PI / 2
		var pb := MK.Buf.new()
		var w := Color(th.wood)
		pb.box(Vector3(0, 1.18, 1), Vector3(.1, 2.36, 1.98), w * 1.15)
		pb.box(Vector3(0, 1.75, 1), Vector3(.13, .7, 1.6), w * .75)
		pb.box(Vector3(0, .7, 1), Vector3(.13, .9, 1.6), w * .75)
		pb.sph(Vector3(.09, 1.1, 1.8), Vector3(.05, .05, .05), Color("d0a040"))
		pb.sph(Vector3(-.09, 1.1, 1.8), Vector3(.05, .05, .05), Color("d0a040"))
		var pl := PackedColorArray()
		_pl(pb, pl, 0, (light(d.p + Vector3(.6 if d.ax == 1 else 0.0, 1.2, 0.0 if d.ax == 1 else .6), Vector3.UP) + light(d.p + Vector3(-.6 if d.ax == 1 else 0.0, 1.2, 0.0 if d.ax == 1 else -.6), Vector3.UP)) * .5)
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		var u1 := PackedVector2Array()
		var u2 := PackedVector2Array()
		for q in pl:
			u1.append(Vector2(q.r, q.g))
			u2.append(Vector2(q.b, 0))
		ar[0] = pb.v
		ar[1] = pb.n
		ar[Mesh.ARRAY_COLOR] = pb.c
		ar[Mesh.ARRAY_TEX_UV] = u1
		ar[Mesh.ARRAY_TEX_UV2] = u2
		ar[Mesh.ARRAY_INDEX] = pb.ix
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		am.surface_set_material(0, pm)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(.12, 2.36, 1.96)
		cs.shape = bs
		cs.position = Vector3(0, 1.18, 1)
		b.add_child(cs)
		b.set_meta("door", i)
		add_child(b)
		door_nodes.append({n=b, base=b.rotation.y, open=false, p=d.p, ax=d.ax})
func set_door(i: int, ang: float, instant := false) -> void:
	var d: Dictionary = door_nodes[i]
	d.open = ang != 0.0
	d.ang = ang
	d.n.collision_layer = 0 if d.open else L_DOOR
	if instant:
		d.n.rotation.y = d.base + ang
		return
	var tw := create_tween()
	tw.tween_property(d.n, "rotation:y", d.base + ang, .45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
func _nav() -> void:
	for a in [astar, astar_rat]:
		a.region = Rect2i(0, 0, g.W, g.H)
		a.cell_size = Vector2.ONE
		a.offset = Vector2(.5, .5)
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.update()
	for z in g.H:
		for x in g.W:
			var v := g.at(x, z)
			var p := Vector2i(x, z)
			if not g.walkable(v):
				astar.set_point_solid(p)
				if v != 84:
					astar_rat.set_point_solid(p)
			else:
				var n := 0
				for d in LevelGen.DIRS:
					if not g.walkable(g.at(x + d.x, z + d.y)):
						n += 1
				astar.set_point_weight_scale(p, 1.0 + n * .8 + (.8 if v == 126 else 0.0))
func path(a: Vector3, b: Vector3, rat := false) -> PackedVector2Array:
	var s := astar_rat if rat else astar
	var p := near_open(a, rat)
	var q := near_open(b, rat)
	return s.get_point_path(p, q)
func near_open(p: Vector3, rat := false) -> Vector2i:
	var s := astar_rat if rat else astar
	var c := Vector2i(clampi(int(p.x), 0, g.W - 1), clampi(int(p.z), 0, g.H - 1))
	if not s.is_point_solid(c):
		return c
	for r in range(1, 6):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q := c + Vector2i(dx, dz)
				if maxi(absi(dx), absi(dz)) == r and s.is_in_boundsv(q) and not s.is_point_solid(q):
					return q
	return c
func cull(cam: Vector3, far: float) -> void:
	for e in cell_nodes:
		var d: Vector3 = e.c - cam
		e.n.visible = maxf(absf(d.x), absf(d.z)) < far + 7.0
