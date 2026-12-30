class_name ERelay
extends Ent
var lit_t := -9.0
var core: Vector3
var mt: ShaderMaterial
var lab: Label3D
var spin: MeshInstance3D

func setup() -> void:
	w.reg_sig(id)
	var h := float(d.get("h", ELaser.HGT))
	core = d.pos + Vector3(0, h, 0)
	if not w.visuals: return
	var m := MB.new()
	m.cyl(0.3, 0.26, 0.08, d.pos + Vector3(0, 0.04, 0), Color(0.2, 0.22, 0.26))
	if h > 0.5: m.cyl(0.07, 0.07, h - 0.3, d.pos + Vector3(0, (h - 0.3) * 0.5, 0), Color(0.6, 0.63, 0.7))
	m.inst(self)
	mt = MB.new_mat(Color(0.5, 0.12, 0.1))
	spin = MB.new().torus(0.26, 0.035, Vector3.ZERO, Color.WHITE, 0.3).torus(0.26, 0.035, Vector3.ZERO, Color.WHITE, 0.3, Basis(Vector3.RIGHT, PI / 2)).ball(0.12, Vector3.ZERO, Color.WHITE, 0.3).inst(self, mt, core)
	lab = tag(id, core + Vector3(0, 0.6, 0), Basis.IDENTITY, 0.4)
	lab.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; lab.double_sided = true

func tick(_dt: float) -> void:
	w.set_sig(id, w.time - lit_t < 0.12)

func frame(dt: float) -> void:
	var on: bool = w.sig[id]
	spin.rotation.y += dt * (6.0 if on else 0.6)
	mt.set_shader_parameter("tint", Color(1.0, 0.35, 0.15) if on else Color(0.4, 0.12, 0.1))
	mt.set_shader_parameter("glow", 1.0 if on else 0.0)
	lab.modulate = Color(0.35, 1.0, 0.55) if on else Color(1.0, 0.42, 0.25)
