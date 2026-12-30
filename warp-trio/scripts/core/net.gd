extends Node
## 联机层 (autoload "Net")：ENet 主机权威 + 房间发现 + 断线重连。
## 蒲公英/局域网内直接用虚拟 IP 连接，默认端口 24575 (UDP)，发现端口 24576。

signal roster_changed
signal joined
signal failed(msg: String)
signal lost(msg: String)
signal rooms_changed
signal chat(who: int, text: String)

const PORT := 24575
const DISC := 24576
const VER := 1

enum {OFF, HOST, CLIENT, CONNECTING}
var state := OFF
var port := PORT                 # 测试时可改
var uid := ""
var my_name := "玩家"
var roster := {}                 # peer -> {uid,name,ch}
var ctrl := [0, 0, 0]            # 每个角色由哪个 peer 操控(0=空闲，由主机托管)
var host_ip := ""
var rooms := {}                  # ip -> {name, n, lvl, t}
var ping_ms := 0
var in_level := -1
var _udp: PacketPeerUDP
var _probe: PacketPeerUDP
var _retry := 0
var _retry_t := 0.0
var _conn_t := 0.0
var _ping_t := 0.0
var _known := {}                 # uid -> 角色(重连用)
var auto_retry := false

func _ready() -> void:
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_conn_failed)
	multiplayer.server_disconnected.connect(_server_gone)
	process_mode = Node.PROCESS_MODE_ALWAYS

func me() -> int:
	return multiplayer.get_unique_id() if state != OFF else 1

func is_host() -> bool:
	return state == OFF or state == HOST

func my_char() -> int:
	return ctrl.find(me())

func owner_of(ch: int) -> int:
	return ctrl[ch] if ctrl[ch] != 0 else 1

func name_of(ch: int) -> String:
	var p: int = ctrl[ch]
	return roster[p].name if p != 0 and roster.has(p) else "空闲"

func humans() -> int:
	return ctrl.filter(func(x): return x != 0).size()

# ---------------- 建房/加入 ----------------
func host() -> String:
	leave()
	var p := ENetMultiplayerPeer.new()
	var e := p.create_server(port, 4, 3)
	if e != OK:
		return "无法占用端口 %d (错误 %d)，请检查是否已有房间在运行" % [PORT, e]
	multiplayer.multiplayer_peer = p
	state = HOST
	_known = {}
	roster = {1: {"uid": uid, "name": my_name, "ch": 0}}
	ctrl = [1, 0, 0]
	_udp = PacketPeerUDP.new()
	if _udp.bind(DISC, "0.0.0.0") != OK: _udp = null
	roster_changed.emit()
	return ""

func solo() -> void:
	leave()
	roster = {1: {"uid": uid, "name": my_name, "ch": 0}}
	ctrl = [1, 0, 0]
	roster_changed.emit()

func join(ip: String) -> String:
	ip = ip.strip_edges()
	var pt := PORT
	if ip.contains(":"):
		pt = int(ip.get_slice(":", 1)); ip = ip.get_slice(":", 0)
	if not ip.is_valid_ip_address():
		return "IP 地址格式不对"
	var again := auto_retry
	leave()
	auto_retry = again
	host_ip = ip if pt == PORT else "%s:%d" % [ip, pt]
	var p := ENetMultiplayerPeer.new()
	var e := p.create_client(ip, pt, 3)
	if e != OK:
		return "连接初始化失败 (错误 %d)" % e
	multiplayer.multiplayer_peer = p
	state = CONNECTING
	_conn_t = 0.0
	return ""

func leave() -> void:
	auto_retry = false; _retry = 0
	if state != OFF:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _udp: _udp.close()
	_udp = null
	state = OFF
	in_level = -1
	roster = {}; ctrl = [0, 0, 0]; ping_ms = 0

func _tune(id: int) -> void:
	## 手机切后台会暂停收发包，放宽超时
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p:
		var pp := p.get_peer(id)
		if pp: pp.set_timeout(64, 15000, 45000)

func _connected() -> void:
	_tune(1)
	_hello.rpc_id(1, uid, my_name, VER)

func _conn_failed() -> void:
	if auto_retry: _schedule(); return
	leave()
	failed.emit("连接失败：请确认双方都已开启蒲公英，且 IP 是房主的虚拟 IP")

func _server_gone() -> void:
	if auto_retry or in_level >= -1:
		_schedule()
		lost.emit("与房主断开，正在重连…")

func _schedule() -> void:
	_retry += 1
	if _retry > 20:
		leave(); lost.emit("")
		failed.emit("重连失败，房间可能已关闭"); return
	auto_retry = true
	_retry_t = 2.0

func _peer_left(id: int) -> void:
	if not is_host(): return
	if roster.has(id):
		var c := ctrl.find(id)
		if c >= 0:
			_known[roster[id].uid] = c
			ctrl[c] = 0
		roster.erase(id)
		_push()

@rpc("any_peer", "reliable")
func _hello(u: String, n: String, v: int) -> void:
	if not is_host(): return
	var id := multiplayer.get_remote_sender_id()
	_tune(id)
	if v != VER:
		_reject.rpc_id(id, "版本不一致，请三个人安装同一个安装包"); return
	# 同一设备重连: 踢掉旧连接占位
	for p in roster.keys():
		if roster[p].uid == u and p != 1:
			var oc := ctrl.find(p)
			if oc >= 0: ctrl[oc] = 0; _known[u] = oc
			roster.erase(p)
	var want: int = _known.get(u, -1)
	var ch := want if want >= 0 and ctrl[want] == 0 else ctrl.find(0)
	if ch < 0:
		_reject.rpc_id(id, "房间已满 (3人)"); return
	ctrl[ch] = id
	roster[id] = {"uid": u, "name": n.left(12), "ch": ch}
	_welcome.rpc_id(id)
	_push()
	peer_ready.emit(id)

signal peer_ready(id: int)

@rpc("authority", "reliable")
func _reject(msg: String) -> void:
	auto_retry = false
	leave()
	failed.emit(msg)

@rpc("authority", "reliable")
func _welcome() -> void:
	state = CLIENT
	auto_retry = true; _retry = 0
	joined.emit()

func _push() -> void:
	roster_changed.emit()
	if state == HOST: _roster.rpc(roster, ctrl)

@rpc("authority", "reliable")
func _roster(r: Dictionary, c: Array) -> void:
	roster = r; ctrl = c
	roster_changed.emit()

# ---------------- 切换角色(人数不足 3 人时) ----------------
func switch_to(ch: int) -> void:
	if ch < 0 or ch > 2 or ctrl[ch] != 0: return
	if is_host(): _do_switch(me(), ch)
	else: _req_switch.rpc_id(1, ch)

@rpc("any_peer", "reliable")
func _req_switch(ch: int) -> void:
	if is_host(): _do_switch(multiplayer.get_remote_sender_id(), ch)

func _do_switch(id: int, ch: int) -> void:
	if ctrl[ch] != 0: return
	var o := ctrl.find(id)
	if o >= 0: ctrl[o] = 0
	ctrl[ch] = id
	if roster.has(id): roster[id].ch = ch
	_push()

func next_free() -> int:
	var c := my_char()
	for i: int in [1, 2]:
		var k: int = (c + i) % 3
		if ctrl[k] == 0: return k
	return -1

# ---------------- 快捷聊天 ----------------
func say(text: String) -> void:
	var c := my_char()
	chat.emit(c, text)
	if state != OFF: _say.rpc(c, text)

@rpc("any_peer", "reliable")
func _say(c: int, text: String) -> void:
	chat.emit(clampi(c, 0, 2), text.left(40))

# ---------------- 房间发现 ----------------
func local_ips() -> Array:
	## 返回 [ip, 说明]，虚拟网卡(tun/ppp/蒲公英网段)排在前面
	var out := []
	for i in IP.get_local_interfaces():
		var nm: String = str(i.get("friendly", "")) + " " + str(i.get("name", ""))
		for a: String in i.addresses:
			if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."): continue
			var low := nm.to_lower()
			var vpn := low.contains("tun") or low.contains("ppp") or low.contains("oray") or low.contains("pgy") or low.contains("tap") or a.begins_with("172.16.")
			var kind := "蒲公英/VPN" if vpn else ("WiFi/局域网" if low.contains("wlan") or a.begins_with("192.168.") else "其他网卡")
			out.append([a, kind, vpn])
	out.sort_custom(func(x, y): return int(x[2]) > int(y[2]))
	return out

func scan() -> void:
	## 向每个本机网段逐个单播探测 —— 三层 VPN 不转发广播也能搜到
	rooms = {}
	rooms_changed.emit()
	if _probe: _probe.close()
	_probe = PacketPeerUDP.new()
	_probe.set_broadcast_enabled(true)
	if _probe.bind(0, "0.0.0.0") != OK: _probe = null; return
	var msg := "WTRIO?%d" % VER
	for ip in local_ips():
		var pre: String = ip[0].substr(0, ip[0].rfind("."))
		for k: int in range(1, 256):
			_probe.set_dest_address("%s.%d" % [pre, k], DISC)
			_probe.put_packet(msg.to_utf8_buffer())

func _process(dt: float) -> void:
	if _udp:
		while _udp.get_available_packet_count() > 0:
			var s := _udp.get_packet().get_string_from_utf8()
			if s.begins_with("WTRIO?"):
				_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
				_udp.put_packet(("WTRIO!" + JSON.stringify({"name": my_name, "n": roster.size(), "lvl": in_level})).to_utf8_buffer())
	if _probe:
		while _probe.get_available_packet_count() > 0:
			var s := _probe.get_packet().get_string_from_utf8()
			var ip := _probe.get_packet_ip()
			if s.begins_with("WTRIO!"):
				var j = JSON.parse_string(s.substr(6))
				if j is Dictionary:
					rooms[ip] = {"name": str(j.get("name", "?")).left(12), "n": int(j.get("n", 0)), "lvl": int(j.get("lvl", -1))}
					rooms_changed.emit()
	if state == CONNECTING:
		_conn_t += dt
		if _conn_t > 12.0:
			if auto_retry: _schedule(); state = OFF; multiplayer.multiplayer_peer.close(); multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
			else:
				leave()
				failed.emit("连接超时：检查蒲公英是否在线、IP 是否为房主显示的虚拟 IP")
	if _retry_t > 0.0:
		_retry_t -= dt
		if _retry_t <= 0.0 and auto_retry:
			var keep := in_level; var r := _retry
			join(host_ip)
			auto_retry = true; _retry = r; in_level = keep
	_ping_t += dt
	if _ping_t > 1.0:
		_ping_t = 0.0
		var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if state == CLIENT and p:
			var pp := p.get_peer(1)
			if pp: ping_ms = int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		elif state == HOST and p:
			ping_ms = 0
			for id in roster:
				if id != 1 and p.get_peer(id):
					ping_ms = maxi(ping_ms, int(p.get_peer(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)))
