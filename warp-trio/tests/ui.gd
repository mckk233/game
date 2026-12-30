extends Node
## 界面截图: -- page=home|join|lobby|levels|settings|help|hud|pause|hint|done out=/tmp/x [lv=1] [steps=N]
var o := {}
var m
var n := 0
var bot: Bot
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.save_off = true; Settings.player_name = "小折"; Net.my_name = "小折"
	m = load("res://main.tscn").instantiate(); m.name = "Main"
	get_tree().root.add_child.call_deferred(m)
func _process(_d: float) -> void:
	n += 1
	# 只画最后几帧以加快截图(需配合 --fixed-fps；若游戏加入 GPU 粒子则须去掉)
	var last := 90 if o.get("page") == "done" else 20
	RenderingServer.render_loop_enabled = n > last - 6
	if n < 3: return
	if n == 3:
		var p: String = o.get("page", "home")
		if p == "lobby": m._host()
		elif p == "levels": Settings.unlocked = 9; m._solo(); m.menu.show_page("levels")
		elif p in ["hud", "pause", "hint", "done", "psettings", "plevels", "chat"]:
			m._solo()
			m.g.start(int(o.get("lv", "1")) - 1)
			m.hud.touch = true
			m.hud.process_mode = Node.PROCESS_MODE_DISABLED   # 机器人走步时不让 HUD 抢输入
			Net.ctrl = [1, 1, 1]; m.g._own()
			bot = Bot.new(m.g, Solutions.get_steps(int(o.get("lv", "1")) - 1))
		else: m.menu.show_page(p)
	if bot and bot.i < int(o.get("steps", "0")) and not bot.done():
		if bot.fail == "": n = 4; return
		print("机器人失败: ", bot.fail)
	if n == 5 and bot:
		m.hud.process_mode = Node.PROCESS_MODE_INHERIT
		if o.has("trio"):
			Net.roster = {1: {"name": "小折", "uid": "", "ch": 0}, 2: {"name": "阿光", "uid": "", "ch": 1}, 3: {"name": "小门", "uid": "", "ch": 2}}; Net.ctrl = [1, 2, 3]
		else: Net.ctrl = [1, 0, 0]
		m.g._own(); m.st.refresh_self()
		if not o.has("card"): m.hud.card_t = 0.0
		m.hud.release_all()
		match o.page:
			"pause": m._pause()
			"psettings": m._pause_settings()
			"plevels": m._pause_levels()
			"hint": m.hud.hint_n = 2; m.hud._open_hint()
			"chat": m.hud._open_chat()
			"done": m.g._on_finish()
	if n == last:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(o.get("out", "/tmp/ui") + ".png")
		get_tree().quit()

func _physics_process(dt: float) -> void:
	if bot and n < 5 and bot.fail == "" and bot.i < int(o.get("steps", "0")) and not bot.done(): bot.tick(dt)
