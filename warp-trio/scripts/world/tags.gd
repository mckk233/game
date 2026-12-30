class_name Tags
extends RefCounted
## 信号符号：按钮/接收器与受控设备显示同一个符号，代替连线
const G := "▲●■◆★♥♣♠①②③④⑤⑥⑦⑧⑨"
static var _f: Font

static func font() -> Font:
	if _f == null:
		_f = load("res://assets/font/ui.otf") if ResourceLoader.exists("res://assets/font/ui.otf") else ThemeDB.fallback_font
	return _f

static func leafs(w: World, e: SigExpr) -> Array:
	var out := []
	for n in e.names:
		var g = w.ent_by_id.get(n)
		var sub: Array = []
		if g and g.d.type == "gate":
			sub = leafs(w, SigExpr.new(g.d.expr))
		else:
			sub = [n]
		for s in sub:
			if not out.has(s): out.append(s)
	return out

static func glyph(w: World, sig: String) -> String:
	var i := 0
	for e in w.data.ents:
		if e.type in ["button", "pedestal", "catcher", "relay", "orb_catcher"]:
			if e.id == sig:
				return G[i % G.length()]
			i += 1
	return "?"
