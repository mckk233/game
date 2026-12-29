extends Control
# 所有窗口：背包、货舱、制作、交易、委托、船坞、拖航、任务、海图、反应炉、暂停
const D := preload("res://src/data.gd")
const Q := preload("res://src/quest.gd")
const Icons := preload("res://src/icons.gd")
const AMB := Color("ffc46b")
const SEA := Color("6fe3cf")
var m
var kind := ""
var tab := 0
var seen := -1
var list: VBoxContainer
var scroll: ScrollContainer
var head: Label
var tabs: HBoxContainer
var body: PanelContainer
var map_c: Control
var live: Label
var map_tex: ImageTexture
var tick := 0.0
var mode := 0
const TI := {"bag": "背包与装备", "hold": "货舱柜", "craft": "工作台", "shop": "交易台", "board": "委托板", "yard": "船坞工程台", "tow": "拖航调度", "log": "任务与目标", "map": "声呐与航线", "react": "反应炉", "menu": "菜单"}

class Ico extends Control:
	var n := "gear"
	var col := Color.WHITE
	func _draw() -> void:
		draw_circle(size / 2, size.x * 0.5, Color(0, 0, 0, 0.35))
		Icons.draw(self, n, size / 2, size.x * 0.32, col)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	body = PanelContainer.new()
	body.anchor_left = 0.5
	body.anchor_right = 0.5
	body.anchor_top = 0.5
	body.anchor_bottom = 0.5
	body.offset_left = -520
	body.offset_right = 520
	body.offset_top = -330
	body.offset_bottom = 330
	body.add_theme_stylebox_override("panel", sb(Color(0.03, 0.07, 0.13, 0.96), AMB, 2, 14))
	add_child(body)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	body.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	head = Label.new()
	head.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", AMB)
	top.add_child(head)
	btn(top, "关闭", close, true, 110)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	live = Label.new()
	live.add_theme_font_size_override("font_size", 19)
	live.add_theme_color_override("font_color", SEA)
	live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(live)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	map_c = Control.new()
	map_c.size_flags_vertical = SIZE_EXPAND_FILL
	map_c.size_flags_horizontal = SIZE_EXPAND_FILL
	map_c.draw.connect(_map_draw)
	map_c.gui_input.connect(_map_in)
	v.add_child(map_c)

static func sb(bg: Color, bd: Color, w := 0, r := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(w)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(10 if w > 1 else 6)
	return s
func btn(p: Control, s: String, f: Callable, on := true, w := 92.0) -> Button:
	var b := Button.new()
	b.text = s
	b.disabled = not on
	b.custom_minimum_size = Vector2(w, 46)
	b.focus_mode = FOCUS_NONE
	b.mouse_filter = MOUSE_FILTER_PASS
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", sb(Color("1d4450"), SEA, 1))
	b.add_theme_stylebox_override("hover", sb(Color("1d4450"), SEA, 1))
	b.add_theme_stylebox_override("pressed", sb(Color("b5803a"), AMB, 1))
	b.add_theme_stylebox_override("disabled", sb(Color("18242c"), Color("33444c"), 1))
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.pressed.connect(f)
	p.add_child(b)
	return b

func open(k: String) -> void:
	kind = k
	tab = 0
	visible = true
	scroll.scroll_vertical = 0
	m.hud.reset()
	rebuild()
func close() -> void:
	visible = false
	kind = ""

func _process(dt: float) -> void:
	if not visible: return
	if not m.playing or (kind in ["shop", "board", "yard", "tow"] and m.sim.docked < 0): close(); return
	tick += dt
	if kind == "map" and tab == 0:
		map_c.queue_redraw()
		if mode != m.sim.sonar:
			mode = m.sim.sonar
			rebuild()
	if seen != m.sim.ver: rebuild()
	elif tick > 0.25:
		tick = 0.0
		_live()
		if kind == "map" and tab == 1: map_c.queue_redraw()

func _live() -> void:
	var s = m.sim
	var t := ""
	match kind:
		"react": t = "功率 %d%%   炉温 %d 度（超过 100 会损坏）   燃料 %d   供电 %d%%   燃料棒 %d 根" % [roundi(s.output * 100), int(s.temp), ceili(s.fuel), int(s.ratio * 100), s.total(m.my_slot, "fuel")]
		"shop", "board", "yard", "tow": t = "灯币 %d    船队 %d 级    货舱 %d/%d" % [s.P.coins, s.level(), s.load_n(), s.cap()]
		"hold", "craft": t = "货舱 %d/%d    船队 %d 级    材料先扣货舱，再扣背包" % [s.load_n(), s.cap(), s.level()]
		"bag": t = "灯币 %d    点击物品右侧按钮操作；材料回船会自动入库" % s.P.coins
		"map": t = "%s，深度 %d 米，耐压 %d 米" % [D.BIO[s.w.biome(s.pos.x, s.pos.z)].n, int(200 - s.pos.y), int(s.crush())]
		"log": t = "船队 %d 级，经验 %d，距下一级还差 %d" % [s.level(), int(s.P.xp), int(90 * s.level() * s.level() - s.P.xp)]
	live.text = t
	live.visible = t != ""

func set_tabs(a: Array) -> void:
	for c in tabs.get_children(): c.queue_free()
	for i in a.size():
		var b := btn(tabs, a[i], func(): tab = i; scroll.scroll_vertical = 0; rebuild(), true, 130)
		if i == tab: b.add_theme_stylebox_override("normal", sb(Color("7a5528"), AMB, 1))
func row(ic: String, col: Color, t: String, d: String, bs := []) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", sb(Color(1, 1, 1, 0.05), Color.TRANSPARENT))
	list.add_child(p)
	var h := HBoxContainer.new()
	h.mouse_filter = MOUSE_FILTER_PASS
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	if ic != "":
		var i := Ico.new()
		i.n = ic
		i.col = col
		i.custom_minimum_size = Vector2(44, 44)
		i.size_flags_vertical = SIZE_SHRINK_CENTER
		i.mouse_filter = MOUSE_FILTER_PASS
		h.add_child(i)
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_PASS
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	for q in [[t, 20, col], [d, 16, Color(1, 1, 1, 0.78)]]:
		if q[0] == "": continue
		var l := Label.new()
		l.text = q[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", q[1])
		l.add_theme_color_override("font_color", q[2])
		v.add_child(l)
	for b in bs: btn(h, b[0], b[1], b[2] if b.size() > 2 else true, b[3] if b.size() > 3 else 92.0)
func title(s: String) -> void:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", AMB)
	list.add_child(l)
func mats(d: Dictionary) -> String:
	var a := []
	for k in d: a.append("%s %d/%d" % [D.IT[k].n, m.sim.total(m.my_slot, k), d[k]])
	return "，".join(a)
func can(d: Dictionary) -> bool:
	for k in d:
		if m.sim.total(m.my_slot, k) < d[k]: return false
	return true
func col_of(id: String) -> Color:
	return {"mat": Color("d6b0ff"), "good": Color("8fb8ff"), "ship": AMB, "use": Color("9dffb0"), "ammo": Color("ffe08a"), "gun": Color("ff8a78"), "tool": SEA}.get(D.IT[id].c, Color("8fe8ff"))

func rebuild() -> void:
	seen = m.sim.ver
	head.text = TI.get(kind, "")
	var sv := scroll.scroll_vertical
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for c in tabs.get_children():
		tabs.remove_child(c)
		c.queue_free()
	scroll.visible = kind != "map"
	map_c.visible = kind == "map"
	call("_w_" + kind)
	_live()
	_keep.call_deferred(sv)
func _keep(v: int) -> void: scroll.scroll_vertical = v
func do(k: String, a = 0) -> void: m.do(k, a)

func _w_bag() -> void:
	var f: Dictionary = m.sim.prof(m.my_slot)
	if f.is_empty(): return
	title("装备栏")
	for sl in D.EQ:
		var id: String = f.eq[sl]
		if id == "": row("suit" if sl == "suit" else sl.replace("tank", "air"), Color(1, 1, 1, 0.45), D.EQ_N[sl] + "：空", "")
		else: row(D.IT[id].ic, col_of(id), D.EQ_N[sl] + "：" + D.IT[id].n, D.IT[id].d, [["卸下", func(): do("unequip", sl)]])
	title("背包 %d/%d 格" % [f.bag.size(), D.BAG])
	for b in f.bag:
		var id: String = b[0]
		var it: Dictionary = D.IT[id]
		var bs := []
		if it.c in D.EQ: bs.append(["穿戴", func(): do("equip", id)])
		if it.c in ["use", "ship"] or id == "scanner": bs.append(["使用", func(): do("use", id)])
		if it.c in ["use", "gun"] or id == "scanner":
			var at: int = f.hot.find(id)
			bs.append(["快捷 %d" % (at + 1) if at >= 0 else "放快捷", func(): _to_hot(id)])
		bs.append(["丢掉", func(): do("trash", id)])
		row(it.ic, col_of(id), it.n + (" ×%d" % b[1] if it.s > 1 else ""), it.d, bs)
	title("个人技能（用得越多越熟练）")
	for i in 4: row("star", SEA, "%s %d 级" % [D.SK[i], D.sk_lv(f.sk[i])], D.SK_D[i])
func _to_hot(id: String) -> void:
	var f: Dictionary = m.sim.prof(m.my_slot)
	var at: int = f.hot.find(id)
	var i: int = f.hot.find("")
	if at >= 0: i = (at + 1) % 5
	elif i < 0: i = 4
	do("hot", [i, id])

func _w_hold() -> void:
	set_tabs(["取出", "存入"])
	var s = m.sim
	if tab == 0:
		if s.P.hold.is_empty(): title("货舱是空的")
		for id in D.IT:
			if not s.P.hold.has(id): continue
			var it: Dictionary = D.IT[id]
			row(it.ic, col_of(id), "%s ×%d" % [it.n, s.P.hold[id]], it.d, [["取 1", func(): do("fetch", [id, 1])], ["取一组", func(): do("fetch", [id, it.s]), it.s > 1]])
	else:
		for b in s.prof(m.my_slot).bag:
			var id: String = b[0]
			row(D.IT[id].ic, col_of(id), "%s ×%d" % [D.IT[id].n, b[1]], D.IT[id].d, [["存 1", func(): do("store", [id, 1])], ["全存", func(): do("store", [id, b[1]])]])

func _w_craft() -> void:
	set_tabs(["补给", "装备"])
	for i in D.RC.size():
		var r: Array = D.RC[i]
		var it: Dictionary = D.IT[r[0]]
		if (it.c in ["ship", "use", "ammo"]) != (tab == 0): continue
		var lk: bool = m.sim.level() < r[3]
		row(it.ic, col_of(r[0]) if not lk else Color(1, 1, 1, 0.4), "%s%s" % [it.n, " ×%d" % r[1] if r[1] > 1 else ""], it.d + "\n需要：" + mats(r[2]) + ("    船队 %d 级解锁" % r[3] if lk else ""), [["制作", func(): do("craft", i), can(r[2]) and not lk]])

func _w_shop() -> void:
	set_tabs(["买补给", "买装备", "买货物", "卖出"])
	var s = m.sim
	var st: int = s.docked
	if tab < 3:
		for id in D.stock(st):
			var it: Dictionary = D.IT[id]
			var g := 2 if it.c == "good" else (0 if it.c in ["ship", "use", "ammo"] else 1)
			if g != tab: continue
			var c := D.buy_price(st, id)
			var bs := [["买 1", func(): do("buy", [id, 1]), s.P.coins >= c]]
			if it.s > 1: bs.append(["买 10", func(): do("buy", [id, 10]), s.P.coins >= c * 10])
			row(it.ic, col_of(id), "%s    %d 灯币" % [it.n, c], it.d + "    已有 %d" % s.total(m.my_slot, id), bs)
		if tab == 2: title("各站价格不同，低买高卖。这里高价收购：" + D.IT[D.st(st).want].n)
	else:
		title("这里高价收购：" + D.IT[D.st(st).want].n)
		for id in D.IT:
			var n: int = s.total(m.my_slot, id)
			if n <= 0: continue
			var c := D.sell_price(st, id)
			row(D.IT[id].ic, col_of(id), "%s ×%d    单价 %d" % [D.IT[id].n, n, c], "", [["卖 1", func(): do("sell", [id, 1])], ["卖 10", func(): do("sell", [id, 10]), n > 1], ["全卖", func(): do("sell", [id, 99]), n > 1]])

func _quest(q: Dictionary, bs: Array) -> void:
	var s = m.sim
	var tl := ""
	if q.tl > 0.0: tl = "    限时 %d 分" % ceili((q.tl - s.time) / 60.0 if q.tl > 900.0 or q.from == -1 or s.P.quests.has(q) else q.tl / 60.0)
	var pr := ""
	if q.t == "ore": pr = "    货舱已有 %d/%d" % [mini(q.need, s.P.hold.get(q.it, 0)), q.need]
	elif q.need > 1: pr = "    %d/%d" % [q.have, q.need]
	row(q.get("ic", {"haul": "cargo", "ore": "ore", "hunt": "gun", "boss": "star", "elite": "star", "clear": "gun", "sweep": "gun"}.get(q.t, "quest")), AMB if q.st == 0 else Color("9dffb0"), q.ti + "    " + "危险 %d" % q.dg, ("已完成，停靠任意站点领赏" if q.st == 1 else q.de) + pr + tl + "\n报酬 %d 灯币，%d 经验" % [q.coin, q.xp], bs)
func _w_board() -> void:
	var s = m.sim
	var b: Array = s.P.board.get(s.docked, [])
	title("可接委托（已接 %d/5）" % s.P.quests.size())
	for q in b: _quest(q, [["接下", func(): do("qtake", q.id)]])
	if b.is_empty(): title("暂时没有新委托，过几分钟再来")
func _w_log() -> void:
	set_tabs(["任务", "长期目标", "图鉴"])
	var s = m.sim
	if tab == 0:
		title("主线")
		var d: Dictionary = Q.main_def(s)
		if d.is_empty(): row("star", AMB, "全部信标已复明", "主线完成。继续接委托、探索、升级，海域一直开放")
		else: row("lamp", AMB, d.ti, "%s    %d/%d\n奖励 %d 灯币，%d 经验" % [d.de, s.P.have, d.get("n", 1), d.c, d.x])
		title("委托 %d/5" % s.P.quests.size())
		for q in s.P.quests: _quest(q, [["放弃", func(): do("qdrop", q.id)]])
		if s.P.quests.is_empty(): title("停靠站点后，在大厅的委托板接任务")
	elif tab == 1:
		for q in D.MILE:
			var t: int = s.P.mile[q[0]]
			var need: int = q[3][mini(t, 2)]
			row("star", AMB if t > 0 else Color(1, 1, 1, 0.7), "%s %s" % [q[1], ["", "铜", "银", "金"][t]], "%s %d/%d%s" % [q[2], int(s.P.stat[q[0]]), need, "    全部完成" if t >= 3 else "    下一档奖励 %d 灯币" % (q[4] * (t + 1))])
	else:
		for q in D.MOB: row("star" if q.hp > 400 else "gun", Color("ff8a78"), "%s    生命 %d" % [q.n, int(q.hp)], q.tip)
func _w_yard() -> void:
	var s = m.sim
	var rc: int = ceili(s.max_hull() - s.hull) * 2 + int((400.0 - s.cond[0] - s.cond[1] - s.cond[2] - s.cond[3]) * 0.15)
	var fc := ceili((100.0 - s.fuel) * 0.5 + (s.mag() - s.ammo) * D.REARM)
	row("hull", AMB, "全面维修    %d 灯币" % rc, "船体 %d/%d，机器全部修好" % [ceili(s.hull), int(s.max_hull())], [["维修", func(): do("repair"), rc > 0 and s.P.coins >= rc]])
	row("atom", AMB, "补满燃料和炮弹    %d 灯币" % fc, "燃料 %d/100，炮弹 %d/%d" % [ceili(s.fuel), int(s.ammo), int(s.mag())], [["补给", func(): do("refuel"), fc > 0 and s.P.coins >= fc]])
	title("潜艇升级")
	for k in D.UP:
		var u: Dictionary = D.UP[k]
		var l: int = s.up(k)
		if l >= 4: row(u.ic, Color("9dffb0"), "%s    4/4 已满级" % u.n, u.d)
		else:
			var c := D.up_cost(k, l)
			row(u.ic, SEA, "%s    %d/4" % [u.n, l], "%s\n需要：%d 灯币，%s" % [u.d, c[0], mats(c[1])], [["升级", func(): do("up", k), s.P.coins >= c[0] and can(c[1])]])
func _w_tow() -> void:
	var s = m.sim
	for i in 6:
		var known: bool = s.P.poi.has(s.w.kinds.st[i])
		if i == s.docked: row("dock", AMB, D.ST[i].n, "你在这里")
		elif not known: row("dock", Color(1, 1, 1, 0.4), "未发现的站点", "先开船找到它")
		else: row("dock", SEA, "%s    %d 灯币" % [D.ST[i].n, s.tow_cost(i)], "%s，危险 %d" % [D.BIO[s.w.biome(D.ST[i].p.x, D.ST[i].p.y)].n, s.w.poi[s.w.kinds.st[i]].d], [["拖航", func(): do("tow", i), s.P.coins >= s.tow_cost(i)]])
func _w_react() -> void:
	row("atom", AMB, "功率", "太低会断电，长期超过七成会过热", [["-10%", func(): do("out", -0.1)], ["+10%", func(): do("out", 0.1)]])
	row("atom", SEA, "放入燃料棒", "燃料 +50。工作台可制作，站点可买", [["放入", func(): do("feed")]])
func _w_menu() -> void:
	row("quest", AMB, "怎么玩", "查看操作说明", [["查看", func(): tab = 1; rebuild()]])
	if tab == 1:
		title(m.HELP)
	row("hatch", Color("ff8a78"), "退出到主菜单", "房主退出前会自动存档，其他人会一起断开" if m.multiplayer.is_server() else "你的装备留在房主的存档里，下次加入还在", [["退出", func(): m.quit_to_menu("")]])

# ---------- 海图 ----------
func _w_map() -> void:
	var son: int = m.sim.sonar
	for q in [[0, "被动声呐"], [1, "主动声呐"], [2, "航线图"]]:
		var b := btn(tabs, q[1], func():
			tab = 1 if q[0] == 2 else 0
			if q[0] < 2: do("sonar", q[0])
			rebuild(), true, 150)
		if (tab == 1 and q[0] == 2) or (tab == 0 and q[0] == son): b.add_theme_stylebox_override("normal", sb(Color("7a5528"), AMB, 1))
	if tab == 0:
		map_c.queue_redraw()
		return
	btn(tabs, "清除航标", func(): do("way", null), m.sim.P.way != null, 130)
	if map_tex == null or map_tex.get_meta("seed", -1) != m.sim.w.seed_v:
		var im := Image.create(100, 100, false, Image.FORMAT_RGB8)
		for y in 100:
			for x in 100:
				var r: Array = m.sim.w._ground((x - 49.5) * 28.0, (y - 49.5) * 28.0)
				var c: Color = r[1]
				im.set_pixel(x, y, c.darkened(clampf((-r[0] - 20.0) / 230.0, 0.0, 0.8)) if r[0] < 0.0 else Color("10161f"))
		map_tex = ImageTexture.create_from_image(im)
		map_tex.set_meta("seed", m.sim.w.seed_v)
	map_c.queue_redraw()
func _ms() -> Array:
	var s := minf(map_c.size.x, map_c.size.y)
	return [Vector2(4, (map_c.size.y - s) / 2), s]
func _mp(p: Vector3) -> Vector2:
	var q := _ms()
	return q[0] + (Vector2(p.x, p.z) / 2800.0 + Vector2(0.5, 0.5)) * q[1]
func _map_in(e: InputEvent) -> void:
	if tab == 1 and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var q := _ms()
		var p: Vector2 = ((e.position - q[0]) / q[1] - Vector2(0.5, 0.5)) * 2800.0
		if absf(p.x) < 1400 and absf(p.y) < 1400: do("way", Vector3(p.x, 0, p.y))
func _map_draw() -> void:
	if m.sim == null: return
	var s = m.sim
	var f := get_theme_default_font()
	var q := _ms()
	var x0: float = q[0].x + q[1] + 26
	var wd: float = map_c.size.x - x0 - 8
	if tab == 0:
		m.son.draw(map_c, q[0] + Vector2(q[1], q[1]) / 2, q[1] / 2 - 3, s, m.sp, m.sy, m.t, m.goals(), f, true)
		var tx := ["被动声呐", "只听，不出声，不会惊动怪物。", "黄点拖着尾迹的是正在移动的东西；圈边亮弧是圈外的响动，又宽又亮的是巨型怪物。", "停着不动的伏击怪听不出来。船开得越快，听得越近。"]
		if s.sonar == 1: tx = ["主动声呐", "每 4.5 秒发一次脉冲。", "亮青线：会撞上的岩壁。暗青线：更低处的地形。黄线：建筑和沉船。亮斑：回波，只看得出大小，分不出是怪物、鱼群还是队友。", "脉冲会把约 230 米内的怪物引过来，看完记得切回被动。"]
		var y: float = q[0].y + 26.0
		map_c.draw_string(f, Vector2(x0, y), tx[0], HORIZONTAL_ALIGNMENT_LEFT, wd, 22, AMB)
		for i in [1, 2, 3]:
			y += 34
			map_c.draw_multiline_string(f, Vector2(x0, y), tx[i], HORIZONTAL_ALIGNMENT_LEFT, wd, 17, 4, Color(1, 1, 1, 0.88))
			y += 24.0 * ceilf(tx[i].length() * 17.0 / wd) - 24.0
		map_c.draw_string(f, Vector2(x0, y + 46), "圈边箭头是任务和航标方向", HORIZONTAL_ALIGNMENT_LEFT, wd, 15, SEA)
		return
	if map_tex == null: return
	# 航线图只留停过或发现的站点、任务和航标
	map_c.draw_texture_rect(map_tex, Rect2(q[0], Vector2(q[1], q[1])), false, Color(0.55, 0.6, 0.65))
	map_c.draw_rect(Rect2(q[0], Vector2(q[1], q[1])), AMB, false, 2)
	for i in s.w.kinds.st:
		if not s.P.poi.has(i): continue
		var p := _mp(s.w.poi[i].p)
		Icons.draw(map_c, "dock", p, 8, AMB)
		map_c.draw_string(f, p + Vector2(-60, 24), s.w.poi[i].n, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color(1, 1, 1, 0.85))
	var y0: float = q[0].y + 24
	map_c.draw_string(f, Vector2(x0, y0), "点图设置共用航标", HORIZONTAL_ALIGNMENT_LEFT, wd, 18, AMB)
	for g in m.goals():
		map_c.draw_arc(_mp(g[0]), 11, 0, TAU, 24, g[2], 3, true)
		y0 += 32
		map_c.draw_arc(Vector2(x0 + 10, y0 - 6), 8, 0, TAU, 20, g[2], 3, true)
		map_c.draw_string(f, Vector2(x0 + 28, y0), "%s  %d 米" % [g[1], int(g[0].distance_to(s.pos))], HORIZONTAL_ALIGNMENT_LEFT, wd - 30, 16, g[2])
	var me := _mp(s.pos)
	var d := Vector2(-sin(s.yaw), -cos(s.yaw))
	map_c.draw_colored_polygon(PackedVector2Array([me + d * 13, me + d.orthogonal() * 7 - d * 8, me - d.orthogonal() * 7 - d * 8]), Color.WHITE)
