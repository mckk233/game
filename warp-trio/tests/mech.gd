class_name Mech
extends RefCounted
## 机制单元测试
static func names() -> Array:
	return ["walk", "wall_portal", "fling", "floor_pop", "ceil_loop", "ramp", "cube_btn", "cube_portal", "fizz", "laser", "bridge", "funnel", "blue", "orange", "white", "plate", "turret", "orb", "platform", "pedestal", "ball", "holdportal", "crusher", "overlap", "cubeplate"]

const FLAT := """
WWWWWWWWWWWW
W..........W
W.A..a..b..W
W.B..c..d..W
W.C..e..f..W
W..........W
WWWWWWWWWWWW
"""
const FL := """
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
"""

static func base(h := 3) -> LevelData:
	var L := LevelData.new()
	L.title = "mech"
	L.map(0, 0, FL)
	L.map(1, h, FLAT)
	L.map(h + 1, h + 1, FL)
	return L

static func make(n: String) -> Array:
	var L := base()
	match n:
		"walk": return [L, ["A go a & B go d & C go e", "A jump", "wait A.y>2.8", "wait A.ground", "assert A@a"]]
		"wall_portal": return [L, ["A go a", "A p1 a.N 0 0 -2", "A p2 f.S 0 0 2", "A push N", "wait A@f 2.5", "A stop", "wait A.ground"]]
		"fling":
			L = base(6)
			return [L, ["A go a", "A p1 c.D", "A p2 b+4.E 4 0 0", "B go d & C go f", "B p1 f.D", "B p2 c+5.U", "A run c", "wait A@d 1.4", "A stop", "log"]]
		"floor_pop": return [L, ["A go a", "A p1 a.N 0 0 -2", "A p2 d.D", "A push N", "wait A@d 1.5", "wait A.y>2.3", "A stop", "wait 2", "log"]]
		"ceil_loop": return [L, ["B go d", "A go a", "A p1 c.D", "A p2 c+2.U", "A run c", "wait 4", "log", "assert A.y>1.0"]]
		"ramp":
			L.ramp("b", "W")
			return [L, ["A go a", "A p1 b.D 0 1 0", "A p2 a.N 0 0 -2", "wait 0.3", "log", "A push N", "wait 0.6", "A stop", "log", "wait A.ground"]]
		"cube_btn":
			L.obj("o1", "a"); L.button("b1", "f")
			return [L, ["wait 0.5", "A go a -1.5 0", "A grab o1", "A put f", "wait b1", "wait 1", "assert b1"]]
		"cube_portal":
			L.obj("o1", "a"); L.button("b1", "f")
			return [L, ["wait 0.5", "B go c", "B p1 a.D", "B p2 f+2.U", "wait b1", "wait 1", "assert b1", "log"]]
		"fizz":
			L.obj("o1", "a"); L.field("fizz", "f", "x")
			return [L, ["wait 0.3", "A go a -1.5 0", "A p1 a.N 0 0 -2", "A p2 a.S 0 0 6", "A grab o1", "A go e", "A go f 2 0", "wait 2", "log", "assert o1@a"]]
		"laser":
			L.laser("l1", Vector3i(1, 1, 2), "E"); L.obj("o1", "c", "prism"); L.catcher("c1", Vector3i(5, 1, 5), "N"); L.relay("r1", Vector3i(5, 1, 4))
			return [L, ["wait 0.3", "log", "A go c -1.5 0", "A grab o1", "A go b 0 -2", "A put a S", "wait 0.2", "log", "wait c1", "assert r1"]]
		"bridge":
			L.bridge("br", Vector3i(1, 2, 3), "E")
			return [L, ["wait 0.3", "A go a", "A p1 d.E 4 2 0", "A p2 a.N 0 0 -2", "wait 0.3", "log", "A go a 0 1", "A push N", "wait A.y>4", "A stop", "wait 1", "log", "assert A.y>4"]]
		"funnel":
			L.funnel("fn", Vector3i(5, 1, 3), "U", "", "")
			L.obj("o1", "b")
			return [L, ["A run c", "wait A.y>5", "wait 1", "log", "A push E", "wait A.ground", "A stop", "wait 0.3", "B go b -1.5 0", "B grab o1", "B put c", "wait 2", "log"]]
		"blue":
			L = base(6)
			L.gel("g", "c+5", "blue")
			return [L, ["wait 3", "A go a 0 -1", "A go c -1.5 0", "A run c", "A jump", "A stop", "wait A.y>5.0", "log", "wait 6", "log", "assert A.ground"]]
		"orange":
			L.gel("g", "c+2", "orange"); L.gel("g2", "d+2", "orange")
			return [L, ["wait 4", "A go B", "A run d", "wait 0.2", "log", "A stop"]]
		"white":
			for x in range(1, 11): L.paint("B", "D", Vector3i(x, 1, 1), Vector3i(x, 1, 5))
			L.gel("g", "c+2", "white")
			return [L, ["wait 3", "A go a -2 0", "A p1 c.D", "log"]]
		"plate":
			L.plate("a", "d", 2.0)
			return [L, ["A run a", "wait A@d 0.4", "A stop", "wait A.ground", "log"]]
		"turret":
			L.obj("t1", "d", "turret", {"yaw": 90.0})
			return [L, ["wait 1", "A go c", "wait A.dead", "wait A.alive", "B go d 0 -3", "B p1 d.D", "B p2 a.N 0 0 -2", "wait 2", "log"]]
		"orb":
			L.launcher("la", Vector3i(1, 1, 3), "E"); L.orb_catcher("oc", Vector3i(5, 1, 5), "N")
			return [L, ["A go b 0 -1", "wait 1", "A p1 Vector", ] if false else ["B go e 3 0 & A go b 0 -1", "A p1 d.E 4 0 0", "A p2 a.N 0 0 -2", "wait oc", "log"]]
		"platform":
			L.button("b1", "b"); L.platform("pf", "c", "c+1", "b1")
			return [L, ["A go c", "wait 0.5", "B go b", "wait A.y>3.8", "log", "B go d", "wait A.y<2.3"]]
		"pedestal":
			L.pedestal("p1", "a", 2.0); L.door("d1", "d", "x", "p1")
			return [L, ["A go a -1.5 0", "A use p1", "wait p1", "wait !p1", "log"]]
		"ball":
			L.obj("o1", "a", "ball"); L.button("b1", "f", "ball"); L.button("b2", "d", "cube")
			return [L, ["wait 0.5", "A go a -1.5 0", "A grab o1", "A put d", "wait 1", "assert !b2", "A grab o1", "A put f", "wait b1", "wait 2", "assert b1"]]
		"holdportal":
			L.obj("o1", "a")
			return [L, ["wait 0.5", "A go a -1.5 0", "A p1 a.N 0 0 -2", "A p2 f.S 0 0 2", "A grab o1", "A go a", "A yaw 0", "A go a 0 -1.8", "wait 0.3", "log", "A push N", "wait A@f 2.5", "A stop", "wait 0.3", "log", "A drop"]]
		"crusher":
			L.crusher("cr", "c", "", {"drop": 3})
			return [L, ["A go c", "wait A.dead", "wait A.alive"]]
		"overlap":
			return [L, ["A go a", "A p1 a.N 0 0 -2", "B go c", "B p1 a.N 2 0 -2", "log"]]
		"cubeplate":
			L.obj("o1", "a"); L.plate("a", "f", 2.0); L.button("b1", "f")
			return [L, ["wait b1", "wait 1", "log", "assert b1"]]
	return [L, []]
