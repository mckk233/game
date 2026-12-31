class_name Menu
extends Control
var game: Game
var hud: Hud
var status: Label
var body: Control
var bg: Node3D
var rooms: VBoxContainer
var foundm := {}
var folk := []
var bt := 0.0
func setup(g: Game, h: Hud) -> Menu:
	game = g
	hud = h
	theme = UI.theme(g.font)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	g.phase_changed.connect(_vis)
	Net.left.connect(func(r): say(r))
	Net.found.connect(_found)
	_backdrop()
	main()
	_vis()
	return self
func _vis() -> void:
	visible = game.phase == "menu"
	bg.visible = visible
	if visible:
		game.speccam.make_current()
		game.speccam.position = Vector3(1.1, 1.5, 4.2)
		game.speccam.rotation = Vector3(-.06, .12, 0)
		game.env.background_color = Color("0c161c")
		game.env.fog_light_color = Color("14242c")
		game.env.fog_depth_end = 16
		game.env.fog_depth_begin = 3
		game.env.ambient_light_color = Color("406070")
		game.env.ambient_light_energy = .5
		Sfx.music("music_menu")
		Sfx.amb("amb_sea")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		main()
func _backdrop() -> void:
	bg = Node3D.new()
	game.add_child(bg)
	for i in 3:
		var l := Player.lantern(Data.PCOL[i])
		l.root.position = Vector3(1.0 + i * 1.05, 0, [-.2, .5, -.6][i])
		l.yaw = PI + [.3, 0, -.4][i]
		bg.add_child(l.root)
		folk.append(l)
		var o := OmniLight3D.new()
		o.light_color = Data.PCOL[i].lerp(Color("ffd8a0"), .4)
		o.omni_range = 5
		o.light_energy = 1.6
		o.position = l.root.position + Vector3(0, 1.4, .3)
		bg.add_child(o)
	var r := MK.inst(Data.LOOT.raft[7], "raft")
	r.position = Vector3(3.3, .35, 1.1)
	r.rotation.y = 1.0
	bg.add_child(r)
	for q in [["vase", V(3.1, .7, 1.2)], ["lion", V(4.3, .55, -.9)], ["clockt", V(3.5, .65, .9)], ["chest", V(-.2, .25, -1.4)]]:
		var m := MK.inst(Data.LOOT[q[0]][7], q[0])
		m.position = q[1]
		bg.add_child(m)
	var fl := MK.inst([["b", Vector3(0, -.05, 0), Vector3(30, .1, 30), "3a3026"]], "menufl")
	bg.add_child(fl)
	for i in 26:
		var pl := MK.inst([["b", Vector3(0, 0, 0), Vector3(.03, .012, 16), "1a1410"]], "menupl")
		pl.position = Vector3(-7 + i * .6, .004, 0)
		bg.add_child(pl)
	for i in 6:
		var po := MK.inst([["c", Vector3(0, 1.5, 0), .12, .14, 3.4, "4a3626"], ["s", Vector3(0, 3.0, .3), Vector3(.2, .25, .2), "ff9a3c40"]], "menupo")
		po.position = Vector3(-6 + i * 2.6, 0, -4.5 - (i % 2))
		bg.add_child(po)
static func V(a, b, c) -> Vector3:
	return Vector3(a, b, c)
func _process(dt: float) -> void:
	if not visible:
		return
	bt += dt
	for i in 3:
		Player.pose(folk[i], dt, folk[i].yaw + sin(bt * .5 + i * 2) * .3, sin(bt * .7 + i) * .15, 0, false, false, i == 1, false)
func clear(w := 520.0) -> VBoxContainer:
	if body:
		body.queue_free()
	var v := UI.vb([], 12)
	body = v
	v.position = Vector2(70, 34)
	v.custom_minimum_size = Vector2(w, 0)
	v.size = Vector2(w, 0)
	add_child(v)
	return v
func _stat(v: Control) -> void:
	status = UI.lab(last, 19, UI.LAMP, true)
	v.add_child(status)
var last := ""
func say(s: String) -> void:
	last = s
	if status and is_instance_valid(status):
		status.text = s
func main() -> void:
	var v := clear(470)
	v.add_child(UI.lab("雾港夜捞", 72, UI.LAMP))
	v.add_child(UI.lab("三盏灯笼，一条渡船，赶在涨潮前把货搬完", 20, UI.PAPER))
	var ne := LineEdit.new()
	ne.text = Store.s.name
	ne.max_length = 8
	ne.custom_minimum_size = Vector2(230, 54)
	ne.text_changed.connect(func(t): Store.s.name = t if t.strip_edges() != "" else "无名"; Store.save())
	v.add_child(UI.hb([UI.lab("名字"), UI.ex(ne)]))
	v.add_child(UI.btn("开房（我当房主）", func(): saves(true), true, 64, 25))
	v.add_child(UI.btn("加入队友的房间", joinp, false, 64, 25))
	v.add_child(UI.btn("单人练手", func(): saves(false)))
	v.add_child(UI.hb([UI.ex(UI.btn("设置", func(): hud.settings())), UI.ex(UI.btn("玩法图鉴", func(): hud.book()))]))
	_stat(v)
func saves(online: bool) -> void:
	last = ""
	var v := clear(640)
	v.add_child(UI.lab("选择航海日志", 38, UI.LAMP))
	for i in 3:
		var d := Store.load_run(i)
		var has := d.size() > 0
		var t := "日志 %d　空白" % (i + 1)
		if has:
			t = "日志 %d　第 %d 夜　%d 文　%s" % [i + 1, int(d.run.level), int(d.run.money), d.get("date", "")]
		var h := UI.hb([UI.ex(UI.btn(t, func(): _go(online, i, true), has, 68))])
		if has:
			var x := UI.btn("删除", func(): pass, false, 68)
			x.custom_minimum_size.x = 120
			x.pressed.connect(_delrun.bind(x, i, online))
			h.add_child(x)
		v.add_child(h)
	v.add_child(UI.lab("三人升级和公账都存在房主手机上，下次由同一个人开房即可继续。", 18, UI.MUTE, true))
	v.add_child(UI.btn("返回", main))
	_stat(v)
func _go(online: bool, slot: int, cont: bool) -> void:
	if online:
		var e := Net.create()
		if e != "":
			say(e)
			return
	else:
		Net.close()
	game.host_new(slot, cont)
func joinp() -> void:
	last = ""
	foundm = {}
	var v := clear(620)
	v.add_child(UI.lab("加入房间", 38, UI.LAMP))
	v.add_child(UI.lab("先在三台手机上都打开贝锐蒲公英并确认组网在线，再填房主的虚拟 IP。同一个 Wi-Fi 下填局域网 IP 也行。", 18, UI.MUTE, true))
	var ip := LineEdit.new()
	ip.placeholder_text = "例如 172.16.0.12"
	ip.text = Store.s.ips[0] if Store.s.ips.size() else ""
	ip.custom_minimum_size.y = 60
	ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	var jb := UI.btn("连接", func(): conn(ip.text), true, 60)
	jb.custom_minimum_size.x = 140
	v.add_child(UI.hb([UI.ex(ip), jb]))
	if Store.s.ips.size():
		var h := UI.hb([UI.lab("最近", 18, UI.MUTE)])
		for q in Store.s.ips.slice(0, 3):
			h.add_child(UI.btn(q, func(): ip.text = q; conn(q), false, 48, 18))
		v.add_child(h)
	rooms = UI.vb()
	v.add_child(UI.btn("自动搜索房间", func(): say("搜索中…"); foundm = {}; Net.scan(); get_tree().create_timer(9).timeout.connect(func(): if foundm.is_empty() and last == "搜索中…": say("没搜到。请直接填写房主的虚拟 IP"))))
	v.add_child(rooms)
	v.add_child(UI.btn("返回", func(): Net.cancel(); main()))
	_stat(v)
func _found(d: Dictionary) -> void:
	if foundm.has(d.ip) or not is_instance_valid(rooms):
		return
	foundm[d.ip] = 1
	say("找到房间，点一下加入")
	rooms.add_child(UI.btn("%s 的房间　第%d夜　%d/3人　%s" % [d.name, int(d.level), int(d.n), d.ip], func(): conn(d.ip), true))
func conn(ip: String) -> void:
	ip = ip.strip_edges().replace("。", ".").replace("：", ":")
	var port := Data.PORT
	if ":" in ip and ip.count(":") == 1:
		port = int(ip.get_slice(":", 1))
		ip = ip.get_slice(":", 0)
	if not ip.is_valid_ip_address() and not "." in ip:
		say("请填写正确的 IP 地址")
		return
	say("正在连接 %s …" % ip)
	var e := Net.join(ip, port)
	if e != "":
		say(e)

func _delrun(x: Button, i: int, online: bool) -> void:
	if x.text == "确认？":
		Store.del_run(i)
		saves(online)
	else:
		x.text = "确认？"
