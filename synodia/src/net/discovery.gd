class_name Discovery
extends Node
## 房间发现。
## 蒲公英等虚拟局域网一般不转发广播，所以除了广播，还会对本机每个私有网段逐个单播探测。

signal found(ip: String, info: Dictionary)

const PORT := 27184
const ASK := "SYNODIA?1"
const TAG := "SYNODIA!1"

var _srv: PacketPeerUDP
var _cli: PacketPeerUDP
var _queue: PackedStringArray = []
var info_provider := Callable()

func serve(provider: Callable) -> void:
	stop()
	info_provider = provider
	_srv = PacketPeerUDP.new()
	if _srv.bind(PORT, "0.0.0.0") != OK:
		_srv = null

func scan() -> void:
	stop()
	_cli = PacketPeerUDP.new()
	_cli.set_broadcast_enabled(true)
	if _cli.bind(0, "0.0.0.0") != OK:
		_cli = null
		return
	_queue = ["255.255.255.255"]
	for ip in local_ips():
		var p := ip.rsplit(".", true, 1)
		for i in range(1, 255):
			_queue.append("%s.%d" % [p[0], i])

func stop() -> void:
	if _srv:
		_srv.close()
	if _cli:
		_cli.close()
	_srv = null
	_cli = null
	_queue = []

static func is_private(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4:
		return false
	var a := int(p[0])
	var b := int(p[1])
	return a == 10 or (a == 172 and b >= 16 and b < 32) or (a == 192 and b == 168) or (a == 100 and b >= 64 and b < 128)

static func local_ips() -> PackedStringArray:
	var r: PackedStringArray = []
	for ip in IP.get_local_addresses():
		if is_private(ip) and not r.has(ip):
			r.append(ip)
	return r

func _process(_d: float) -> void:
	if _srv:
		while _srv.get_available_packet_count() > 0:
			var m := _srv.get_packet().get_string_from_utf8()
			if m == ASK:
				_srv.set_dest_address(_srv.get_packet_ip(), _srv.get_packet_port())
				_srv.put_packet((TAG + JSON.stringify(info_provider.call())).to_utf8_buffer())
	if _cli:
		for i in mini(24, _queue.size()):
			_cli.set_dest_address(_queue[0], PORT)
			_cli.put_packet(ASK.to_utf8_buffer())
			_queue.remove_at(0)
		while _cli.get_available_packet_count() > 0:
			var m := _cli.get_packet().get_string_from_utf8()
			if m.begins_with(TAG):
				var j = JSON.parse_string(m.substr(TAG.length()))
				if j is Dictionary:
					found.emit(_cli.get_packet_ip(), j)
