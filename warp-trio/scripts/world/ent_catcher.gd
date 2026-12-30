class_name ECatcher
extends Ent
var lit_t := -9.0
var mt: ShaderMaterial
var lab: Label3D
var core: Vector3

func setup() -> void:
	w.reg_sig(id)
	var dv := Vector3(d.dir)
	core = LevelData.center(d.cell) - dv * 0.88
	if d.dir.y == 0: core.y = d.cell.y * 2.0 + float(d.get("h", ELaser.HGT))
	var b := MB.basis_to(dv)
	var bd := body(World.DOOR, Vector3(0.7, 0.24, 0.7), core, b)
	bd.set_meta("lit", self)
	if not w.visuals: return
	var m := MB.new()
	m.cyl(0.42, 0.38, 0.16, Vector3(0, -0.04, 0), Color(0.2, 0.22, 0.26))
	m.torus(0.33, 0.05, Vector3(0, 0.06, 0), Color(0.62, 0.65, 0.7))
	var mi := m.inst(self); mi.transform = Transform3D(b, core)
	mt = MB.new_mat(Color(0.5, 0.12, 0.1))
	var k := MB.new().ball(0.22, Vector3(0, 0.03, 0), Color.WHITE, 0.3).inst(self, mt)
	k.transform = Transform3D(b, core)
	var up := Vector3.UP if d.dir.y == 0 else Vector3.FORWARD
	lab = tag(id, core + up * 0.72 - dv * 0.08, MB.basis_z(dv), 0.42)

func tick(_dt: float) -> void:
	w.set_sig(id, w.time - lit_t < 0.12)

func frame(_dt: float) -> void:
	var on: bool = w.sig[id]
	mt.set_shader_parameter("tint", Color(1.0, 0.3, 0.15) if on else Color(0.35, 0.1, 0.1))
	mt.set_shader_parameter("glow", 1.0 if on else 0.0)
	lab.modulate = Color(0.35, 1.0, 0.55) if on else Color(1.0, 0.42, 0.25)
