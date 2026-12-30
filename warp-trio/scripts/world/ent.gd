class_name Ent
extends Node3D
## 关卡实体基类
var w: World
var d: Dictionary
var id := ""

func setup() -> void: pass
func tick(_dt: float) -> void: pass
func frame(_dt: float) -> void: pass
func use(_who: int) -> void: pass           # 主机: 被玩家按下
func save_state(): return null              # 断线重连/中途加入时同步
func load_state(_s) -> void: pass

func expr() -> SigExpr:
	return SigExpr.new(d.get("expr", ""))

func body(layer: int, size: Vector3, pos: Vector3, basis := Basis.IDENTITY, animatable := false) -> PhysicsBody3D:
	var b: PhysicsBody3D = AnimatableBody3D.new() if animatable else StaticBody3D.new()
	b.collision_layer = layer; b.collision_mask = 0
	var cs := CollisionShape3D.new(); var s := BoxShape3D.new()
	s.size = size; cs.shape = s
	b.add_child(cs)
	add_child(b)
	b.transform = Transform3D(basis, pos)
	return b

func tag(sig: String, pos: Vector3, basis: Basis, size := 0.4) -> Label3D:
	var l := Label3D.new()
	l.text = Tags.glyph(w, sig)
	l.font = Tags.font()
	l.font_size = 64; l.pixel_size = size / 64.0
	l.outline_size = 0
	l.modulate = Color(0.35, 0.4, 0.45)
	l.double_sided = false
	l.transform = Transform3D(basis, pos)
	l.set_meta("sig", sig)
	add_child(l)
	return l
