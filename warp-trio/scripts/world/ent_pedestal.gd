class_name EPedestal
extends Ent
## time>0 限时; 0 按下后永久; <0 切换
var left := 0.0
var top: MeshInstance3D
var mt: ShaderMaterial
var lab: Label3D
var ring: Label3D
var tickt := 0.0

func setup() -> void:
	w.reg_sig(id)
	position = d.pos
	body(World.DOOR, Vector3(0.36, 1.0, 0.36), Vector3(0, 0.5, 0))
	if not w.visuals: return
	var b := MB.new()
	b.cyl(0.3, 0.22, 0.12, Vector3(0, 0.06, 0), Color(0.2, 0.22, 0.26))
	b.cyl(0.13, 0.13, 0.85, Vector3(0, 0.5, 0), Color(0.75, 0.78, 0.82))
	b.cyl(0.2, 0.24, 0.12, Vector3(0, 0.95, 0), Color(0.2, 0.22, 0.26))
	b.inst(self)
	mt = MB.new_mat(Color(1.0, 0.25, 0.2))
	top = MB.new().cyl(0.14, 0.12, 0.08, Vector3(0, 1.04, 0), Color.WHITE, 0.2).inst(self, mt)
	lab = tag(id, Vector3(0, 1.5, 0), Basis.IDENTITY, 0.4)
	lab.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; lab.double_sided = true

func use(_who: int) -> void:
	if not w.authority: return
	if d.time > 0.0:
		left = d.time
		w.set_sig(id, true)
	elif d.time == 0.0:
		w.set_sig(id, true)
	else:
		w.set_sig(id, not w.sig[id])
	w.event.emit("press", [position])

func tick(dt: float) -> void:
	if d.time > 0.0:
		if not w.authority and w.sig[id] and left <= 0.0:
			left = d.time
		if left > 0.0:
			left -= dt
			tickt -= dt
			if tickt <= 0.0 and w.sig[id]:
				tickt = 0.5 if left > 3.0 else 0.25
				w.event.emit("ticktock", [position])
			if left <= 0.0: w.set_sig(id, false)
		if not w.sig[id] and not w.authority: left = 0.0

func frame(_dt: float) -> void:
	var on: bool = w.sig[id]
	top.position.y = -0.04 if on else 0.0
	mt.set_shader_parameter("tint", Color(0.3, 1, 0.5) if on else Color(1.0, 0.25, 0.2))
	mt.set_shader_parameter("glow", 0.9 if on else 0.15)
	lab.modulate = Color(0.35, 1.0, 0.55) if on else Color(1.0, 0.42, 0.25)
	lab.text = Tags.glyph(w, id) if left <= 0.0 else "%s %d" % [Tags.glyph(w, id), ceili(left)]

func save_state(): return left
func load_state(s) -> void: left = s
