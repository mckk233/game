extends Node
## 三进程联机测试: role=host|join port=N ip=127.0.0.1:N id=1 levels=1,2 [quit=步号] [v]
var o := {}
var m
var bot: Bot
var q: Array = []
var at := {}                 # peer -> 已完成的步号
var n := 0
var over := 0.0
var fail := ""
var t0 := 0
var lv := -1
var verbose := false
var maxerr := 0.0
var from := -1

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "v": verbose = true
		if a.contains("="): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	for x in o.get("levels", "1").split(","): q.append(int(x) - 1)
	t0 = Time.get_ticks_msec()
	m = load("res://main.tscn").instantiate(); m.name = "Main"
	get_tree().root.add_child.call_deferred(m)
	Settings.save_off = true; Settings.sfx = 0.0; Settings.music = 0.0
	Net.uid = "test" + o.get("id", "0"); Net.my_name = "P" + o.get("id", "0")
	if o.has("port"): Net.port = int(o.port)
	Net.lost.connect(func(s): say("LOST " + s)); Net.failed.connect(func(s): say("FAILED " + s); get_tree().quit(3))
	Net.peer_ready.connect(func(id): if bot: _where.rpc_id(id, bot.i))
	Net.joined.connect(func(): say("joined"))

func say(s: String) -> void: print("[%s %5.1f] %s" % [o.get("id", "0"), (Time.get_ticks_msec() - t0) / 1000.0, s])

func _process(_d: float) -> void:
	n += 1
	if n == 3:
		if o.role == "host":
			m._host(); say("host")
		else: m._join(o.ip)
	if n > 3 and m.g and not m.g.level_loaded.is_connected(_loaded): m.g.level_loaded.connect(_loaded)
	if m.hud: m.hud.process_mode = Node.PROCESS_MODE_DISABLED
	if o.role == "host" and lv < 0 and Net.humans() == 3 and m.over == null:
		if q.is_empty(): say("ALL DONE"); lv = 99; await get_tree().create_timer(1.0).timeout; _bye.rpc(); await get_tree().create_timer(0.5).timeout; get_tree().quit(0); return
		at = {}; lv = q.pop_front(); m._start(lv)

func _loaded(i: int) -> void:
	bot = Bot.new(m.g, Solutions.get_steps(i)); bot.log_on = verbose and o.role == "host"
	bot.mine = func(c): return Net.ctrl[c] == Net.me()
	bot.gate = _gate
	if from >= 0: bot.i = from; from = -1; say("续关 从第 %d 步, 角色 %d 位置 %s" % [bot.i, Net.my_char(), m.g.me().global_position])
	over = 0.0; sent = -1
	if o.role != "host": lv = i

var sent := -1
func _gate(i: int) -> bool:
	if sent != i: sent = i; at[Net.me()] = i; _at.rpc(i)
	var c := 0
	for p in at: if at[p] >= i and p in Net.ctrl: c += 1
	return c >= 3

@rpc("any_peer", "reliable")
func _at(i: int) -> void: at[multiplayer.get_remote_sender_id()] = i
@rpc("authority", "reliable")
func _where(i: int) -> void:
	from = i
	if bot: bot.i = i; bot.t = 0.0; from = -1; say("回到第 %d 步" % i)
@rpc("authority", "reliable")
func _bye() -> void: say("bye"); get_tree().quit(0)

func _physics_process(dt: float) -> void:
	if bot == null or m.g == null or m.g.w == null: return
	bot.tick(dt)
	if o.has("quit") and bot.i >= int(o.quit): say("模拟掉线退出 @%d" % bot.i); OS.kill(OS.get_process_id())
	if bot.fail != "":
		say("FAIL L%d %s" % [m.g.level + 1, bot.fail]); bot._do("log", 0); get_tree().quit(1); bot = null; return
	if m.g.finished:
		over += dt
		if over > 1.5:
			say("PASS L%d %s 用时 %.1f 延迟 %d ms 死亡 %d" % [m.g.level + 1, m.g.w.data.title, m.g.elapsed, Net.ping_ms, m.g.w.stats.deaths])
			bot = null
			if o.role == "host": lv = -1; m._cover_off()
