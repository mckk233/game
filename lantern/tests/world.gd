extends SceneTree
func _init():
	var W = load("res://src/world.gd")
	for sd in [1, 777, 4242]:
		var t0 := Time.get_ticks_msec()
		var w = W.new(sd)
		var t1 := Time.get_ticks_msec()
		var kn := {}
		for n in w.nodes: kn[n.k + ":" + n.it] = kn.get(n.k + ":" + n.it, 0) + 1
		print("seed ", sd, " gen ", t1 - t0, "ms poi ", w.poi.size(), " nodes ", w.nodes.size(), " ", kn)
		var c0 := Time.get_ticks_usec(); w.chunk(Vector2i(3, 3)); print("  chunk us ", Time.get_ticks_usec() - c0)
		# 站点停靠位必须离地、船头船尾不碰建筑
		for i in w.kinds.st:
			var q = w.poi[i]
			var x := Transform3D(Basis(Vector3.UP, q.dyaw), q.dock)
			var bad := []
			for z in [-10.5, -5.0, 0.0, 5.0, 9.5]:
				var p: Vector3 = x * Vector3(0, 1.4, z)
				if w.h(p.x, p.z) + 3.3 > p.y: bad.append("ground")
				if w.push(p, 3.2).distance_to(p) > 0.3: bad.append("box %.1f" % w.push(p, 3.2).distance_to(p))
			print("  dock ", q.n, " depth ", int(200 - q.dock.y), " bad ", bad, " hatch->arm ", (x * Vector3(4.6, 1.2, 1.5)).distance_to(q.p + Vector3(0, 22, 0)))
		# 大洞能开船通过，小洞能游过
		for i in w.kinds.cave:
			var q = w.poi[i]
			var rr: float = 3.3 if q.big else 1.0
			var mn := 99.0
			var u := -90.0
			var lids := 0
			while u <= 90:
				var par = w.cave_par(q, u); var c = w.cave_xz(q, u, par.x)
				var g = w.h(c.x, c.y); var l = w.lid(c.x, c.y)
				if l.x < 1e5: mn = minf(mn, l.x - g); lids += 1
				u += 2.0
			print("  cave ", q.n, " big ", q.big, " clearance ", snappedf(mn, 0.1), " lid len ", lids * 2, " need ", rr * 2)
		var under := 0
		for i in w.nodes.size():
			var p = w.np(i)
			if p.y < w.h(p.x, p.z) - 1.5: under += 1
		print("  buried nodes ", under, " depth range ", w.poi.map(func(q): return int(200 - q.lv)).min(), "-", w.poi.map(func(q): return int(200 - q.lv)).max())
	quit()
