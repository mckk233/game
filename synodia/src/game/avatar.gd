class_name Avatar
extends Node3D
## 三位旅人。现阶段用几何体拼成的石像机器人，日后换成 Blender 骨骼模型即可

var slot := 0
var color := Color.WHITE
var yaw := 0.0
var pitch := 0.0
var holding := -1 ## 物品种类
var lifted := false ## 头顶上有人站着
var name_tag: Label3D
var _hip: Node3D
var _torso: Node3D
var _head: Node3D
var _arm := []
var _fore := []
var _leg := []
var _shin := []
var _ph := 0.0
var _last := Vector3.ZERO
var _sp := 0.0
var _body: Node3D
var _air := 0.0

func setup(s: int) -> void:
	slot = s
	color = Mats.BODY[s]
	var st := Mats.marble_plain()
	var mt := Mats.dark_steel()
	var ac := Mats.plain(color, 0.32, 0.85)
	var gl := Mats.glow(color, 2.6)
	_body = Node3D.new()
	add_child(_body)
	_hip = Node3D.new()
	_hip.position.y = 0.92
	_body.add_child(_hip)
	Shapes.inst(_hip, Shapes.capsule(0.13, 0.36), mt, Vector3.ZERO, Vector3(0, 0, PI / 2))
	_torso = Node3D.new()
	_torso.position.y = 0.08
	_hip.add_child(_torso)
	Shapes.inst(_torso, Shapes.lathe([[0.0, 0.0], [0.13, 0.0], [0.15, 0.12], [0.21, 0.34], [0.2, 0.46], [0.09, 0.53], [0.0, 0.53]], 24), st).scale = Vector3(1.05, 1, 0.72)
	# 披挂：一条身份色的绶带与胸前的光
	Shapes.inst(_torso, Shapes.ring(0.205, 0.225, 0.07), ac, Vector3(0, 0.27, 0), Vector3(0.0, 0, 0.62)).scale = Vector3(1.05, 1, 0.8)
	Shapes.inst(_torso, Shapes.ball(0.045), gl, Vector3(0, 0.36, -0.155), Vector3.ZERO, false)
	Shapes.inst(_torso, Shapes.cyl(0.05, 0.05, 0.12), mt, Vector3(0, 0.5, 0))
	_head = Node3D.new()
	_head.position.y = 0.68
	_torso.add_child(_head)
	Shapes.inst(_head, Shapes.capsule(0.105, 0.28), st, Vector3(0, 0.02, 0))
	Shapes.inst(_head, Shapes.block(Vector3(0.17, 0.045, 0.06), 0.015), gl, Vector3(0, 0.02, -0.085), Vector3.ZERO, false)
	Shapes.inst(_head, Shapes.ring(0.11, 0.13, 0.035), ac, Vector3(0, 0.07, 0))
	for sd in [-1.0, 1.0]:
		var a := Node3D.new()
		a.position = Vector3(sd * 0.25, 0.44, 0)
		_torso.add_child(a)
		Shapes.inst(a, Shapes.ball(0.085), ac)
		Shapes.inst(a, Shapes.capsule(0.05, 0.32), st, Vector3(0, -0.15, 0))
		var f := Node3D.new()
		f.position.y = -0.3
		a.add_child(f)
		Shapes.inst(f, Shapes.ball(0.05), mt)
		Shapes.inst(f, Shapes.capsule(0.042, 0.3), st, Vector3(0, -0.14, 0))
		Shapes.inst(f, Shapes.ball(0.055), mt, Vector3(0, -0.3, 0))
		_arm.append(a)
		_fore.append(f)
		var l := Node3D.new()
		l.position = Vector3(sd * 0.11, -0.03, 0)
		_hip.add_child(l)
		Shapes.inst(l, Shapes.capsule(0.075, 0.46), st, Vector3(0, -0.21, 0))
		var s2 := Node3D.new()
		s2.position.y = -0.42
		l.add_child(s2)
		Shapes.inst(s2, Shapes.ball(0.065), mt)
		Shapes.inst(s2, Shapes.capsule(0.055, 0.44), st, Vector3(0, -0.2, 0))
		Shapes.inst(s2, Shapes.block(Vector3(0.12, 0.07, 0.26), 0.02), mt, Vector3(0, -0.47, -0.05))
		_leg.append(l)
		_shin.append(s2)
	name_tag = Label3D.new()
	name_tag.font = Mats.sans()
	name_tag.font_size = 36
	name_tag.outline_size = 8
	name_tag.pixel_size = 0.005
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.modulate = color.lerp(Color.WHITE, 0.35)
	name_tag.position.y = 2.05
	add_child(name_tag)

func set_first_person(v: bool) -> void:
	_body.visible = not v
	name_tag.visible = not v

func eye() -> Vector3:
	return position + Vector3.UP * 1.62

## 手中物品的位置
func hold_xf(kind: int) -> Transform3D:
	var b := Basis(Vector3.UP, yaw)
	if kind == LevelData.Item.BOX:
		if lifted:
			return Transform3D(b, position + Vector3.UP * 1.72)
		return Transform3D(b.scaled(Vector3.ONE * 0.62), position + b * Vector3(0, 0.78, -0.74))
	return Transform3D(b.scaled(Vector3.ONE * 0.8), position + b * Vector3(0.22, 0.5, -0.5))

func _process(dt: float) -> void:
	var d := position - _last
	_last = position
	var hs := Vector2(d.x, d.z).length() / maxf(dt, 1e-4)
	if hs > 14.0:
		hs = 0.0
	_sp = lerpf(_sp, hs, minf(1.0, dt * 10))
	_air = lerpf(_air, clampf(absf(d.y) / maxf(dt, 1e-4) / 5.0, 0, 1), minf(1.0, dt * 9))
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, dt * 14))
	var k := clampf(_sp / 4.4, 0, 1.2)
	_ph += dt * (2.2 + 8.6 * k) * (1.0 if k > 0.05 else 0.4)
	var s := sin(_ph)
	var c := cos(_ph)
	var am := 0.62 * k
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		_leg[i].rotation.x = s * sg * am + _air * 0.5 * (0.6 if i == 0 else -0.2)
		_shin[i].rotation.x = -maxf(0.0, c * sg) * 1.05 * k - 0.05 - _air * 0.7
		if holding < 0:
			_arm[i].rotation.x = -s * sg * am * 0.85 + 0.03 * sin(_ph * 0.7)
			_arm[i].rotation.z = sg * -0.09 - _air * sg * 0.5
			_fore[i].rotation.x = 0.25 + 0.5 * k
		elif holding == LevelData.Item.BOX:
			_arm[i].rotation.x = lerp_angle(_arm[i].rotation.x, 2.75 if lifted else 0.85, minf(1.0, dt * 9))
			_arm[i].rotation.z = -sg * 0.18
			_fore[i].rotation.x = 0.25 if lifted else 0.5
		else:
			_arm[i].rotation.x = 0.75 if i == 1 else 0.6
			_arm[i].rotation.z = sg * 0.22
			_fore[i].rotation.x = 0.8
	_hip.position.y = 0.92 + absf(c) * 0.035 * k - 0.01 * sin(_ph * 0.35) * (1.0 - k)
	_torso.rotation.x = -0.1 * k
	_torso.rotation.y = s * 0.07 * k
	_head.rotation.x = clampf(pitch * 0.6, -0.7, 0.6)
