extends Node
## 联机层：ENet，一人开房当主机，另外两人用主机的虚拟局域网 IP 加入。
## 谜题状态只在主机上结算；每个人对自己身体的走位有决定权；格子变化走可靠通道，姿态走不可靠通道。

signal roster_changed
signal connected
signal connect_failed(reason: String)
signal disconnected(reason: String)
signal start_level(id: String, snap: Array, poses: Array, gen: int)
signal to_lobby
signal state(snap: Array, events: Array)
signal poses(data: Array)
signal pinged(slot: int, at: Vector3)
signal won
signal act(peer: int, body: int, op: Array)
signal cell(peer: int, body: int, c: Array)
signal pose(peer: int, body: int, p: Array)
signal reset_requested(peer: int)
signal bot(i: int)
signal request_level(id: String)

var port := 27183
const VERSION := 1

var hosting := false
var active := false ## 处于房间中（含单机）
var solo := false
var names := {} ## peer -> 名字
var uids := {} ## peer -> 本机标识
var owner_of := [0, 0, 0] ## 每个身体由哪个 peer 控制；0 = 无人
var level_id := ""
var gen := 0 ## 第几局；用来丢弃上一局迟到的消息
var discovery := Discovery.new()
var _last_ip := ""
var _retry := 0
var _want := false

func _ready() -> void:
	add_child(discovery)
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_peer_lost)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)

func me() -> int:
	return 1 if solo else multiplayer.get_unique_id()

func is_host() -> bool:
	return solo or hosting

## 客户端此刻能否向主机发消息（断线重连期间不能）
func online() -> bool:
	return is_host() or multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

# ———— 建立 / 加入 ————

func host() -> String:
	leave()
	var p := ENetMultiplayerPeer.new()
	var e := p.create_server(port, 5) # 多留几个连接位：掉线的旧连接超时之前，本人就能重新进来
	if e != OK:
		return "无法监听端口 %d（%s）" % [port, error_string(e)]
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	hosting = true
	active = true
	names = {1: Prefs.player_name}
	owner_of = [1, 0, 0]
	discovery.serve(func(): return {"name": Prefs.player_name, "n": names.size(), "level": level_id})
	roster_changed.emit()
	return ""

func start_solo() -> void:
	leave()
	solo = true
	active = true
	names = {1: Prefs.player_name}
	owner_of = [1, 0, 0]
	roster_changed.emit()

func join(ip: String) -> String:
	leave()
	_last_ip = ip
	_want = true
	return _connect()

func _connect() -> String:
	var p := ENetMultiplayerPeer.new()
	var e := p.create_client(_last_ip, port)
	if e != OK:
		return "地址无效：%s" % _last_ip
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	if p.get_peer(1):
		p.get_peer(1).set_timeout(32, 4000, 8000) # 连不上时几秒内就给出结果
	multiplayer.multiplayer_peer = p
	return ""

func leave() -> void:
	if hosting and names.size() > 1:
		sv_refuse.rpc("主机关闭了房间")
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).host.flush()
	_want = false
	_retry = 0
	discovery.stop()
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	hosting = false
	solo = false
	active = false
	names = {}
	uids = {}
	owner_of = [0, 0, 0]
	level_id = ""

func _patient(id: int) -> void:
	# 手机切后台、虚拟网络抖动时不要立刻断线
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p and p.get_peer(id):
		p.get_peer(id).set_timeout(64, 12000, 30000)

func _on_peer(id: int) -> void:
	# 客户端也会收到其他客户端的上线通知，但只与主机有直接连接
	if hosting or id == 1:
		_patient(id)

func _on_connected() -> void:
	active = true
	_retry = 0
	cl_hello.rpc_id(1, VERSION, Prefs.player_name, Prefs.uid)

func _on_failed() -> void:
	if _want and _retry > 0 and _retry < 6:
		_reconnect()
		return
	leave()
	connect_failed.emit("连不上主机。请确认：三台手机的蒲公英都显示在线、IP 填的是主机的虚拟 IP、主机已创建房间。")

func _on_server_lost() -> void:
	if _want:
		_reconnect()

func _reconnect() -> void:
	_retry += 1
	if _retry >= 6:
		leave()
		disconnected.emit("与主机的连接已断开")
		return
	disconnected.emit("")
	await get_tree().create_timer(1.5).timeout
	if _want:
		_connect()

func _on_peer_lost(id: int) -> void:
	if not hosting or not names.has(id):
		return
	names.erase(id)
	uids.erase(id)
	for b in 3:
		if owner_of[b] == id:
			owner_of[b] = 0
	_push_roster()

func _push_roster() -> void:
	sv_roster.rpc(names, owner_of)
	roster_changed.emit()

@rpc("any_peer", "reliable")
func cl_hello(ver: int, nm: String, uid: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if ver != VERSION:
		sv_refuse.rpc_id(id, "游戏版本不一致，请三人安装同一个安装包")
		return
	# 同一台手机重新连上来：直接接回原来的身体，不必等旧连接超时
	for old in uids.keys():
		if uids[old] == uid and old != id:
			for k in 3:
				if owner_of[k] == old:
					owner_of[k] = id
			names.erase(old)
			uids.erase(old)
			multiplayer.multiplayer_peer.disconnect_peer(old, true)
	if not owner_of.has(id):
		var b := owner_of.find(0)
		if b < 0:
			sv_refuse.rpc_id(id, "房间已经满三个人了")
			return
		owner_of[b] = id
	names[id] = nm.substr(0, 12)
	uids[id] = uid
	_push_roster()
	if level_id != "":
		_late_join.call_deferred(id)

var late_provider := Callable() ## 返回 [snap, poses]
func _late_join(id: int) -> void:
	if late_provider.is_valid():
		var r: Array = late_provider.call()
		sv_start.rpc_id(id, level_id, r[0], r[1], gen)

@rpc("authority", "reliable")
func sv_refuse(why: String) -> void:
	leave()
	connect_failed.emit(why)

@rpc("authority", "reliable")
func sv_roster(nm: Dictionary, ow: Array) -> void:
	var first := not names.has(me())
	names = nm
	owner_of = ow
	if first:
		Prefs.remember_ip(_last_ip)
		connected.emit()
	roster_changed.emit()

# ———— 主机 -> 所有人 ————

func broadcast_start(id: String, snap: Array, ps: Array) -> void:
	level_id = id
	gen += 1
	if not solo:
		sv_start.rpc(id, snap, ps, gen)
	start_level.emit(id, snap, ps, gen)

@rpc("authority", "reliable")
func sv_start(id: String, snap: Array, ps: Array, g: int) -> void:
	level_id = id
	gen = g
	start_level.emit(id, snap, ps, g)

func broadcast_lobby() -> void:
	level_id = ""
	if not solo:
		sv_lobby.rpc()
	to_lobby.emit()

@rpc("authority", "reliable")
func sv_lobby() -> void:
	level_id = ""
	to_lobby.emit()

func broadcast_state(snap: Array, events: Array) -> void:
	if not solo:
		sv_state.rpc(snap, events)

@rpc("authority", "reliable")
func sv_state(snap: Array, events: Array) -> void:
	state.emit(snap, events)

func broadcast_poses(d: Array) -> void:
	if not solo:
		sv_poses.rpc(d)

@rpc("authority", "unreliable_ordered", "call_remote", 1)
func sv_poses(d: Array) -> void:
	poses.emit(d)

func broadcast_win() -> void:
	if not solo:
		sv_win.rpc()
	won.emit()

@rpc("authority", "reliable")
func sv_win() -> void:
	won.emit()

# ———— 玩家 -> 主机 ————

func send_act(body: int, op: Array) -> void:
	if is_host():
		act.emit(me(), body, op)
	elif online():
		cl_act.rpc_id(1, body, op)

@rpc("any_peer", "reliable")
func cl_act(body: int, op: Array) -> void:
	act.emit(multiplayer.get_remote_sender_id(), body, op)

func send_cell(body: int, c: Array) -> void:
	if is_host():
		cell.emit(me(), body, c)
	elif online():
		cl_cell.rpc_id(1, body, c)

@rpc("any_peer", "reliable")
func cl_cell(body: int, c: Array) -> void:
	cell.emit(multiplayer.get_remote_sender_id(), body, c)

func send_pose(body: int, p: Array) -> void:
	if not is_host() and online():
		cl_pose.rpc_id(1, body, p)

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func cl_pose(body: int, p: Array) -> void:
	pose.emit(multiplayer.get_remote_sender_id(), body, p)

func send_reset() -> void:
	if is_host():
		reset_requested.emit(me())
	elif online():
		cl_reset.rpc_id(1)

@rpc("any_peer", "reliable")
func cl_reset() -> void:
	reset_requested.emit(multiplayer.get_remote_sender_id())

func send_ping(slot: int, at: Vector3) -> void:
	pinged.emit(slot, at)
	if not solo and online():
		any_ping.rpc(slot, at)

@rpc("any_peer", "reliable")
func any_ping(slot: int, at: Vector3) -> void:
	pinged.emit(slot, at)

## 切换到一个无人控制的身体
func take_body(b: int) -> void:
	if is_host():
		_take(me(), b)
	elif online():
		cl_take.rpc_id(1, b)

@rpc("any_peer", "reliable")
func cl_take(b: int) -> void:
	_take(multiplayer.get_remote_sender_id(), b)

func _take(peer: int, b: int) -> void:
	if b < 0 or b > 2 or owner_of[b] != 0:
		return
	for k in 3:
		if owner_of[k] == peer:
			owner_of[k] = 0
	owner_of[b] = peer
	if solo:
		roster_changed.emit()
	else:
		_push_roster()

func my_body() -> int:
	return owner_of.find(me())

# ———— 自动化测试用：按求解脚本依次行动 ————
func bot_step(i: int) -> void:
	bot.emit(i)
	if not solo:
		any_bot.rpc(i)

@rpc("any_peer", "reliable")
func any_bot(i: int) -> void:
	bot.emit(i)
