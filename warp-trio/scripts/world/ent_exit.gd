class_name EExit
extends Ent
var hold := 0.0
var inside := [false, false, false]
var pads: Array = []
var mats: Array = []

func setup() -> void:
	if not w.visuals: return
	var c: Array = d.cells
	var mid := Vector3.ZERO
	for x in c: mid += LevelData.floor_pos(x)
	mid /= c.size()
	for x in c:
		var m := MB.new()
		m.box(Vector3(1.9, 0.04, 1.9), Vector3(0, 0.02, 0), Color(0.12, 0.35, 0.42), 0.55, 0.01)
		m.torus(0.7, 0.03, Vector3(0, 0.05, 0), Color(0.4, 1.0, 0.9), 1.0)
		m.inst(self, null, LevelData.floor_pos(x))
	for i in 3:
		var mt := MB.new_mat(Color(0.3, 0.3, 0.3), 0.2)
		mats.append(mt)
		var m := MB.new()
		m.ball(0.12, Vector3((i - 1) * 0.4, 1.8, 0))
		pads.append(m.inst(self, mt, mid))

func tick(dt: float) -> void:
	var all := true
	for i in w.players.size():
		var p = w.players[i]
		var c := Vector3i(((p.global_position + Vector3(0, 0.3, 0)) / 2.0).floor())
		inside[i] = p.alive and c in d.cells
		all = all and inside[i]
	hold = hold + dt if all and w.players.size() == 3 else 0.0
	if hold > 0.7:
		w.finish()

func frame(_dt: float) -> void:
	for i in 3:
		mats[i].set_shader_parameter("tint", Pal.BODY[i] if inside[i] else Color(0.2, 0.2, 0.22))
		mats[i].set_shader_parameter("glow", 1.0 if inside[i] else 0.0)
		pads[i].rotation.y += 0.02
