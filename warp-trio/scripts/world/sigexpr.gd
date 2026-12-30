class_name SigExpr
extends RefCounted
## 信号布尔表达式: & | ! ( )
var _t: Array = []
var _i := 0
var _tree
var names: Array[String] = []
var empty := true

func _init(s: String) -> void:
	var rx := RegEx.create_from_string("[A-Za-z0-9_]+|[&|!()]")
	for m in rx.search_all(s):
		_t.append(m.get_string())
	empty = _t.is_empty()
	if not empty:
		_tree = _or()

func _or():
	var a = _and()
	while _i < _t.size() and _t[_i] == "|":
		_i += 1
		a = ["|", a, _and()]
	return a

func _and():
	var a = _not()
	while _i < _t.size() and _t[_i] == "&":
		_i += 1
		a = ["&", a, _not()]
	return a

func _not():
	var t: String = _t[_i]
	_i += 1
	if t == "!":
		return ["!", _not()]
	if t == "(":
		var a = _or()
		_i += 1
		return a
	if not names.has(t):
		names.append(t)
	return t

func eval(sig: Dictionary, default := true) -> bool:
	return default if empty else _ev(_tree, sig)

func _ev(n, sig: Dictionary) -> bool:
	if n is String:
		return sig.get(n, false)
	match n[0]:
		"!": return not _ev(n[1], sig)
		"&": return _ev(n[1], sig) and _ev(n[2], sig)
		_: return _ev(n[1], sig) or _ev(n[2], sig)
