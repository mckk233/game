class_name EGate
extends Ent
## 逻辑门 latch 锁存 / hold 断开延时 / delay 接通延时
var ex: SigExpr
var t_on := 0.0
var t_off := 1e9

func setup() -> void:
	w.reg_sig(id); ex = expr()

func tick(dt: float) -> void:
	if not w.authority: return
	if w.sig[id] and d.get("latch", false): return
	if ex.eval(w.sig):
		t_on += dt; t_off = 0.0
	else:
		t_on = 0.0; t_off += dt
	w.set_sig(id, (t_on > d.get("delay", 0.0)) or (t_on == 0.0 and w.sig[id] and t_off < d.get("hold", 0.0)))
