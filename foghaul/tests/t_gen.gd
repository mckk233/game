extends SceneTree
func _init():
	var bad := 0; var data = load("res://scripts/data.gd")
	var all := []
	for s in Modules.COMMON: all.append(["common", s])
	for k in Modules.SPECIAL: for s in Modules.SPECIAL[k]: all.append([k, s])
	for s in Modules.SCALE: all.append(["scale", s])
	for e in all:
		var rw := Modules.rows(e[1])
		if rw.size() != 12: print("ROWS ", e[0], rw.size(), " ", e[1].left(40)); bad += 1
		for x in rw: if x.length() != 12: print("LEN ", e[0], " '", x, "'", e[1].left(30)); bad += 1
	print("templates=", all.size(), " bad=", bad)
	var n := 0; var t0 := Time.get_ticks_msec()
	for th in data.THEMES:
		for sd in 60:
			var nc := 7 + sd % 11; var ns := 1 + sd % 4
			var g := LevelGen.new().generate(sd * 77 + 5, th, nc, ns); n += 1
			var g2 := LevelGen.new().generate(sd * 77 + 5, th, nc, ns)
			if g.t != g2.t or g.hc != g2.hc or g.spots != g2.spots: print("NONDET"); bad += 1
			if g.scales.size() != ns: print("SCALES ", th.id, " ", sd, " ", g.scales.size(), "/", ns); bad += 1
			# 连通：渡船→每个秤台/货点(邻格)
			var st := Vector2i(int(g.ferry.x), int(g.ferry.z)); var seen := {st: true}; var q := [st]
			while q.size():
				var c: Vector2i = q.pop_back()
				for d in LevelGen.DIRS:
					var b: Vector2i = c + d
					if not seen.has(b) and g.walkable(g.at(b.x, b.y)): seen[b] = true; q.append(b)
			for i in g.cells.size():
				var c: Dictionary = g.cells[i]
				for di in 4:
					if c.doors[di]:
						var o: Vector2i = [Vector2i(6,1),Vector2i(12,6),Vector2i(6,12),Vector2i(1,6)][di] + Vector2i(c.x*13, c.z*13)
						if not seen.has(o): print("UNREACH ", th.id, " cell ", i, " door ", di); bad += 1
			for s in g.scales: if not seen.has(Vector2i(int(s.x), int(s.z))): print("UNREACH scale"); bad += 1
			for s in g.spots:
				var p := Vector2i(int(s.p.x), int(s.p.z)); var ok := seen.has(p)
				for d in LevelGen.DIRS: ok = ok or seen.has(p + d)
				if not ok: print("UNREACH spot ", th.id, " ", char(g.at(p.x,p.y)), " cell type ", g.cells[s.cell].type); bad += 1
			if sd == 0: print(th.id, " cells ", g.cells.size(), " spots ", g.spots.size(), " lamps ", g.lamps.size(), " doors ", g.doors.size())
	print("levels=", n, " bad=", bad, " ms=", Time.get_ticks_msec() - t0); quit(1 if bad else 0)
