class_name PortalGate
extends RefCounted
## 一扇传送门(数据)。每个角色有两扇: slot 0/1
const HW := 0.6
const HH := 1.0
const FLIP := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3.ZERO)

var who := 0
var slot := 0
var active := false
var open := false          # 两扇都存在才连通
var xf := Transform3D.IDENTITY
var inv := Transform3D.IDENTITY
var link := Transform3D.IDENTITY   # 进->出 变换
var other: PortalGate
var ramp := ""             # 若放在斜板上，记录斜板 id
var born := 0.0            # 出现动画计时

func normal() -> Vector3:
	return xf.basis.z

func place(t: Transform3D, r: String) -> void:
	xf = t; inv = t.affine_inverse(); active = true; ramp = r; born = 0.0

func hole_depth() -> float:
	return 1.6 if absf(xf.basis.z.y) > 0.5 else 1.1

func overlaps(t: Transform3D) -> bool:
	if not active or xf.basis.z.dot(t.basis.z) < 0.99:
		return false
	var r := inv * t.origin
	if absf(r.z) > 0.2:
		return false
	var lx := xf.basis.x; var ly := xf.basis.y
	var hx := absf(t.basis.x.dot(lx)) * HW + absf(t.basis.y.dot(lx)) * HH
	var hy := absf(t.basis.x.dot(ly)) * HW + absf(t.basis.y.dot(ly)) * HH
	return absf(r.x) < HW + hx - 0.02 and absf(r.y) < HH + hy - 0.02
