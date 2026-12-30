class_name Game
extends Node3D
## 一局游戏：持有 World 与三名角色，处理本机操作请求与主机仲裁、状态同步

signal level_loaded(i: int)
signal level_done(stats: Dictionary)
signal stopped
signal fx(kind: String, data: Array)
signal pinged(who: int, pos: Vector3, normal: Vector3, kind: int)

const RATE := 1.0 / 30.0
const DELAY := 0.09

var w: World
var level := -1
var last_level := -1
var visuals := true
var send_t := 0.0
var slow_t := 0.0
var clock := 0.0
var buf: Array = []           # 客机: 快照缓冲 [t, dict]
var off := INF
var pbuf := [[], [], []]      # 主机: 各客机角色状态缓冲
var poff := [INF, INF, INF]
var shot_cd := [0.0, 0.0, 0.0]
var elapsed := 0.0
var loading := false
var finished := false
var seq := 0

func _ready() -> void:
	Net.roster_changed.connect(_own)
	Net.peer_ready.connect(_late_join)

func _exit_tree() -> void:
	if Net.roster_changed.is_connected(_own): Net.roster_changed.disconnect(_own)
	if Net.peer_ready.is_connected(_late_join): Net.peer_ready.disconnect(_late_join)

func host() -> bool: return Net.is_host()
func online() -> bool: return Net.state == Net.HOST or Net.state == Net.CLIENT

# ==================== 加载 ====================
func start(i: int) -> void:
	## 主机调用
	seq += 1
	Net.in_level = i
	if Net.state == Net.HOST: _load.rpc(i, seq)
	_build(i)

@rpc("authority", "reliable")
func _load(i: int, s: int) -> void:
	seq = s
	Net.in_level = i
	_build(i)

func _build(i: int) -> void:
	level = i; last_level = i; finished = false; elapsed = 0.0
	if w:
		remove_child(w)
		w.queue_free()
	w = World.new()
	w.name = "World"
	w.authority = host()
	w.visuals = visuals
	add_child(w)
	w.event.connect(_on_event)
	w.build(Levels.make(i))
	w.finished.connect(_on_finish)
	w.emit_portal = _host_portal
	w.emit_paint = func(k, g): if Net.state == Net.HOST: _paint.rpc(k, g)
	for c in 3:
		var p := Player.new()
		p.w = w; p.who = c; p.name = "P%d" % c
		w.players.append(p)
		w.add_child(p)
		p.respawn_at = w.spawn_pos(c)
		p.spawn(p.respawn_at)
		p.eye_prev = p.eye_now
	buf = []; off = INF; pbuf = [[], [], []]; poff = [INF, INF, INF]
	_own()
	w.started = true
	level_loaded.emit(i)

func stop() -> void:
	## 主机: 全员回大厅
	if Net.state == Net.HOST: _stop.rpc()
	_stop()

@rpc("authority", "reliable")
func _stop() -> void:
	Net.in_level = -1; level = -1; finished = false
	if w: remove_child(w); w.queue_free(); w = null
	stopped.emit()

func _own() -> void:
	if w == null: return
	for c in w.players.size():
		var p: Player = w.players[c]
		var l: bool = Net.owner_of(c) == Net.me()
		if l and not p.is_local:
			p.vel = Vector3.ZERO; p.velocity = Vector3.ZERO; p.eye_now = p.eye(); p.cam_off = Vector3.ZERO
		if not l and p.is_local: pbuf[c] = []; poff[c] = INF
		p.is_local = l
		if Net.ctrl[c] != Net.me(): p.in_move = Vector2.ZERO; p.in_jump = false

func me() -> Player:
	var c := Net.my_char()
	return w.players[c] if w and c >= 0 and w.players.size() == 3 else null

# ==================== 本机操作 ====================
func shoot(who: int, slot: int) -> bool:
	var p: Player = w.players[who]
	if not p.alive or p.holding or shot_cd[who] > 0.0 or finished: return false
	shot_cd[who] = 0.22
	var from := p.eye()
	var dir := p.view_dir()
	var tr := w.trace(from, dir, 150.0, World.SOLID | World.GLASS | World.DOOR | World.FIELD, [], false)
	var spot := {}
	if tr.hit:
		var c = tr.hit.get("collider")
		if not (c and c.has_meta("field")):
			spot = w.find_spot(who, slot, tr.hit, dir)
	fx.emit("shoot", [who, slot, from, tr.end, not spot.is_empty(), tr.hit.get("normal", -dir)])
	if online(): _fx_shoot.rpc(who, slot, from, tr.end, not spot.is_empty(), tr.hit.get("normal", -dir))
	if spot.is_empty(): return false
	w.stats.portals += 1
	if host(): _host_portal(who, slot, spot.xf, spot.ramp)
	else:
		w.set_portal(who, slot, spot.xf, spot.ramp)
		_req_portal.rpc_id(1, who, slot, spot.xf, spot.ramp)
	return true

func clear(who: int) -> void:
	if host(): _host_clear(who)
	else:
		w.clear_portals(who); _req_clear.rpc_id(1, who)

func interact(who: int) -> String:
	var p: Player = w.players[who]
	if not p.alive or finished: return ""
	if p.holding:
		p.drop(); return "drop"
	var o := p.find_grab()
	var e := p.find_use()
	if e and (o == null or (o.mid() - p.eye()).normalized().dot(p.view_dir()) < (e.global_position + Vector3(0, 0.9, 0) - p.eye()).normalized().dot(p.view_dir())):
		if host(): e.use(who)
		else: _req_use.rpc_id(1, who, w.ents.find(e))
		return "use"
	if o:
		if host(): _host_hold(o.idx, who, o.global_transform, Vector3.ZERO)
		else:
			_apply_hold(o.idx, who, o.global_transform, Vector3.ZERO)
			_req_grab.rpc_id(1, who, o.idx)
		return "grab"
	return ""

func ping(who: int, kind: int) -> void:
	var p: Player = w.players[who]
	var tr := w.trace(p.eye(), p.view_dir(), 100.0, World.SOLID | World.GLASS | World.DOOR | World.OBJ)
	var n: Vector3 = tr.hit.get("normal", -p.view_dir())
	pinged.emit(who, tr.end, n, kind)
	if online(): _ping.rpc(who, tr.end, n, kind)

@rpc("any_peer", "reliable")
func _ping(who: int, pos: Vector3, n: Vector3, kind: int) -> void:
	pinged.emit(who, pos, n, kind)

@rpc("any_peer", "unreliable")
func _fx_shoot(who: int, slot: int, a: Vector3, b: Vector3, ok: bool, n: Vector3) -> void:
	fx.emit("shoot", [who, slot, a, b, ok, n])

# ==================== 主机仲裁 ====================
func _sender_ok(who: int) -> bool:
	return host() and w != null and who >= 0 and who < 3 and Net.owner_of(who) == multiplayer.get_remote_sender_id()

func _host_portal(who: int, slot: int, xf, ramp: String) -> void:
	if xf == null: w.clear_portal(who, slot)
	else: w.set_portal(who, slot, xf, ramp)
	if Net.state == Net.HOST: _portal.rpc(who, slot, xf != null, xf if xf != null else Transform3D.IDENTITY, ramp)

@rpc("any_peer", "reliable")
func _req_portal(who: int, slot: int, xf: Transform3D, ramp: String) -> void:
	if not _sender_ok(who): return
	if w._hits_other(who, slot, xf) or (ramp == "" and not w.portal_fits(xf)):
		# 冲突：以主机为准，把当前状态发回去
		var p := w.portal(who, slot)
		_portal.rpc_id(multiplayer.get_remote_sender_id(), who, slot, p.active, p.xf, p.ramp)
		return
	_host_portal(who, slot, xf, ramp)

@rpc("authority", "reliable")
func _portal(who: int, slot: int, act: bool, xf: Transform3D, ramp: String) -> void:
	if w == null: return
	var p := w.portal(who, slot)
	if not act: w.clear_portal(who, slot)
	elif not p.active or not p.xf.is_equal_approx(xf): w.set_portal(who, slot, xf, ramp)

func _host_clear(who: int) -> void:
	for s in 2:
		if w.portal(who, s).active: _host_portal(who, s, null, "")

@rpc("any_peer", "reliable")
func _req_clear(who: int) -> void:
	if _sender_ok(who): _host_clear(who)

@rpc("any_peer", "reliable")
func _req_use(who: int, e: int) -> void:
	if _sender_ok(who) and e >= 0 and e < w.ents.size(): w.ents[e].use(who)

@rpc("any_peer", "reliable")
func _req_grab(who: int, o: int) -> void:
	if not _sender_ok(who) or o < 0 or o >= w.objs.size(): return
	var b: PhysObj = w.objs[o]
	if not b.alive or b.holder >= 0:
		_hold.rpc_id(multiplayer.get_remote_sender_id(), o, b.holder, b.global_transform, Vector3.ZERO); return
	_host_hold(o, who, b.global_transform, Vector3.ZERO)

@rpc("any_peer", "reliable")
func _req_release(who: int, o: int, xf: Transform3D, v: Vector3) -> void:
	if not _sender_ok(who) or o < 0 or o >= w.objs.size() or w.objs[o].holder != who: return
	_host_hold(o, -1, xf, v)

@rpc("any_peer", "reliable")
func _req_fizz(who: int, o: int) -> void:
	if _sender_ok(who) and o >= 0 and o < w.objs.size() and w.objs[o].holder == who: _fizz_obj(o)

func _fizz_obj(o: int) -> void:
	var h: int = w.objs[o].holder
	w.objs[o].destroy("fizz")
	if Net.state == Net.HOST and h >= 0: _hold.rpc(o, -1, Transform3D.IDENTITY, Vector3.ZERO)

func _host_hold(o: int, who: int, xf: Transform3D, v: Vector3) -> void:
	_apply_hold(o, who, xf, v)
	if Net.state == Net.HOST: _hold.rpc(o, who, xf, v)

@rpc("authority", "reliable")
func _hold(o: int, who: int, xf: Transform3D, v: Vector3) -> void:
	if w == null or o >= w.objs.size(): return
	var b: PhysObj = w.objs[o]
	if b.holder == who: return
	_apply_hold(o, who, xf, v, false)

func _apply_hold(o: int, who: int, xf: Transform3D, v: Vector3, mine := true) -> void:
	var b: PhysObj = w.objs[o]
	if b.holder >= 0: w.players[b.holder].holding = null
	b.holder = who
	b.collision_layer = World.HELD if who >= 0 else World.OBJ
	if who >= 0:
		var p: Player = w.players[who]
		if p.holding and p.holding != b: p.holding.holder = -1
		p.holding = b
		p.hold_xf = b.global_transform
		p.hold_yaw = p.yaw; p.hold_rot = 0.0
		if p.is_local: p._hold(0.0)
		fx.emit("grab", [who, o])
	else:
		if xf != Transform3D.IDENTITY and b.alive:
			b._put(xf)
			b.prev = b.mid(); b.pvel = v; b.tip = 0.0
			b.tele += 1
			if host():
				b.freeze = false
				b.linear_velocity = v; b.angular_velocity = Vector3.ZERO
			elif mine:
				b.freeze = false
				b.linear_velocity = v; b.local_sim = 0.35
		fx.emit("release", [o])

func _on_event(k: String, a: Array) -> void:
	match k:
		"req_release":
			if host(): _host_hold(a[1], -1, a[2], a[3])
			else:
				_apply_hold(a[1], -1, a[2], a[3])
				_req_release.rpc_id(1, a[0], a[1], a[2], a[3])
		"req_clear": clear(a[0])
		"req_fizz_obj":
			if host(): _fizz_obj(a[1])
			else: _req_fizz.rpc_id(1, a[0], a[1])
		"obj_die":
			var h = null
			for p in w.players:
				if p.holding and p.holding.idx == a[0]: p.holding = null
			if Net.state == Net.HOST: _hold.rpc(a[0], -1, Transform3D.IDENTITY, Vector3.ZERO)
			fx.emit(k, a)
		"die":
			w.stats.deaths += 1
			if online(): _fx_die.rpc(a[0], a[1], a[2])
			fx.emit(k, a)
		_: fx.emit(k, a)

@rpc("any_peer", "reliable")
func _fx_die(who: int, pos: Vector3, why: String) -> void:
	if w: w.stats.deaths += 1
	fx.emit("die", [who, pos, why])

@rpc("authority", "reliable")
func _paint(k: Array, g: int) -> void:
	if w: w.set_paint(k, g)

func _on_finish() -> void:
	finished = true
	var st := {"time": elapsed, "deaths": w.stats.deaths, "portals": w.stats.portals, "level": level}
	if Net.state == Net.HOST: _done.rpc(st)
	level_done.emit(st)

@rpc("authority", "reliable")
func _done(st: Dictionary) -> void:
	finished = true
	if w: w.done = true
	level_done.emit(st)

# ==================== 同步 ====================
func _physics_process(dt: float) -> void:
	if w == null or not w.started: return
	clock += dt
	if not finished: elapsed += dt
	for i in 3: shot_cd[i] = maxf(0.0, shot_cd[i] - dt)
	if not online(): return
	if host(): _host_sample()
	else: _client_sample()
	send_t += dt
	if send_t >= RATE - 0.001:
		send_t = 0.0
		if host(): _snap.rpc(_pack())
		else:
			var c := Net.my_char()
			if c >= 0: _state.rpc_id(1, seq, c, clock, _pack_player(w.players[c]))
	slow_t += dt
	if host() and slow_t > 1.0:
		slow_t = 0.0
		_slow.rpc(w.time, _ent_states())

func _pack_player(p: Player) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(int(p.alive) | int(p.grounded) << 1 | int(p.in_funnel) << 2)
	b.put_u8(p.tele & 255)
	b.put_float(p.global_position.x); b.put_float(p.global_position.y); b.put_float(p.global_position.z)
	b.put_half(wrapf(p.yaw, -PI, PI)); b.put_half(p.pitch); b.put_half(wrapf(p.hold_yaw, -PI, PI))
	b.put_u8(clampi(int(p.hp), 0, 100))
	return b.data_array

func _read_player(b: StreamPeerBuffer) -> Dictionary:
	var f := b.get_u8()
	return {"f": f, "tele": b.get_u8(), "p": Vector3(b.get_float(), b.get_float(), b.get_float()),
		"yaw": b.get_half(), "pitch": b.get_half(), "hy": b.get_half(), "hp": b.get_u8()}

func _pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(seq & 255)
	b.put_float(clock)
	b.put_u64(w.sig_mask())
	for p in w.players: b.put_data(_pack_player(p))
	b.put_u8(w.objs.size())
	for o: PhysObj in w.objs:
		b.put_u8(int(o.alive) | int(o.broken) << 1 | o.coat << 2)
		b.put_u8(o.tele & 255)
		if o.alive:
			var t := o.global_transform
			b.put_float(t.origin.x); b.put_float(t.origin.y); b.put_float(t.origin.z)
			var q := t.basis.get_rotation_quaternion()
			b.put_half(q.x); b.put_half(q.y); b.put_half(q.z); b.put_half(q.w)
	b.put_u8(w.orbs.size())
	for id in w.orbs:
		var o: Dictionary = w.orbs[id]
		b.put_u8(w.ents.find(w.ent_by_id[id]))
		b.put_float(o.p.x); b.put_float(o.p.y); b.put_float(o.p.z)
		b.put_half(o.v.x); b.put_half(o.v.y); b.put_half(o.v.z); b.put_half(o.t)
	return b.data_array

@rpc("authority", "unreliable_ordered", "call_remote", 1)
func _snap(d: PackedByteArray) -> void:
	if w == null: return
	var b := StreamPeerBuffer.new(); b.data_array = d
	if b.get_u8() != seq & 255: return
	var t := b.get_float()
	var s := {"pl": [], "ob": []}
	w.apply_mask(b.get_u64())
	for i in 3: s.pl.append(_read_player(b))
	for i in b.get_u8():
		var f := b.get_u8()
		var o := {"f": f, "tele": b.get_u8()}
		if f & 1:
			o.p = Vector3(b.get_float(), b.get_float(), b.get_float())
			o.q = Quaternion(b.get_half(), b.get_half(), b.get_half(), b.get_half()).normalized()
		s.ob.append(o)
	var seen := {}
	for i in b.get_u8():
		var e = w.ents[b.get_u8()]
		seen[e.id] = {"p": Vector3(b.get_float(), b.get_float(), b.get_float()), "v": Vector3(b.get_half(), b.get_half(), b.get_half()), "t": b.get_half()}
	w.orbs = seen
	var o2 := clock - t
	off = o2 if off == INF or o2 < off else off + (o2 - off) * 0.02
	buf.append([t, s])
	if buf.size() > 40: buf.pop_front()

static func _pick(bf: Array, t: float) -> Array:
	## 返回 [a, b, f]
	while bf.size() > 2 and bf[1][0] <= t: bf.pop_front()
	if bf.size() == 1: return [bf[0][1], bf[0][1], 0.0]
	var d: float = bf[1][0] - bf[0][0]
	return [bf[0][1], bf[1][1], clampf((t - bf[0][0]) / maxf(d, 0.001), 0.0, 1.15)]

func _client_sample() -> void:
	if buf.is_empty(): return
	var k := _pick(buf, clock - off - DELAY)
	for c in 3:
		if not w.players[c].is_local: _apply_player(w.players[c], k[0].pl[c], k[1].pl[c], k[2])
	for i in mini(w.objs.size(), k[1].ob.size()):
		var o: PhysObj = w.objs[i]
		var a: Dictionary = k[0].ob[i]; var b: Dictionary = k[1].ob[i]
		var s := b if k[2] > 0.5 or a.f & 1 == 0 else a
		var al: bool = s.f & 1 == 1
		if al != o.alive:
			o.alive = al
			if al:
				o.burnt = 0.0; o.net_has = false
				_on_event("obj_spawn", [i, s.p])
			else:
				_on_event("obj_die", [i, o.global_position, "net"])
				o._put(Transform3D(Basis.IDENTITY, o.home - Vector3(0, 200, 0)))
		var br: bool = s.f >> 1 & 1 == 1
		if br and not o.broken: fx.emit("turret_off", [i, o.global_position])
		o.broken = br
		o.set_coat(s.f >> 2)
		if not al: continue
		if a.f & 1 and b.f & 1 and a.tele == b.tele:
			o.net_xf = Transform3D(Basis(a.q.slerp(b.q, minf(k[2], 1.0))), a.p.lerp(b.p, k[2]))
		else: o.net_xf = Transform3D(Basis(s.q), s.p)
		o.net_has = true

func _apply_player(p: Player, a: Dictionary, b: Dictionary, f: float) -> void:
	var s := b if f > 0.5 else a
	var was := p.global_position
	if a.tele == b.tele:
		p.global_position = a.p.lerp(b.p, f)
		p.yaw = lerp_angle(a.yaw, b.yaw, minf(f, 1.0)); p.pitch = lerpf(a.pitch, b.pitch, minf(f, 1.0))
	else:
		p.global_position = s.p; p.yaw = s.yaw; p.pitch = s.pitch
	if p.tele != s.tele: p.tele = s.tele
	else: p.vel = p.vel.lerp((p.global_position - was) * 60.0, 0.3)
	p.alive = s.f & 1 == 1
	p.grounded = s.f >> 1 & 1 == 1
	p.in_funnel = s.f >> 2 & 1 == 1
	p.hp = s.hp
	if p.holding:
		if not p.holding.alive: p.holding = null
		else:
			var dir := Basis.from_euler(Vector3(clampf(p.pitch, -1.1, 0.9), p.yaw, 0)) * Vector3.FORWARD
			var r := p._cast(p.eye() - Vector3(0, 0.3, 0), dir, p.hold_d)
			var pos: Vector3 = r.p
			if p.holding.kind == "turret": pos.y -= 0.6
			p.hold_xf = Transform3D(Basis(Vector3.UP, s.hy), pos)

@rpc("any_peer", "unreliable_ordered", "call_remote", 2)
func _state(s: int, c: int, t: float, d: PackedByteArray) -> void:
	if s != seq or not _sender_ok(c): return
	var b := StreamPeerBuffer.new(); b.data_array = d
	var o2 := clock - t
	poff[c] = o2 if poff[c] == INF or o2 < poff[c] or absf(o2 - poff[c]) > 2.0 else poff[c] + (o2 - poff[c]) * 0.02
	if not pbuf[c].is_empty() and pbuf[c][-1][0] >= t: pbuf[c] = []
	pbuf[c].append([t, _read_player(b)])
	if pbuf[c].size() > 40: pbuf[c].pop_front()

func _host_sample() -> void:
	for c in 3:
		if w.players[c].is_local or pbuf[c].is_empty(): continue
		var k := _pick(pbuf[c], clock - poff[c] - DELAY)
		_apply_player(w.players[c], k[0], k[1], k[2])

func _ent_states() -> Array:
	var out := []
	for e in w.ents: out.append(e.save_state())
	return out

@rpc("authority", "unreliable_ordered", "call_remote", 1)
func _slow(t: float, st: Array) -> void:
	if w == null or st.size() != w.ents.size(): return
	w.time = t + 0.03
	for i in st.size():
		if st[i] != null: w.ents[i].load_state(st[i])

# ==================== 中途加入 ====================
func _late_join(id: int) -> void:
	if not host() or w == null or Net.in_level < 0: return
	_load.rpc_id(id, level, seq)
	for p in w.portals:
		if p.active: _portal.rpc_id(id, p.who, p.slot, true, p.xf, p.ramp)
	var by := {}
	for k in w.paint:
		if not by.has(w.paint[k]): by[w.paint[k]] = []
		by[w.paint[k]].append(k)
	for g in by:
		for i in range(0, by[g].size(), 60): _paint.rpc_id(id, by[g].slice(i, i + 60), g)
	for o in w.objs:
		if o.holder >= 0: _hold.rpc_id(id, o.idx, o.holder, o.global_transform, Vector3.ZERO)
	_slow.rpc_id(id, w.time, _ent_states())
	var c := Net.ctrl.find(id)
	if c >= 0: _resume.rpc_id(id, c, w.players[c].global_position, w.players[c].respawn_at, elapsed)

@rpc("authority", "reliable")
func _resume(c: int, pos: Vector3, resp: Vector3, el: float) -> void:
	if w == null: return
	var p: Player = w.players[c]
	p.spawn(pos, p.yaw); p.respawn_at = resp; elapsed = el
