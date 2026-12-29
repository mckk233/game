extends Node3D
# 沉灯号：内舱（图层1）+ 外壳（建模时用图层2，_hull 末尾统一换成 16）
const K := preload("res://src/kit.gd")
const Sim := preload("res://src/sim.gd")
const TURRET := Vector3(0, 4.6, -3.5)
const BELLY := Vector3(0, -1.35, -3.5)
var body := StaticBody3D.new()
var door_mesh := []
var door_col := []
var water := []
var lamps := []
var leak_fx := []
var fire_fx := []
var cones := [] # 光柱、灯泡、桅灯：跟船灯一起开关
var ink := 0.0 # 被喷墨后船外灯变暗
var arc := 0.0 # 放电线圈的闪光
var arcs := []
var arc_l: OmniLight3D
var heads := []
var gun := Node3D.new()
var gun2 := Node3D.new()
var beams := []
var hazes := [] # 只给坐在炮台里的自己看
var prop := Node3D.new()
var rod: MeshInstance3D
var bulbs := []
var labels := []
# 交互点：n 名称 d 功能 b 按钮 ic 图标 p 位置 k 动作 a 参数
var spots := [
	{"n": "驾驶台", "d": "开船、声呐、停靠站点", "b": "驾驶", "ic": "wheel", "p": Vector3(0, 1.15, -9.8), "k": "seat", "a": 0},
	{"n": "声呐台", "d": "主动/被动声呐、航线图", "b": "打开", "ic": "map", "p": Vector3(-2.1, 1.1, -8.4), "k": "win", "a": "map"},
	{"n": "上灯炮", "d": "打船顶和四周的怪物", "b": "上炮台", "ic": "gun", "p": Vector3(-0.75, 1.0, -4.3), "k": "seat", "a": 1},
	{"n": "下灯炮", "d": "打船底下方的怪物", "b": "下炮台", "ic": "gun", "p": Vector3(1.35, 0.9, -2.3), "k": "seat", "a": 2},
	{"n": "装弹口", "d": "用掉 1 个弹药箱，炮弹 +500", "b": "装弹", "ic": "ammo", "p": Vector3(2.2, 1.0, -4.6), "k": "load", "a": 0},
	{"n": "工作台", "d": "用材料制作装备和补给", "b": "制作", "ic": "bench", "p": Vector3(-2.0, 1.2, 0.4), "k": "win", "a": "craft"},
	{"n": "右舷舱口", "d": "出舱潜水；停靠时通往站点大厅", "b": "出舱", "ic": "hatch", "p": Vector3(2.4, 1.1, 1.5), "k": "hatch", "a": 0},
	{"n": "医疗柜", "d": "用 1 份生物胶，生命 +50 并解毒", "b": "治疗", "ic": "med", "p": Vector3(2.2, 1.3, 3.0), "k": "heal", "a": 0},
	{"n": "水泵开关", "d": "排水，占用 20 份电力", "b": "切换", "ic": "pump", "p": Vector3(-2.0, 1.3, 2.7), "k": "pump", "a": 0},
	{"n": "货舱柜", "d": "共用仓库，存取物品", "b": "打开", "ic": "cargo", "p": Vector3(-2.0, 1.1, 5.4), "k": "win", "a": "hold"},
	{"n": "反应炉", "d": "调功率、放燃料棒", "b": "调节", "ic": "atom", "p": Vector3(0, 1.2, 6.75), "k": "win", "a": "react"},
	{"n": "舱门", "d": "关上能挡水、挡住舱内怪物", "b": "开关", "ic": "door", "p": Vector3(0, 1.3, -6), "k": "door", "a": 0},
	{"n": "舱门", "d": "关上能挡水、挡住舱内怪物", "b": "开关", "ic": "door", "p": Vector3(0, 1.3, -1), "k": "door", "a": 1},
	{"n": "舱门", "d": "关上能挡水、挡住舱内怪物", "b": "开关", "ic": "door", "p": Vector3(0, 1.3, 4), "k": "door", "a": 2}]
var hall := [
	{"n": "交易台", "d": "买装备和补给，卖材料和货物", "b": "交易", "ic": "shop", "p": Vector3(-5.5, 501.3, -2.6), "k": "win", "a": "shop"},
	{"n": "委托板", "d": "接任务赚灯币和经验", "b": "查看", "ic": "quest", "p": Vector3(-1.9, 501.5, -4.2), "k": "win", "a": "board"},
	{"n": "船坞工程台", "d": "升级、修船、加燃料", "b": "升级", "ic": "gear", "p": Vector3(1.9, 501.3, -4.0), "k": "win", "a": "yard"},
	{"n": "医疗点", "d": "10 灯币，恢复全部生命", "b": "治疗", "ic": "med", "p": Vector3(5.6, 501.3, -2.6), "k": "clinic", "a": 0},
	{"n": "拖航调度", "d": "付费快速前往去过的站点", "b": "拖航", "ic": "tow", "p": Vector3(5.6, 501.3, 1.6), "k": "win", "a": "tow"},
	{"n": "回船舱口", "d": "回到沉灯号", "b": "上船", "ic": "hatch", "p": Vector3(0, 501.2, 5.7), "k": "exit", "a": 0}]
var hall_sign := Label3D.new()
var hall_who := Label3D.new()
var hall_mat: StandardMaterial3D
const MACH := [Vector3(1.6, 0.8, -8.6), Vector3(-1.6, 0.8, -3.5), Vector3(-1.9, 0.8, 2.6), Vector3(0, 0.8, 7.0)]

func wall(s: Vector3, p: Vector3, m: Material, vis := true) -> void:
	if vis: K.box(self, s, p, m)
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	c.shape = b
	c.position = p
	body.add_child(c)

func _ready() -> void:
	add_child(body)
	var cream := K.mat(Color("8f8a78"), 0.75, 0.1)
	var teal := K.mat(Color("2c4f55"), 0.7, 0.2)
	var brass := K.mat(Color("b5803a"), 0.35, 0.8)
	var dark := K.mat(Color("22282e"), 0.8, 0.3)
	var coral := K.mat(Color("c4573f"), 0.6)
	wall(Vector3(5.2, 0.2, 21), Vector3(0, -0.1, -0.5), dark)
	wall(Vector3(5.2, 0.2, 21), Vector3(0, 3.0, -0.5), K.mat(Color("6f8a88"), 0.8))
	for i in 21:
		K.box(self, Vector3(1.5, 0.02, 0.9), Vector3(0, 0.01, -10.5 + i), teal)
	# 侧墙：每舱两个舷窗
	for r in 4:
		var a: float = Sim.ROOM_Z[r]
		var b: float = Sim.ROOM_Z[r + 1]
		var mid := (a + b) / 2
		for sx in [-1.0, 1.0]:
			var x: float = 2.6 * sx
			var hatch: bool = r == 2 and sx > 0
			wall(Vector3(0.2, 3, b - a), Vector3(x, 1.5, mid), cream, false)
			K.box(self, Vector3(0.2, 1.2, b - a), Vector3(x, 0.6, mid), teal)
			K.box(self, Vector3(0.2, 0.8, b - a), Vector3(x, 2.6, mid), cream)
			var wz := [a + 1.4, b - 1.4]
			var edges := [a, wz[0] - 0.5, wz[0] + 0.5, wz[1] - 0.5, wz[1] + 0.5, b]
			for q in [0, 2, 4]:
				K.box(self, Vector3(0.2, 1.0, edges[q + 1] - edges[q]), Vector3(x, 1.7, (edges[q] + edges[q + 1]) / 2), cream)
			for w in wz:
				var tor := TorusMesh.new()
				tor.inner_radius = 0.42
				tor.outer_radius = 0.58
				tor.rings = 20
				tor.ring_segments = 8
				K.add(self, tor, Vector3(x - 0.1 * sx, 1.7, w), brass, Vector3(0, 0, PI / 2))
			if hatch: K.cyl(self, 0.75, 0.75, 0.12, Vector3(2.46, 1.05, 1.5), coral, Vector3(0, 0, PI / 2), 1, 8)
			# 肋骨和管道
			for q in 4:
				K.box(self, Vector3(0.14, 3, 0.14), Vector3(2.46 * sx, 1.5, lerpf(a, b, q / 3.0)), dark)
			K.cyl(self, 0.06, 0.06, b - a, Vector3(2.38 * sx, 2.75, mid), brass, Vector3(PI / 2, 0, 0), 1, 8)
			K.cyl(self, 0.04, 0.04, b - a, Vector3(2.36 * sx, 0.18, mid), coral, Vector3(PI / 2, 0, 0), 1, 8)
		K.cyl(self, 0.22, 0.3, 0.12, Vector3(0, 2.85, mid), brass)
		var bm: StandardMaterial3D = K.mat(Color(1, 0.75, 0.42), 0.5, 0, 2.5).duplicate()
		K.ball(self, 0.16, Vector3(0, 2.76, mid), bm)
		bulbs.append(bm)
		lamps.append(K.omni(self, Vector3(0, 2.4, mid), Color(1.0, 0.76, 0.5), 1.8, 7.5, 1))
		var lb := Label3D.new()
		lb.text = Sim.ROOM_NAME[r]
		lb.font_size = 48
		lb.pixel_size = 0.004
		lb.position = Vector3(-2.44, 2.42, mid)
		lb.rotation.y = PI / 2
		lb.modulate = Color("f2d9a0")
		add_child(lb)
	# 隔舱壁和舱门
	for i in 3:
		var z: float = Sim.ROOM_Z[i + 1]
		for sx in [-1.0, 1.0]: wall(Vector3(1.8, 3, 0.2), Vector3(1.7 * sx, 1.5, z), cream)
		wall(Vector3(1.6, 0.8, 0.2), Vector3(0, 2.6, z), cream)
		for sx in [-0.8, 0.8]: K.box(self, Vector3(0.1, 2.2, 0.3), Vector3(sx, 1.1, z), brass)
		K.box(self, Vector3(1.7, 0.1, 0.3), Vector3(0, 2.2, z), brass)
		var d := K.box(self, Vector3(1.5, 2.2, 0.1), Vector3(0, 1.1, z), coral)
		var wheel := TorusMesh.new()
		wheel.inner_radius = 0.18
		wheel.outer_radius = 0.24
		K.add(d, wheel, Vector3(0, 0, 0.1), brass, Vector3(PI / 2, 0, 0))
		K.add(d, wheel, Vector3(0, 0, -0.1), brass, Vector3(PI / 2, 0, 0))
		var c := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 2.2, 0.2)
		c.shape = bs
		c.position = Vector3(0, 1.1, z)
		body.add_child(c)
		door_mesh.append(d)
		door_col.append(c)
	# 船头大窗和船尾
	wall(Vector3(5.2, 3, 0.2), Vector3(0, 1.5, -11), cream, false)
	K.box(self, Vector3(5.2, 0.7, 0.2), Vector3(0, 0.35, -11), teal)
	K.box(self, Vector3(5.2, 0.35, 0.2), Vector3(0, 2.83, -11), teal)
	for x in [-2.5, -0.9, 0.9, 2.5]: K.box(self, Vector3(0.12, 2.1, 0.2), Vector3(x, 1.7, -11), brass)
	K.box(self, Vector3(5, 2, 0.04), Vector3(0, 1.7, -11), K.mat(Color(0.4, 0.8, 0.85, 0.015), 1.0))
	wall(Vector3(5.2, 3, 0.2), Vector3(0, 1.5, 10), teal)
	# 驾驶台
	wall(Vector3(2.6, 0.9, 0.7), Vector3(0, 0.45, -10.2), dark)
	K.box(self, Vector3(2.5, 0.06, 0.8), Vector3(0, 0.95, -10.2), brass, Vector3(0.35, 0, 0))
	for i in 5: K.ball(self, 0.05, Vector3(-1 + i * 0.5, 1.02, -10.1), K.mat([Color("ffb347"), Color("5fe0c0"), Color("ff6b5a"), Color("5fe0c0"), Color("ffb347")][i], 0.4, 0, 2.0))
	var wh := TorusMesh.new()
	wh.inner_radius = 0.22
	wh.outer_radius = 0.29
	K.add(self, wh, Vector3(0, 1.15, -9.85), coral, Vector3(1.0, 0, 0))
	wall(Vector3(0.7, 1.2, 0.9), Vector3(2.0, 0.6, -8.6), brass)
	# 灯炮操作位
	K.cyl(self, 0.35, 0.45, 0.5, Vector3(-0.75, 0.25, -4.3), coral)
	K.cyl(self, 0.5, 0.35, 0.8, Vector3(-0.75, 2.6, -4.3), brass)
	K.cyl(self, 0.62, 0.7, 0.16, Vector3(1.35, 0.08, -2.3), brass)
	K.cyl(self, 0.5, 0.5, 0.2, Vector3(1.35, 0.1, -2.3), K.mat(Color("5fe0c0"), 0.4, 0, 0.8))
	for sx in [-0.45, 0.45]: K.cyl(self, 0.04, 0.04, 0.9, Vector3(1.35 + sx, 0.5, -2.7), coral)
	wall(Vector3(0.7, 1.3, 1.0), Vector3(-2.0, 0.65, -3.5), dark)
	for i in 4: K.cyl(self, 0.13, 0.13, 0.7, Vector3(2.2, 0.5, -5.2 + i * 0.32), K.mat(Color("ffcf70"), 0.4, 0.2, 0.7))
	# 工坊
	wall(Vector3(0.8, 0.9, 1.8), Vector3(-2.05, 0.45, 0.4), dark)
	K.box(self, Vector3(0.9, 0.08, 1.9), Vector3(-2.05, 0.94, 0.4), brass)
	K.box(self, Vector3(0.3, 0.4, 0.5), Vector3(-2.1, 1.2, 0.0), coral)
	wall(Vector3(0.6, 1.2, 0.9), Vector3(-2.15, 0.6, 2.7), teal)
	K.cyl(self, 0.3, 0.3, 1.0, Vector3(-2.1, 1.5, 2.7), brass)
	K.box(self, Vector3(0.3, 1.8, 0.7), Vector3(2.35, 0.9, 3.0), K.mat(Color("e6e0cc")))
	K.box(self, Vector3(0.04, 0.4, 0.12), Vector3(2.18, 1.3, 3.0), coral)
	K.box(self, Vector3(0.04, 0.12, 0.4), Vector3(2.18, 1.3, 3.0), coral)
	# 反应炉
	var rc := CollisionShape3D.new()
	var rs := CylinderShape3D.new()
	rs.radius = 0.95
	rs.height = 3
	rc.shape = rs
	rc.position = Vector3(0, 1.5, 7.8)
	body.add_child(rc)
	K.cyl(self, 0.95, 1.05, 0.7, Vector3(0, 0.35, 7.8), dark)
	K.cyl(self, 1.0, 0.95, 0.6, Vector3(0, 2.7, 7.8), dark)
	for i in 6:
		var a := i * TAU / 6
		K.cyl(self, 0.06, 0.06, 1.8, Vector3(cos(a) * 0.85, 1.5, 7.8 + sin(a) * 0.85), brass)
	rod = K.cyl(self, 0.45, 0.45, 1.7, Vector3(0, 1.5, 7.8), K.mat(Color("ffb050"), 0.3, 0, 3.0).duplicate())
	# 水面、漏水
	for r in 4:
		var a: float = Sim.ROOM_Z[r]
		var b: float = Sim.ROOM_Z[r + 1]
		var pm := PlaneMesh.new()
		pm.size = Vector2(5.0, b - a - 0.05)
		water.append(K.add(self, pm, Vector3(0, 0, (a + b) / 2), K.mat(Color(0.12, 0.42, 0.52, 0.62), 0.1, 0.3)))
	for i in Sim.LEAKS:
		var p := CPUParticles3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.035
		pm.height = 0.1
		pm.radial_segments = 5
		pm.rings = 3
		p.mesh = pm
		p.material_override = K.mat(Color(0.65, 0.9, 1.0, 0.75), 0.1, 0, 0.4)
		p.amount = 36
		p.lifetime = 0.7
		p.position = Sim.leak_pos(i)
		p.direction = Vector3(-signf(p.position.x), 0.25, 0)
		p.spread = 16
		p.initial_velocity_min = 2.5
		p.initial_velocity_max = 4.5
		p.gravity = Vector3(0, -9, 0)
		p.emitting = false
		var cr := K.box(self, Vector3(0.04, 0.5, 0.12), p.position, K.mat(Color("0b1a20")), Vector3(0.5, 0, 0))
		cr.visible = false
		add_child(p)
		leak_fx.append([p, cr])
	# 火焰
	for r in 4:
		var fp := Sim.fire_pos(r)
		var p := CPUParticles3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.16
		fm.height = 0.36
		fm.radial_segments = 6
		fm.rings = 3
		p.mesh = fm
		p.material_override = K.mat(Color(1.0, 0.5, 0.14, 0.85), 0.5, 0, 3.0)
		p.amount = 40
		p.lifetime = 0.8
		p.position = fp
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.45
		p.direction = Vector3.UP
		p.spread = 14
		p.gravity = Vector3(0, 1.6, 0)
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.4
		var cv := Curve.new()
		cv.add_point(Vector2(0, 1))
		cv.add_point(Vector2(1, 0.05))
		p.scale_amount_curve = cv
		p.emitting = false
		add_child(p)
		var fl := K.omni(self, fp + Vector3(0, 0.7, 0), Color(1.0, 0.45, 0.15), 0.0, 6.0, 1)
		fire_fx.append([p, fl])
	# 海图台、货舱柜
	wall(Vector3(0.7, 0.9, 1.1), Vector3(-2.15, 0.45, -8.4), dark)
	K.box(self, Vector3(0.75, 0.05, 1.15), Vector3(-2.15, 0.95, -8.4), K.mat(Color("5fe0c0"), 0.4, 0, 0.7), Vector3(0, 0, 0.25))
	wall(Vector3(0.7, 1.7, 1.3), Vector3(-2.15, 0.85, 5.4), brass)
	for i in 3: K.box(self, Vector3(0.05, 0.4, 1.1), Vector3(-1.79, 0.4 + i * 0.5, 5.4), dark)
	_hull()
	_hall()

func _hall() -> void:
	# 站点大厅：在船坐标系高处，停靠后从舱口走进来
	var fl := K.mat(Color("3a464c"), 0.8, 0.2)
	var wl := K.mat(Color("7d8a86"), 0.8, 0.1)
	var brass := K.mat(Color("b5803a"), 0.35, 0.8)
	hall_mat = K.mat(Color("ffb347"), 0.4, 0, 1.4).duplicate()
	var o := Vector3(0, 500, 0)
	wall(Vector3(14, 0.2, 12), o + Vector3(0, -0.1, 0), fl)
	wall(Vector3(14, 0.2, 12), o + Vector3(0, 4.1, 0), wl)
	for sx in [-1, 1]: wall(Vector3(0.3, 4.2, 12), o + Vector3(7 * sx, 2, 0), wl)
	for sz in [-1, 1]: wall(Vector3(14, 4.2, 0.3), o + Vector3(0, 2, 6 * sz), wl)
	for i in 5:
		K.box(self, Vector3(0.25, 4, 0.25), o + Vector3(-6 + i * 3, 2, -5.75), brass)
		K.box(self, Vector3(1.6, 0.12, 0.3), o + Vector3(-6 + i * 3, 3.7, 0), hall_mat)
	K.box(self, Vector3(13.6, 0.18, 0.1), o + Vector3(0, 2.4, -5.8), hall_mat)
	for q in [Vector3(-3.5, 3.2, 0), Vector3(3.5, 3.2, 0)]: K.omni(self, o + q, Color("ffe2b8"), 2.2, 11, 1)
	var cols := [Color("ffb347"), Color("9ad0ff"), Color("ff8a5c"), Color("f2f2f2"), Color("7ee08a")]
	for i in 5:
		var p: Vector3 = hall[i].p
		var desk := Vector3(p.x, 500.5, p.z)
		wall(Vector3(1.0, 1.0, 1.8) if absf(p.x) > 4 else Vector3(1.8, 1.0, 0.8), desk, brass if i % 2 else fl)
		var back := Vector3(signf(p.x) * 1.0, 0, 0) if absf(p.x) > 4 else Vector3(0, 0, -1.0)
		var c := crewman(self, cols[i], 1)
		c[0].position = Vector3(p.x, 500, p.z) + back
		c[0].rotation.y = atan2(back.x, back.z)
	K.cyl(self, 0.9, 0.9, 0.15, o + Vector3(0, 1.2, 5.8), brass, Vector3(PI / 2, 0, 0), 1, 8)
	for l in [[hall_sign, 90, Vector3(0, 3.55, -5.6)], [hall_who, 48, Vector3(0, 2.95, -5.6)]]:
		l[0].font_size = l[1]
		l[0].pixel_size = 0.006
		l[0].outline_size = 6
		l[0].position = o + l[2]
		add_child(l[0])

# 船员 / 站点人员共用的低模
static func crewman(p: Node, col: Color, layer: int) -> Array:
	var n := Node3D.new()
	p.add_child(n)
	var suit := K.mat(col.darkened(0.35), 0.7)
	var br := K.mat(Color("b5803a"), 0.35, 0.8)
	var parts := []
	for sx in [-1.0, 1.0]:
		parts.append(K.cyl(n, 0.1, 0.12, 0.7, Vector3(0.13 * sx, 0.35, 0), suit, Vector3.ZERO, layer, 8))
		parts.append(K.cyl(n, 0.07, 0.09, 0.6, Vector3(0.33 * sx, 1.05, -0.08), suit, Vector3(0.35, 0, 0.12 * sx), layer, 8))
		K.ball(n, 0.1, Vector3(0.36 * sx, 0.75, -0.18), br, Vector3.ONE, layer)
	K.cyl(n, 0.24, 0.28, 0.7, Vector3(0, 1.0, 0), suit, Vector3.ZERO, layer, 8)
	K.cyl(n, 0.2, 0.27, 0.1, Vector3(0, 1.38, 0), br, Vector3.ZERO, layer, 10)
	K.ball(n, 0.25, Vector3(0, 1.6, 0), br, Vector3.ONE, layer)
	K.ball(n, 0.17, Vector3(0, 1.62, -0.13), K.mat(Color("bff5ff"), 0.1, 0, 0.8), Vector3.ONE, layer)
	K.box(n, Vector3(0.34, 0.5, 0.2), Vector3(0, 1.05, 0.3), br, Vector3.ZERO, layer)
	K.ball(n, 0.1, Vector3(0, 1.42, 0.32), K.mat(col, 0.3, 0, 3.0), Vector3.ONE, layer)
	return [n, parts]

func _hull() -> void:
	var hm := K.mat(Color("b9b196"), 0.6, 0.25)
	var band := K.mat(Color("bd4f3a"), 0.6, 0.1)
	var brass := K.mat(Color("b5803a"), 0.35, 0.8)
	# 八边形船壳，单面渲染，从舷窗往外看不会挡视线
	var prof := [[-11.2, 1.0], [-8, 1.08], [6, 1.08], [10, 0.92], [13.5, 0.42]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		for k in 8:
			var a := (k + 0.5) * TAU / 8
			var b := (k + 1.5) * TAU / 8
			var f := func(t: float, q: Array) -> Vector3: return Vector3(cos(t) * 3.2 * q[1], 1.5 + sin(t) * 2.55 * q[1], q[0])
			var v := [f.call(a, prof[i]), f.call(b, prof[i]), f.call(b, prof[i + 1]), f.call(a, prof[i + 1])]
			for ix in [0, 2, 1, 0, 3, 2]: st.add_vertex(v[ix])
	st.generate_normals()
	K.add(self, st.commit(), Vector3.ZERO, hm, Vector3.ZERO, 2)
	for z in [-7.0, -1.0, 5.0]:
		var t := CylinderMesh.new()
		t.top_radius = 3.1
		t.bottom_radius = 3.1
		t.height = 0.4
		t.radial_segments = 8
		t.cap_top = false
		t.cap_bottom = false
		var m := K.add(self, t, Vector3(0, 1.5, z), band, Vector3(PI / 2, 0, 0), 2)
		m.scale = Vector3(1.13, 1, 0.92)
	# 舷窗亮点、导流鳍、灯桅、螺旋桨
	for r in 4:
		for w in [Sim.ROOM_Z[r] + 1.4, Sim.ROOM_Z[r + 1] - 1.4]:
			if w > 7: continue
			for sx in [-1.0, 1.0]: K.cyl(self, 0.42, 0.45, 0.05, Vector3(3.24 * sx, 1.7, w), K.mat(Color("e8a24e"), 0.4, 0, 0.8), Vector3(0, 0, -PI / 2 * sx), 2).mesh.cap_bottom = false
	for sx in [-1.0, 1.0]:
		K.box(self, Vector3(3, 0.2, 2), Vector3(3.6 * sx, 1.5, 10), band, Vector3(0, 0.4 * -sx, 0), 2)
		heads.append(K.spot(self, Vector3(1.9 * sx, 0.1, -11.6), Vector3(-0.12, -0.1 * sx, 0), Color(1.0, 0.9, 0.7), 14.0, 110.0, 36.0, 2))
		cones.append(K.cone(self, Vector3(1.9 * sx, 0.1, -11.8), Vector3(-0.12, -0.1 * sx, 0), 46.0, 15.0))
		K.cyl(self, 0.4, 0.3, 0.5, Vector3(1.9 * sx, 0.1, -11.4), brass, Vector3(PI / 2, 0, 0), 2)
		cones.append(K.ball(self, 0.32, Vector3(1.9 * sx, 0.1, -11.6), K.mat(Color("fff0c0"), 0.3, 0, 3.0), Vector3.ONE, 2))
	K.box(self, Vector3(0.2, 3, 2), Vector3(0, 4, 10.5), band, Vector3(-0.3, 0, 0), 2)
	K.cyl(self, 0.12, 0.2, 2.6, Vector3(0, 5.2, 4), brass, Vector3.ZERO, 2)
	cones.append(K.ball(self, 0.5, Vector3(0, 6.7, 4), K.mat(Color("ffb347"), 0.3, 0, 3.0), Vector3.ONE, 2)) # 桅灯跟着船灯一起关
	cones.append(K.omni(self, Vector3(0, 6.7, 4), Color("ffb347"), 2.0, 16, 2))
	K.cyl(self, 0.8, 0.8, 0.2, Vector3(3.2, 1.2, 1.5), band, Vector3(0, 0, PI / 2), 2, 8)
	prop.position = Vector3(0, 1.5, 13.8)
	add_child(prop)
	for i in 4:
		var b := K.box(prop, Vector3(0.5, 1.7, 0.08), Vector3(cos(i * PI / 2), sin(i * PI / 2), 0) * 0.9, brass, Vector3(0, 0, i * PI / 2 - PI / 2), 2)
		b.rotate_object_local(Vector3.UP, 0.5)
	K.cyl(self, 1.0, 1.3, 0.6, Vector3(0, 4.1, -3.5), brass, Vector3.ZERO, 2)
	gun.position = Vector3(0, 4.5, -3.5)
	add_child(gun)
	K.ball(gun, 0.6, Vector3.ZERO, band, Vector3.ONE, 2)
	for sx in [-0.45, 0.45]: K.cyl(gun, 0.1, 0.16, 2.2, Vector3(sx, 0, -1.2), brass, Vector3(-PI / 2, 0, 0), 2)
	gun2.position = BELLY
	add_child(gun2)
	K.cyl(self, 1.2, 0.8, 0.5, BELLY + Vector3(0, 0.2, 0), brass, Vector3.ZERO, 2)
	K.ball(gun2, 0.6, Vector3.ZERO, band, Vector3.ONE, 2)
	for sx in [-0.45, 0.45]: K.cyl(gun2, 0.1, 0.16, 2.2, Vector3(sx, 0, -1.2), brass, Vector3(-PI / 2, 0, 0), 2)
	for g in [gun, gun2]:
		beams.append(K.spot(g, Vector3(0, 0, -2.4), Vector3.ZERO, Color(1.0, 0.92, 0.75), 26.0, 115.0, 26.0, 2))
		K.cone(beams[-1], Vector3.ZERO, Vector3.ZERO, 40.0, 9.5)
		hazes.append(K.haze(beams[-1], 16.0, 9.0))
	# 放电线圈：平时看不见，放电时船壳上爬满电弧
	var am := K.mat(Color("a8e4ff"), 0.3, 0, 6)
	for i in 14:
		var a := i * 2.4
		var b := K.box(self, Vector3(0.09, 0.09, 2.6), Vector3(cos(a) * 3.9, 1.5 + sin(a) * 3.2, -9.0 + i * 1.5), am, Vector3(sin(i * 3.0) * 0.7, cos(i * 2.0) * 0.7, 0), 2)
		b.visible = false
		arcs.append(b)
	arc_l = K.omni(self, Vector3(0, 6, 0), Color("a8e4ff"), 0.0, 45.0, 2)
	# 工程机械臂
	for sx in [-1.0, 1.0]:
		K.box(self, Vector3(0.25, 0.25, 2.2), Vector3(2.4 * sx, -0.7, -11.6), brass, Vector3(0.2, 0.15 * sx, 0), 2)
		K.box(self, Vector3(0.12, 0.6, 0.6), Vector3(2.1 * sx, -0.5, -12.8), band, Vector3(0.5, 0, 0), 2)
	# 外壳单独占一层（16），炮台灯不照自己的船，否则一低头就是一片白
	for c in find_children("*", "MeshInstance3D", true, false): if c.layers == 2: c.layers = 16
	for b in beams: b.light_cull_mask = 2

func apply(s: Sim, dt: float, t: float) -> void:
	for i in 3:
		door_col[i].disabled = s.doors[i]
		door_mesh[i].position.x = move_toward(door_mesh[i].position.x, -1.55 if s.doors[i] else 0.0, dt * 2.5)
	for i in 4:
		water[i].visible = s.water[i] > 0.02
		water[i].position.y = lerpf(water[i].position.y, s.water[i] + sin(t * 1.6 + i) * 0.015, 0.2)
		var e := s.ratio
		if s.ratio < 0.6 and sin(t * 23.0 + i * 5) + sin(t * 9.0) > 1.0: e *= 0.3
		var c := Color(1.0, 0.76, 0.5) if s.ratio > 0.45 else Color(1.0, 0.25, 0.18)
		lamps[i].light_energy = 0.7 + 1.5 * e
		lamps[i].light_color = c
		bulbs[i].emission = c
		bulbs[i].emission_energy_multiplier = 0.3 + 2.4 * e
	for i in s.leaks.size():
		var on: bool = s.leaks[i] > 0.0
		if leak_fx[i][0].emitting != on: leak_fx[i][0].emitting = on
		leak_fx[i][1].visible = on
		if on: leak_fx[i][0].speed_scale = 0.7 + s.leaks[i] * 0.5
	for i in 4:
		var f: float = s.burn[i]
		if fire_fx[i][0].emitting != (f > 0.0): fire_fx[i][0].emitting = f > 0.0
		if f > 0.0: fire_fx[i][0].scale = Vector3.ONE * (0.6 + f * 1.3)
		fire_fx[i][1].light_energy = (1.0 + f * 3.0) * (0.8 + 0.2 * sin(t * 17.0 + i)) if f > 0.0 else 0.0
	ink = maxf(0.0, ink - dt)
	arc = maxf(0.0, arc - dt)
	for i in arcs.size(): arcs[i].visible = arc > 0.0 and int(t * 24.0 + i * 3) % 3 == 0
	arc_l.light_energy = arc * 3.5
	var murk := 0.15 if ink > 0.0 else 1.0
	for hd in heads:
		hd.visible = s.lights
		hd.light_energy = (6.0 + 26.0 * s.ratio) * murk
	for c in cones: c.visible = s.lights and s.ratio > 0.2 and ink <= 0.0
	for i in 2:
		var on := false
		for c in s.crew.values(): if c.st == i + 1: on = true
		beams[i].visible = s.tlit[i] and on # 炮台灯自带电源，不受船灯和断电影响；有人时才亮
		beams[i].light_energy = 26.0 * murk
	prop.rotate_z(s.speed * dt * 1.6)
	var hot := clampf((s.temp - 60.0) / 50.0, 0, 1)
	var rm: StandardMaterial3D = rod.material_override
	rm.emission = Color("ffb050").lerp(Color("ff3020"), hot)
	rm.emission_energy_multiplier = (0.4 + s.output * 3.0) * (1.0 if s.fuel > 0 else 0.1)
