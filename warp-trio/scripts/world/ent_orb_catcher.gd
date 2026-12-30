class_name EOrbCatcher
extends Ent
var src := ""
var mt: ShaderMaterial
var lab: Label3D

func setup() -> void:
	w.reg_sig(id)
	var dv := Vector3(d.dir)
	var o := LevelData.center(d.cell) - dv * 0.88
	var b := MB.basis_to(dv)
	body(World.DOOR, Vector3(1.2, 0.24, 1.2), o, b).set_meta("orb", self)
	if not w.visuals: return
	var m := MB.new()
	m.cyl(0.62, 0.55, 0.2, Vector3.ZERO, Color(0.2, 0.22, 0.26))
	for i in 4:
		m.box(Vector3(0.16, 0.3, 0.12), Vector3(cos(TAU * i / 4) * 0.5, 0.14, sin(TAU * i / 4) * 0.5), Color(0.62, 0.65, 0.7), 0, 0.03, Basis(Vector3.UP, -TAU * i / 4 + PI / 2))
	m.inst(self).transform = Transform3D(b, o)
	mt = MB.new_mat(Color(0.3, 0.25, 0.1))
	MB.new().ball(0.24, Vector3(0, 0.14, 0), Color.WHITE, 0.2).torus(0.36, 0.04, Vector3(0, 0.12, 0), Color.WHITE, 0.3).inst(self, mt).transform = Transform3D(b, o)
	lab = tag(id, o + (Vector3.UP if d.dir.y == 0 else Vector3.FORWARD) * 0.85, MB.basis_z(dv), 0.42)

func tick(_dt: float) -> void:
	w.set_sig(id, src != "")

func frame(_dt: float) -> void:
	var on: bool = w.sig[id]
	mt.set_shader_parameter("tint", Color(1.0, 0.75, 0.25) if on else Color(0.3, 0.25, 0.12))
	mt.set_shader_parameter("glow", 1.0 if on else 0.0)
	lab.modulate = Color(0.35, 1.0, 0.55) if on else Color(1.0, 0.42, 0.25)

func save_state(): return src
func load_state(s) -> void: src = s
