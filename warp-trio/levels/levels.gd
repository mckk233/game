class_name Levels
extends RefCounted
static var override: LevelData = null
static var _all: Array = []

static func count() -> int: return list().size()

static func list() -> Array:
	if _all.is_empty():
		_all = [
			Ch1.l1, Ch1.l2, Ch1.l3, Ch1.l4, Ch1.l5,
			Ch2.l1, Ch2.l2, Ch2.l3, Ch2.l4, Ch2.l5,
			Ch3.l1, Ch3.l2, Ch3.l3, Ch3.l4,
			Ch4.l1, Ch4.l2, Ch4.l3,
			Ch5.l1, Ch5.l2, Ch5.l3,
			Ch6.l1, Ch6.l2, Ch6.l3, Ch6.l4,
			Ch7.l1, Ch7.l2, Ch7.l3,
			Ch8.l1, Ch8.l2, Ch8.l3, Ch8.l4, Ch8.l5,
		]
	return _all

static func make(i: int) -> LevelData:
	if override: return override
	var d := LevelData.new()
	d.index = i
	list()[i].call(d)
	return d
