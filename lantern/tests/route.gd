extends "res://tests/campaign.gd"
func _init():
	for sd in [11, 2024]:
		s = S.new(); s.setup(sd); for k in 3: s.add_crew(k, "u%d" % k, "c%d" % k)
		s.P.main = 11; s.P.up.hull = 1; s.hull = 130; s.P.coins = 0; s.P.last = 2; s.docked = 2; var t = s.dock_xf(2); s.pos = t.origin; s.yaw = t.basis.get_euler().y
		s.act(0, "undock", 0); s.act(0, "seat", 0)
		var tgt = s.dock_xf(4).origin
		var src := {}; var T0 = s.time; var last = s.hull; var trace := []
		while s.time - T0 < 300 and s.docked < 0:
			# 复用自动驾驶的一小步
			var before = s.hull
			var bump = s.bump_cd
			go(tgt, 32.0, DT * 0.5)
			if s.hull < before - 0.05:
				var c := "bump" if s.bump_cd > bump else "mob"
				if c == "mob":
					var bd := 1e9
					for m in s.mobs.values():
						var d: float = m.p.distance_to(s.pos)
						if d < bd: bd = d; c = "%s" % D.MOB[m.t].n
				src[c] = src.get(c, 0.0) + before - s.hull
			if int(s.time) % 15 == 0 and int(s.time) != int(s.time - DT): trace.append("%d:%d,%d/m%d/v%.0f/a%d" % [s.time - T0, s.pos.x, s.pos.z, s.mobs.size(), s.speed, s.ammo])
		print("seed ", sd, " t ", int(s.time - T0), " hull ", int(s.hull), " src ", src, " cond ", s.cond, " fuel ", int(s.fuel), "\n  ", trace)
	quit()
