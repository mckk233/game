class_name EObj
extends Ent
## 物体生成点：方块/折射方块/球/炮塔。被毁后重新投放
var o: PhysObj
var lid: Array = []
var open_t := 0.0

func setup() -> void:
	o = PhysObj.new()
	o.w = w; o.id = id; o.kind = d.kind
	o.idx = w.objs.size()
	o.ex = expr()
	o.home = d.pos + Vector3(0, float(d.get("h", 0.0)) + (0.42 if d.kind != "turret" else 0.02), 0)
	o.yaw0 = deg_to_rad(d.get("yaw", 0.0))
	o.name = "O_" + id
	w.objs.append(o); w.obj_by_id[id] = o
	w.add_child(o)
	o.reset(true)
	if w.visuals and d.kind != "turret":
		var m := MB.new()
		m.torus(0.72, 0.03, d.pos + Vector3(0, 0.02, 0), Color(0.4, 0.75, 0.9), 0.5)
		m.inst(self)

func use(_who: int) -> void: pass
