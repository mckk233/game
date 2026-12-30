extends SceneTree
# 截图：xvfb-run godot --path . -s tests/shot.gd -- 命令...
# start:关 warp:x hero:n wait:秒 page:名 tap:x,y shot:文件 step:机器人步数 fight pause
const Bot := preload("res://tests/bot.gd")
var m
func _init() -> void: run.call_deferred()
func run() -> void:
	if "rt:" in OS.get_cmdline_user_args(): Engine.max_fps = 60 # 多进程联机时按真实时间走
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await wait(0.6)
	m.cfg.all = true
	for a in OS.get_cmdline_user_args():
		if not ":" in a: continue
		var k := a.get_slice(":", 0)
		var v := a.substr(k.length() + 1)
		match k:
			"start":
				m.host_room()
				m.start(int(v) - 1)
				await wait(1.0)
				while m.loading: await process_frame
				m.world.god = true
			"card": m.hud.card = []
			"warp":
				var x := float(v)
				m.world.me.warp(Vector2(x, m.world.prof_at(x) + 0.2))
				await wait(0.5)
			"fix": # 镜头偏移和距离
				var q := v.split(",")
				(m.world if m.world else m.demo).view.fix = [Vector2(float(q[0]) + 2.0, float(q[1])), float(q[2])] if v != "0" else null
			"spawn":
				var q := v.split(",")
				m.world.spawn({"t": "foe", "k": q[0], "x": m.world.me.pos().x + float(q[1]), "y": m.world.me.pos().y + float(q[2]), "x0": 0, "x1": 999, "boss": q.size() > 3, "home": m.world.me.pos().y})
			"face": m.world.me.face = int(v)
			"hero": m.world.act(["sw", int(v)])
			"wait": await wait(float(v))
			"page": m.ui.go(v)
			"chap":
				m.ui.chap = int(v)
				m.ui.refresh()
			"act": m.world.act(str_to_var(v))
			"emo": m.emote(int(v))
			"add": # 假队友
				for i in [1, 2]:
					m.players[i] = {"name": ["阿飞", "小石头"][i - 1], "uid": str(i), "hero": i, "skills": [], "id": 0}
					if m.world:
						m._add_player(i)
						m.world.heroes[i].off = false
						m.world.heroes[i].net_p = m.world.me.pos() + Vector2(1.4 * i, 0)
			"hold": # 按住：名字,x,y
				var q := v.split(",")
				m.hud._down(int(q[0]), Vector2(float(q[1]), float(q[2])))
			"drag":
				var q := v.split(",")
				m.hud._drag(int(q[0]), Vector2(float(q[1]), float(q[2])))
			"up":
				var q := v.split(",")
				m.hud._up(int(q[0]), Vector2(float(q[1]), float(q[2])))
			"join":
				m.join(v)
				for i in 600:
					await process_frame
					if m.world and not m.loading: break
				print("joined ", m.online, " players ", m.players.size(), " rtt ", m.rtt(m.slot))
			"stat":
				RenderingServer.render_loop_enabled = true
				for i in 6: await process_frame
				var R := RenderingServer
				print("%s draw=%d prim=%d obj=%d vram=%.0fMB nodes=%d" % [v, R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), R.get_rendering_info(R.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), R.get_rendering_info(R.RENDERING_INFO_VIDEO_MEM_USED) / 1e6, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
			"fin": m.world.finish()
			"pau": m.pause()
			"ask": m.ui.ask("确定要离开房间吗？", [["离开", func(): pass], ["留下", func(): pass]])
			"cfg":
				m.cfg[v.get_slice(",", 0)] = str_to_var(v.get_slice(",", 1))
				m.ui.refresh()
			"q":
				m.cfg.q = int(v)
				m.apply_cfg()
			"bot":
				var b := Bot.new()
				m.hud.on = false
				b.w = m.world
				b.h = m.world.me
				b.tree = self
			"shot":
				RenderingServer.render_loop_enabled = true
				for i in 6: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("/tmp/claude-0/s/006597602237/scratchpad/shots/%s.png" % v)
				print("shot ", v)
	quit()
# 等待时不渲染，截图前才打开：依赖 --fixed-fps 60。以后若改用 GPU 粒子必须去掉这个开关
func wait(t: float) -> void:
	RenderingServer.render_loop_enabled = false
	for i in int(t * 60): await process_frame
