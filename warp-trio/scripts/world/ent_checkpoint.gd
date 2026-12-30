class_name ECheckpoint
extends Ent
var got := false
var mt: ShaderMaterial

func setup() -> void:
	if not w.visuals: return
	mt = MB.new_mat(Color(0.3, 0.32, 0.36))
	for c in d.cells:
		var m := MB.new()
		m.torus(0.8, 0.03, Vector3(0, 0.03, 0), Color.WHITE, 0.4)
		m.torus(0.55, 0.02, Vector3(0, 0.03, 0), Color.WHITE, 0.4)
		m.inst(self, mt, LevelData.floor_pos(c))

func tick(_dt: float) -> void:
	for p in w.players:
		if not p.is_local or not p.alive: continue
		var c := Vector3i(((p.global_position + Vector3(0, 0.3, 0)) / 2.0).floor())
		if c in d.cells and p.respawn_at != LevelData.floor_pos(c) and not p.cps.has(id):
			p.cps[id] = true
			p.respawn_at = LevelData.floor_pos(c)
			got = true
			w.event.emit("checkpoint", [p.who, p.global_position])

func frame(_dt: float) -> void:
	mt.set_shader_parameter("tint", Color(0.3, 1.0, 0.6) if got else Color(0.4, 0.45, 0.5))
	mt.set_shader_parameter("glow", 0.7 if got else 0.0)
