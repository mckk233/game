extends Node
## 直连 ENet(UDP)。贝锐蒲公英等虚拟局域网下直接输入房主的虚拟 IP 即可
signal roster_changed
signal joined
signal left(reason: String)
signal peer_gone(pid: int)
signal peer_ready(pid: int)
signal found(info: Dictionary)
var players := {}      # pid -> {name, uid, slot}
var active := false
var kick_reason := ""
var last_ip := ""
var info := {level=1, phase="hub"}
var _udp: PacketPeerUDP
var _scan: PacketPeerUDP
var _q := []
var _scan_t := 0.0
var _retry := 0
var _retry_t := 0.0
var was_in := false
func me() -> int:
	return multiplayer.get_unique_id() if active else 1
func host() -> bool:
	return not active or multiplayer.is_server()
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_ok)
	multiplayer.connection_failed.connect(func(): _fail("连接失败：请确认双方蒲公英都在线、房主已开房、IP 是房主的虚拟 IP"))
	multiplayer.server_disconnected.connect(func(): _fail(kick_reason if kick_reason != "" else "与房主断开连接"))
	multiplayer.peer_disconnected.connect(func(id): if host() and players.has(id): players.erase(id); _push(); peer_gone.emit(id))
	multiplayer.peer_connected.connect(func(id): _tmo(id))
func _tmo(id: int) -> void:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if (host() or id == 1) and p and p.get_peer(id):
		p.get_peer(id).set_timeout(64, 20000, 45000)   # 切到语音软件一会儿也不会掉线
func create(port := Data.PORT) -> String:
	close()
	var p := ENetMultiplayerPeer.new()
	var e := p.create_server(port, Data.MAXP - 1, 4)
	if e != OK:
		return "开房失败：端口 %d 被占用（错误 %d）" % [port, e]
	multiplayer.multiplayer_peer = p
	active = true
	players = {1: {name=Store.s.name, uid=Store.s.uid, slot=0}}
	_udp = PacketPeerUDP.new()
	if _udp.bind(port + 1) != OK:
		_udp = null
	roster_changed.emit()
	return ""
func join(ip: String, port := Data.PORT) -> String:
	close()
	last_ip = ip
	kick_reason = ""
	var p := ENetMultiplayerPeer.new()
	var e := p.create_client(ip, port, 4)
	if e != OK:
		return "地址无效：" + ip
	multiplayer.multiplayer_peer = p
	active = true
	return ""
func close() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	players = {}
	_udp = null
	was_in = false
	_retry = 0
func _ok() -> void:
	_reg.rpc_id(1, Data.PROTO, Store.s.name, Store.s.uid)
func _fail(r: String) -> void:
	var w := was_in or _retry > 0
	var n := _retry
	close()
	if w and kick_reason == "" and n < 6:
		_retry = n + 1
		_retry_t = 2.0
		left.emit("掉线了，正在重连… (%d/6)" % _retry)
	else:
		left.emit(r)
func cancel() -> void:
	_retry = 0
	close()
func retrying() -> bool:
	return _retry > 0
@rpc("any_peer", "call_remote", "reliable")
func _reg(proto: int, nm: String, uid: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if proto != Data.PROTO:
		_kick(id, "版本不一致，请三人安装同一个 APK")
		return
	# 同一台设备重连：顶掉旧连接
	for k in players.keys():
		if players[k].uid == uid and k != id:
			players.erase(k)
			peer_gone.emit(k)
			if k != 1:
				multiplayer.multiplayer_peer.disconnect_peer(k)
	var used := []
	for k in players:
		used.append(players[k].slot)
	var s := 0
	while s in used:
		s += 1
	if s >= Data.MAXP:
		_kick(id, "房间已满（3人）")
		return
	players[id] = {name=nm.strip_edges().left(8), uid=uid, slot=s}
	_push()
	_welcome.rpc_id(id)
	peer_ready.emit(id)
func _kick(id: int, r: String) -> void:
	_kicked.rpc_id(id, r)
	await get_tree().create_timer(.6).timeout
	if active and multiplayer.is_server() and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)
@rpc("authority", "call_remote", "reliable")
func _kicked(r: String) -> void:
	kick_reason = r
@rpc("authority", "call_remote", "reliable")
func _welcome() -> void:
	was_in = true
	_retry = 0
	Store.add_ip(last_ip)
	joined.emit()
func _push() -> void:
	_roster.rpc(players)
	roster_changed.emit()
@rpc("authority", "call_remote", "reliable")
func _roster(p: Dictionary) -> void:
	players = p
	roster_changed.emit()
# ---------- 本机 IP 与自动搜房 ----------
func local_ips() -> Array:
	var o := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			o.append(a)
	return o
func scan() -> void:
	_scan = PacketPeerUDP.new()
	_scan.set_broadcast_enabled(true)
	_scan.bind(0)
	_q = Store.s.ips.duplicate()
	_q.append("255.255.255.255")
	_scan_t = 4.0
	for a in local_ips():
		var b: String = a.substr(0, a.rfind(".") + 1)
		for i in range(1, 255):
			if b + str(i) != a:
				_q.append(b + str(i))
func scanning() -> bool:
	return _scan != null
func _process(d: float) -> void:
	if _udp:
		while _udp.get_available_packet_count() > 0:
			var pk := _udp.get_packet().get_string_from_utf8()
			if pk == "FOGHAUL?":
				_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
				_udp.put_packet(JSON.stringify({g="foghaul", name=Store.s.name, n=players.size(), level=info.level, ver=Data.PROTO}).to_utf8_buffer())
	if _scan:
		_scan_t -= d
		for i in 6:
			if _q.size():
				_scan.set_dest_address(_q.pop_front(), Data.PORT + 1)
				_scan.put_packet("FOGHAUL?".to_utf8_buffer())
		if _q.size():
			_scan_t = maxf(_scan_t, 1.5)
		while _scan.get_available_packet_count() > 0:
			var j = JSON.parse_string(_scan.get_packet().get_string_from_utf8())
			if j is Dictionary and j.get("g", "") == "foghaul":
				j.ip = _scan.get_packet_ip()
				found.emit(j)
		if _scan_t <= 0:
			_scan = null
	if _retry > 0 and not active:
		_retry_t -= d
		if _retry_t <= 0:
			var n := _retry
			join(last_ip)
			_retry = n
func rtt() -> int:
	if host() or not active:
		return 0
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	return int(p.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if p and p.get_peer(1) else 0
