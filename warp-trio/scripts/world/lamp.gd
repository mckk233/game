class_name Lamp
extends RefCounted
static func update(w: World, ls: Array) -> void:
	for l: Label3D in ls:
		var v: bool = w.sig.get(l.get_meta("sig"), false)
		l.modulate = Color(0.35, 1.0, 0.55) if v else Color(1.0, 0.42, 0.25)
