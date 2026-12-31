class_name Game
extends Node3D
## 一局：规则核心 + 世界 + 三位旅人 + 镜头 + 主机结算

signal finished
signal leave_requested

const NO := PuzzleCore.NO
const REACH := 1.55

var lv: LevelData
var core: PuzzleCore
var world: World
var scenery: Scenery
var avatars: Array[Avatar] = []
var hud: Hud
var cam := Camera3D.new()
var sfx := Sfx.new()

# —— 本机操控 ——
var me := 0
var mover := Mover.new()
var yaw := 0.0
var pitch := -0.18
var view := 0 ## 0 第三人称 1 第一人称 2 俯瞰
var over_zoom := 1.0
var over_pan := Vector2.ZERO
var wish := Vector2.ZERO ## 摇杆：x 右，y 前
var sel_nodes := 0
var sel_items := 0
var sel_dev := NO
var aim_cell := NO ## 当前动作作用的格子
var acts := {} ## 可用操作：名称 -> op
var place_block := "" ## 为什么放不下
var links := [] ## 屏幕上的连线目标
var locked := 0.0
var won := false
var _epoch: Array = [0, 0, 0]
var _why: Array = ["", "", ""]
var _rode := false
var _push_t := 0.0
var _pose_t := 0.0
var _cam_d := 3.4
var _tgt: Array = [] ## 其他身体的目标姿态
var _ghost: Node3D
var _ghost_ring: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _bump_cd := 0.0
var _pings := []

# —— 仅主机 ——
var _trail := [[], [], []]
var _idle: Array[Mover] = [Mover.new(), Mover.new(), Mover.new()]
var _win_t := 0.0

# —— 自动测试 ——
var bot: Bot

func setup(level: LevelData, snap: Array, poses: Array, gen := 1) -> void:
	_epoch = [gen * 10000, gen * 10000, gen * 10000]
	_sent_epoch = _epoch.duplicate()
	lv = level
	core = PuzzleCore.new(lv)
	world = World.new()
	add_child(world)
	world.build(core)
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(world, lv.world)
	add_child(sfx)
	for b in 3:
		var a := Avatar.new()
		add_child(a)
		a.setup(b)
		avatars.append(a)
		_tgt.append({"p": world.pos(core.body_cell[b], world.surf_y(core.body_cell[b])), "yaw": _spawn_yaw(b), "pitch": 0.0})
		a.position = _tgt[b].p
		a.yaw = _tgt[b].yaw
		a.rotation.y = a.yaw
		_idle[b].warp(world, core.body_cell[b])
		_trail[b] = [core.body_cell[b]]
	world.hold_xf = func(b): return avatars[b].hold_xf(core.kind(core.body_hold[b]) if core.body_hold[b] != NO else 0)
	add_child(cam)
	cam.fov = 68
	cam.near = 0.06
	cam.far = 900
	cam.current = true
	_ghost = Node3D.new()
	add_child(_ghost)
	_ghost_mat = Mats.ghost(Color(0.4, 1.0, 0.7) * 0.5)
	_ghost_ring = Shapes.inst(_ghost, Shapes.ring(0.78, 0.86, 0.04), _ghost_mat, Vector3.UP * 0.02, Vector3.ZERO, false)
	_ghost.visible = false
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	view = 0 if Prefs.third_person else 1
	if not snap.is_empty():
		_apply_state(snap)
		world.sync(true)
	if not poses.is_empty():
		_on_poses(poses)
		for b in 3:
			avatars[b].position = _tgt[b].p
	for c in _wires():
		c[0].connect(c[1])
	Net.late_provider = Callable()
	if Net.is_host():
		Net.late_provider = func(): return [_state(), _pack_poses()]
	_on_roster()
	hud.intro()

func _wires() -> Array:
	return [[Net.act, _host_act], [Net.cell, _host_cell], [Net.pose, _host_pose], [Net.reset_requested, _host_reset], [Net.state, _on_state], [Net.poses, _on_poses], [Net.pinged, _on_ping], [Net.won, _on_won], [Net.roster_changed, _on_roster]]

func _exit_tree() -> void:
	# 换关时旧的一局要到帧末才释放，必须立刻断开，否则会收到下一关的状态
	for c in _wires():
		if c[0].is_connected(c[1]):
			c[0].disconnect(c[1])

func _spawn_yaw(b: int) -> float:
	# 出生时面向关卡中心
	var p := world.center() - world.pos(lv.spawns[b])
	return atan2(-p.x, -p.z) if absf(p.x) > absf(p.z) * 0.3 else (0.0 if p.z < 0 else PI)

# ———————————————————————— 每帧 ————————————————————————

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	locked = maxf(0.0, locked - dt)
	_bump_cd = maxf(0.0, _bump_cd - dt)
	hud.read_input(dt)
	if bot:
		bot.tick(dt)
	_move_me(dt)
	if Net.is_host():
		_host_tick(dt)
	_pose_t -= dt
	if _pose_t <= 0.0:
		_pose_t = 0.05
		if Net.is_host():
			Net.broadcast_poses([_pack_poses()])
		elif me >= 0:
			Net.send_pose(me, [mover.p, yaw, pitch, _epoch[me]])
	_pose_avatars(dt)
	_camera(dt)
	_find_actions()
	hud.refresh()

func riding() -> bool:
	return me >= 0 and core.body_ride[me] != NO

func hold() -> int:
	return core.body_hold[me] if me >= 0 else NO

func _wish_world() -> Vector2:
	var w := wish
	if w.length() < 0.08:
		return Vector2.ZERO
	var y := yaw if view != 2 else 0.0
	var f := Vector2(-sin(y), -cos(y))
	var r := Vector2(cos(y), -sin(y))
	return (r * w.x + f * w.y).limit_length(1.0)

func _move_me(dt: float) -> void:
	if me < 0:
		return
	var w := _wish_world()
	if riding():
		_push_t = 0.0 if w.length() < 0.5 else _push_t + dt
		if _push_t > 0.3:
			# 骑在别人头顶时，朝一个方向推摇杆即可跳下
			_push_t = -0.4
			var t := _dominant(core.cell_of(me), w)
			if t != NO and core.can_dismount(me, t):
				_send(["dismount", t])
		return
	if locked > 0.0:
		w = Vector2.ZERO
	if view == 2 and w.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-w.x, -w.y), minf(1.0, dt * 10))
	mover.step(world, w, hold() != NO, dt)
	var ep: int = _epoch[me]
	for c in mover.crossed:
		if not Net.is_host():
			core.body_cell[me] = c # 预测；权威结果随后由主机广播
		Net.send_cell(me, [c, ep])
		if _epoch[me] != ep:
			break
	if mover.bump == "veil" and _bump_cd <= 0.0:
		_bump_cd = 3.0
		hud.toast("紫幕只让空着手的人通过")

func _dominant(from: int, w: Vector2) -> int:
	var x := from % lv.w
	var y := from / lv.w
	if absf(w.x) > absf(w.y):
		x += signi(roundi(signf(w.x)))
	else:
		y += signi(roundi(signf(w.y)))
	if x < 0 or y < 0 or x >= lv.w or y >= lv.h:
		return NO
	return lv.idx(x, y)

func _pose_avatars(dt: float) -> void:
	for b in 3:
		var a := avatars[b]
		var h := core.body_hold[b]
		a.holding = core.kind(h) if h != NO else -1
		a.lifted = core.rider_of(b) != NO
		if b == me:
			_tgt[b].p = mover.p
			_tgt[b].yaw = yaw
			_tgt[b].pitch = pitch
		if core.body_ride[b] != NO:
			continue
		var tp: Vector3 = _tgt[b].p
		if b == me or tp.distance_to(a.position) > 3.0:
			a.position = tp
		else:
			a.position = a.position.lerp(tp, minf(1.0, dt * 16))
		a.yaw = _tgt[b].yaw
		a.pitch = _tgt[b].pitch
	# 骑乘者按层级叠放
	for _k in 2:
		for b in 3:
			var k := core.body_ride[b]
			if k != NO:
				var tp := avatars[k].position + Vector3.UP * 2.72
				avatars[b].position = tp if avatars[b].position.distance_to(tp) < 0.6 else avatars[b].position.lerp(tp, minf(1.0, dt * 14))
				avatars[b].yaw = _tgt[b].yaw
				avatars[b].pitch = _tgt[b].pitch
	if riding():
		mover.p = avatars[me].position
	for b in 3:
		avatars[b].set_first_person(b == me and (view == 1 or view == 0 and _cam_d < 0.36))

# ———————————————————————— 镜头 ————————————————————————

func look(d: Vector2) -> void:
	if view == 2:
		over_pan -= d * 0.02
		return
	yaw = wrapf(yaw - d.x * 0.0052 * Prefs.look_sens, -PI, PI)
	pitch = clampf(pitch - d.y * 0.0045 * Prefs.look_sens, -1.25, 1.0)

func _camera(dt: float) -> void:
	world.cutaway = view == 2
	scenery.sun.shadow_enabled = view != 2 # 俯瞰是用来想事情的，不让阴影遮住地面
	if view == 2:
		var c := world.center()
		var sz := Vector2(lv.w, lv.h) * World.T
		var asp := get_viewport().get_visible_rect().size.aspect()
		var need := maxf(sz.y * 0.62, sz.x * 0.62 / asp) / tan(deg_to_rad(20.0)) * over_zoom
		cam.fov = lerpf(cam.fov, 40.0, minf(1.0, dt * 8))
		var dir := Vector3(0, 1, 0.34).normalized()
		var tg := c + Vector3(over_pan.x, 0, over_pan.y) + dir * need
		cam.position = cam.position.lerp(tg, minf(1.0, dt * 8))
		cam.basis = cam.basis.slerp(Basis.looking_at(-dir, Vector3.FORWARD), minf(1.0, dt * 8)).orthonormalized()
		return
	cam.fov = lerpf(cam.fov, 68.0, minf(1.0, dt * 8))
	var b := maxi(me, 0)
	var eye := avatars[b].position + Vector3.UP * 1.62
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var want := eye
	if view == 0:
		var piv := eye + Vector3.UP * 0.18
		var off := rot * Vector3(0.45, 0.12, 3.5)
		var d := _cam_clear(piv, piv + off)
		_cam_d = d if d < _cam_d else lerpf(_cam_d, d, minf(1.0, dt * 4))
		want = piv + off * _cam_d
		cam.position = want if cam.position.distance_to(want) < 4.0 else cam.position.lerp(want, minf(1.0, dt * 12))
	else:
		cam.position = want if cam.position.distance_to(want) < 0.5 else cam.position.lerp(want, minf(1.0, dt * 16))
	cam.basis = cam.basis.slerp(rot, minf(1.0, dt * 30)).orthonormalized()

## 镜头沿线行进，碰到墙或台面就停
func _cam_clear(a: Vector3, b: Vector3) -> float:
	var n := 24
	for i in range(1, n + 1):
		var t := float(i) / n
		if _inside(a.lerp(b, t), 0.22):
			return maxf(0.05, t - 1.6 / n)
	return 1.0

func _inside(p: Vector3, r: float) -> bool:
	for o in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		var c := world.cell_at(p + o)
		if c < 0:
			continue
		if core.opaque(c):
			if p.y < world.wall_h + 0.4:
				return true
		elif lv.cells[c].kind != LevelData.Kind.WATER and p.y < core.surf(c) * World.H + r:
			return true
	return false

# ———————————————————————— 可用操作 ————————————————————————

func _find_actions() -> void:
	acts = {}
	aim_cell = NO
	place_block = ""
	if me < 0:
		_ghost.visible = false
		links = []
		return
	var from := core.cell_of(me)
	var f := Vector2(-sin(yaw), -cos(yaw))
	var flat := clampf(remap(pitch, -1.15, -0.5, 0.0, 1.0), 0.0, 1.0) * REACH if view != 2 else REACH
	var pt := avatars[me].position + Vector3(f.x, 0, f.y) * flat
	var c := world.cell_at(pt)
	var nb := core.neighbors(from)
	if c != from and not nb.has(c):
		c = _dominant(from, f)
	elif c == from and flat > 0.9:
		c = _dominant(from, f)
	var order := [c]
	for t in _by_angle(from, nb, f):
		if not order.has(t):
			order.append(t)
	if hold() == NO:
		# 面前优先，其次脚下，再其次身旁
		var cand := [c, from]
		for t in order:
			if not cand.has(t):
				cand.append(t)
		for t in cand:
			if t != NO and core.can_pick(me, t):
				acts["pick"] = ["pick", t]
				aim_cell = t
				break
		links = []
	else:
		var i := hold()
		if core.rider_of(me) != NO:
			place_block = "上面还站着人"
		elif c != NO and core.can_place(me, c):
			aim_cell = c
		elif core.kind(i) != LevelData.Item.BOX and core.can_place(me, from):
			aim_cell = from
		elif c != NO:
			var ce := lv.cells[c]
			place_block = "紫幕内不能放置" if ce.veil else ("这里放不下东西" if ce.nodrop or ce.gate >= 0 else "")
		_find_links(i)
		if aim_cell != NO:
			acts["place"] = ["place", aim_cell, sel_nodes, sel_items, sel_dev]
	for k in 3:
		if k != me and core.can_mount(me, k):
			acts["mount"] = ["mount", k]
	if riding():
		for t in order:
			if t != NO and core.can_dismount(me, t):
				acts["dismount"] = ["dismount", t]
				break
	if core.can_swap(me):
		acts["swap"] = ["swap"]
	_ghost.visible = aim_cell != NO
	if aim_cell != NO:
		_ghost.position = world.pos(aim_cell, world.surf_y(aim_cell) - (World.H if acts.has("pick") and core.small_at(aim_cell) == NO else 0.0))
		_ghost_mat.albedo_color = (Color(1.0, 0.8, 0.4) if acts.has("pick") else Color(0.35, 1.0, 0.7)) * 0.7

func _by_angle(from: int, nb: PackedInt32Array, f: Vector2) -> Array:
	var r := Array(nb)
	var o := lv.xy(from)
	r.sort_custom(func(a, b): return Vector2(lv.xy(a) - o).dot(f) > Vector2(lv.xy(b) - o).dot(f))
	return r

## 手持连接器/干扰器时，列出所有目标及其在“放下的位置”是否可见
func _find_links(i: int) -> void:
	links = []
	var k := core.kind(i)
	var from := aim_cell if aim_cell != NO else core.cell_of(me)
	if k == LevelData.Item.CONNECTOR:
		var v := core.targets_from(i, from)
		for n in lv.nodes.size():
			links.append({"t": "n", "k": n, "p": world.node_point(n, from), "ok": v[0] >> n & 1 == 1, "on": sel_nodes >> n & 1 == 1, "col": Mats.LIGHT[lv.nodes[n].color]})
		for o in core.item_cell.size():
			if o != i and core.placed(o) and core.kind(o) in [LevelData.Item.CONNECTOR, LevelData.Item.EMBER]:
				var l := core.item_light[o] if core.kind(o) == LevelData.Item.CONNECTOR else core.ember_color[o]
				links.append({"t": "i", "k": o, "p": world.item_point(o), "ok": v[1] >> o & 1 == 1, "on": sel_items >> o & 1 == 1, "col": Mats.LIGHT[l]})
	elif k == LevelData.Item.JAMMER:
		var v := core.targets_from(i, from)
		for d in lv.devs.size():
			if lv.devs[d].kind in [LevelData.Dev.GATE, LevelData.Dev.VENT, LevelData.Dev.EYE, LevelData.Dev.EMITTER]:
				links.append({"t": "d", "k": d, "p": world.dev_point(d, from), "ok": v[2] >> d & 1 == 1, "on": sel_dev == d, "col": Mats.JAM})

func toggle_link(l: Dictionary) -> void:
	match l.t:
		"n": sel_nodes ^= 1 << l.k
		"i": sel_items ^= 1 << l.k
		"d": sel_dev = NO if sel_dev == l.k else l.k
	sfx.play("tick")

func do_act(n: String) -> void:
	if not acts.has(n):
		if place_block != "":
			hud.toast(place_block)
		return
	var op: Array = acts[n]
	_send(op)

func _send(op: Array) -> void:
	Net.send_act(me, [_epoch[me], op])

func ping() -> void:
	# 从屏幕中心投射到第一个碰到的面
	var a := cam.global_position
	var d := -cam.global_basis.z
	var p := a
	for i in 400:
		p += d * 0.15
		if (p - a).length() > 1.2 and _inside(p, 0.02) or p.y < -1.0:
			break
	Net.send_ping(me, p)

func _on_ping(slot: int, at: Vector3) -> void:
	if slot < 0:
		return
	var col: Color = Mats.BODY[slot]
	var n := Node3D.new()
	add_child(n)
	n.position = at
	Shapes.inst(n, Shapes.cyl(0.05, 0.16, 3.2, 12), Mats.ghost(col * 0.7), Vector3.ZERO, Vector3.ZERO, false)
	Shapes.inst(n, Shapes.ring(0.4, 0.48, 0.03), Mats.ghost(col), Vector3.UP * 0.05, Vector3.ZERO, false)
	_pings.append(n)
	sfx.play("ping")
	hud.add_mark(slot, at)
	await get_tree().create_timer(5.0).timeout
	if is_instance_valid(n):
		_pings.erase(n)
		n.queue_free()

# ———————————————————————— 接收状态 ————————————————————————

func _on_roster() -> void:
	var m := Net.my_body()
	if m != me or avatars.size() == 3 and not has_meta("init"):
		set_meta("init", true)
		me = m
		sel_nodes = 0
		sel_items = 0
		sel_dev = NO
		if me >= 0:
			var c := core.body_cell[me]
			yaw = _tgt[me].yaw
			mover.warp(world, c if c != NO else core.cell_of(me))
			if c != NO and _tgt[me].p.distance_to(mover.p) < 1.6:
				mover.p = _tgt[me].p
				if world.cell_at(mover.p) != c:
					mover.warp(world, c)
	for b in 3:
		var o: int = Net.owner_of[b]
		if Net.is_host() and o == 0 and core.body_cell[b] != NO and world.cell_at(_tgt[b].p) == core.body_cell[b]:
			# 没人控制的身体原地站好，不要吸附到格子中心
			_idle[b].cell = core.body_cell[b]
			_idle[b].p = _tgt[b].p
		avatars[b].name_tag.text = Net.names.get(o, "") if o != 0 else ("" if Net.solo else "（无人）")
		if b == me:
			avatars[b].name_tag.text = ""
	hud.roster()

func _state() -> Array:
	return [core.snapshot(), _epoch.duplicate(), _why.duplicate()]

func _on_state(s: Array, _ev: Array) -> void:
	var before := core.snapshot()
	_apply_state(s)
	_react(before)

func _apply_state(s: Array) -> void:
	var old := _epoch
	core.restore(s[0])
	_epoch = s[1].duplicate()
	_why = s[2]
	if me >= 0 and core.body_ride[me] == NO:
		if old[me] == _epoch[me] and not _rode:
			core.body_cell[me] = mover.cell
		else:
			_warped(me)
	_rode = riding()

## 主机把身体放到了别处
func _warped(b: int) -> void:
	var c := core.body_cell[b]
	if c == NO:
		return
	match _why[b]:
		"launch", "dismount":
			mover.fly(world, c)
			sfx.play("launch" if _why[b] == "launch" else "step")
		"gaze":
			mover.fly(world, c)
			locked = 0.9
			hud.flash(Color(1.0, 0.45, 0.1), "石化之眼看见了你")
			sfx.play("gaze")
		"swap":
			mover.warp(world, c)
			hud.flash(Color(0.4, 1.0, 0.95), "")
		"eject":
			mover.fly(world, c)
		_:
			mover.warp(world, c)

## 状态变化时的声音与同步
func _react(before: Array) -> void:
	world.sync()
	if before[8] != core.dev_on:
		var up := core.dev_on & ~int(before[8])
		sfx.play("open" if up != 0 else "close")
	var heard := false
	for i in core.item_cell.size():
		if before[3][i] != core.item_cell[i]:
			var c := core.item_cell[i]
			if not heard:
				sfx.play("pick" if c >= PuzzleCore.HELD else "place")
			heard = true
			if c == PuzzleCore.HELD + me:
				# 重新拿起时保留原先的连线，方便微调
				sel_nodes = before[4][i]
				sel_items = before[5][i]
				sel_dev = before[6][i]
			elif before[3][i] == PuzzleCore.HELD + me:
				sel_nodes = 0
				sel_items = 0
				sel_dev = NO
	hud.freeze(core.frozen())

func _pack_poses() -> PackedFloat32Array:
	var r: PackedFloat32Array = []
	for b in 3:
		var t: Dictionary = _tgt[b]
		r.append_array([t.p.x, t.p.y, t.p.z, t.yaw, t.pitch])
	return r

func _on_poses(d: Array) -> void:
	var a: PackedFloat32Array = d[0] if d[0] is PackedFloat32Array else PackedFloat32Array(d)
	if a.size() < 15:
		return
	for b in 3:
		if b == me and not d.is_empty() and has_meta("init"):
			continue
		_tgt[b] = {"p": Vector3(a[b * 5], a[b * 5 + 1], a[b * 5 + 2]), "yaw": a[b * 5 + 3], "pitch": a[b * 5 + 4]}

func _on_won() -> void:
	if won:
		return
	won = true
	Prefs.mark_done(lv.id)
	sfx.play("win")
	hud.win()
	finished.emit()

# ———————————————————————— 主机结算 ————————————————————————

func _host_owner(peer: int, b: int) -> bool:
	return Net.is_host() and b >= 0 and b < 3 and Net.owner_of[b] == peer

func _host_pose(peer: int, b: int, p: Array) -> void:
	if not _host_owner(peer, b) or b == me or p.size() < 4 or p[3] != _epoch[b]:
		return
	_tgt[b] = {"p": p[0], "yaw": p[1], "pitch": p[2]}
	_idle[b].p = p[0]

func _host_cell(peer: int, b: int, c) -> void:
	if not _host_owner(peer, b):
		return
	if c[1] != _epoch[b]:
		if bot:
			print("  过期 %s 身体%d 目标%d 编号%d 现%d" % [lv.id, b, c[0], c[1], _epoch[b]])
		return
	var to: int = c[0]
	var cur := core.body_cell[b]
	if to < 0 or to >= core.n or core.body_ride[b] != NO or to == cur:
		return
	var before := core.snapshot()
	var dg := core.danger()
	if not core.neighbors(cur).has(to) or not (core.step_ok(cur, to, core.body_hold[b] != NO, dg) or dg[to] == 1 and core.walkable(to, core.body_hold[b] != NO, _none())):
		if bot:
			print("  退回 %s 身体%d %d→%d 手持%d 高差%d 门%s" % [lv.id, b, cur, to, core.body_hold[b], core.surf(to) - core.surf(cur), core.gate_ok(to)])
		_epoch[b] += 1
		_why[b] = "eject"
		if b == me:
			_warped(b)
		_publish(before)
		return
	core.move_body(b, to)
	if core.body_cell[b] == to:
		_trail[b].append(to)
		if _trail[b].size() > 24:
			_trail[b].pop_front()
	_after(before, b, to, "launch")

func _none() -> PackedByteArray:
	var z: PackedByteArray = []
	z.resize(core.n)
	return z

func _host_act(peer: int, b: int, m: Array) -> void:
	if not _host_owner(peer, b) or m.size() < 2 or m[0] != _epoch[b]:
		return
	var op: Array = m[1]
	var before := core.snapshot()
	var ok := false
	match op[0]:
		"pick": ok = core.pick(b, op[1])
		"place": ok = core.place(b, op[1], op[2], op[3], op[4])
		"mount": ok = core.mount(b, op[1])
		"dismount": ok = core.dismount(b, op[1])
		"swap": ok = core.swap(b)
	if ok:
		_after(before, NO, NO, {"swap": "swap", "dismount": "dismount"}.get(op[0], "launch"))
		if op[0] == "swap":
			sfx.play("swap")

## 每次规则变化之后：处理被发射、被门夹住、被凝视的人，然后广播
func _after(before: Array, walker: int, walked: int, why: String) -> void:
	for b in 3:
		var c := core.body_cell[b]
		if c == NO:
			continue
		var expect: int = walked if b == walker else before[0][b]
		if c != expect:
			_relocate(b, c, why)
	for _k in 8:
		var again := false
		for b in 3:
			var c := core.body_cell[b]
			if c == NO:
				continue
			var dg := core.danger()
			var shut := not core.gate_ok(c)
			if not shut and dg[c] == 0:
				continue
			var holding := core.body_hold[b] != NO
			var to := NO
			for t in range(_trail[b].size() - 1, -1, -1):
				var q: int = _trail[b][t]
				if q != c and lv.cells[q].gate < 0 and core.walkable(q, holding, dg):
					to = q
					break
			if to == NO:
				for q in core.n:
					if q != c and lv.cells[q].gate < 0 and core.walkable(q, holding, dg) and (to == NO or world.pos(q).distance_to(world.pos(c)) < world.pos(to).distance_to(world.pos(c))):
						to = q
			if to == NO:
				continue
			core.move_body(b, to)
			_relocate(b, core.body_cell[b], "eject" if shut else "gaze")
			again = true
		if not again:
			break
	_publish(before)

func _relocate(b: int, c: int, why: String) -> void:
	_trail[b] = [c]
	_epoch[b] += 1
	_why[b] = why
	if b == me:
		_warped(b)
	elif Net.owner_of[b] == 0:
		if why == "swap":
			_idle[b].warp(world, c)
		else:
			_idle[b].fly(world, c)
	else:
		_tgt[b].p = world.pos(c, world.surf_y(c))

func _publish(before: Array) -> void:
	if core.snapshot() == before and _epoch == _sent_epoch:
		return
	_sent_epoch = _epoch.duplicate()
	Net.broadcast_state(_state(), [])
	_react(before)

var _sent_epoch: Array = [0, 0, 0]

func _host_tick(dt: float) -> void:
	for b in 3:
		if b != me and Net.owner_of[b] == 0 and core.body_ride[b] == NO:
			var m := _idle[b]
			if m.cell != core.body_cell[b]:
				m.cell = core.body_cell[b]
				if world.cell_at(m.p) != m.cell and not m.flying():
					m.warp(world, m.cell)
			m.step(world, Vector2.ZERO, core.body_hold[b] != NO, dt)
			_tgt[b].p = m.p
	if not won:
		_win_t = _win_t + dt if core.won() else 0.0
		if _win_t > 0.7:
			Net.broadcast_win()

func _host_reset(_peer: int) -> void:
	if not Net.is_host():
		return
	core.reset()
	for b in 3:
		_epoch[b] += 1
		_why[b] = "reset"
		_trail[b] = [core.body_cell[b]]
		_idle[b].warp(world, core.body_cell[b])
		_tgt[b].p = world.pos(core.body_cell[b], world.surf_y(core.body_cell[b]))
	if me >= 0:
		mover.warp(world, core.body_cell[me])
	Net.broadcast_state(_state(), [])
	world.sync(true)
	hud.freeze(core.frozen())
