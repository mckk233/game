extends Node
# 找房间：房主在 PORT+1 上应答；加入方向虚拟局域网里逐个地址问一声（蒲公英不一定转发广播，所以逐个问）
const C := preload("res://src/c.gd")
const ASK := "TXD1?"
const ANS := "TXD1!"
signal changed
var srv: PacketPeerUDP
var cli: PacketPeerUDP
var info := {}
var found := {}      # ip -> {n, c, l, p, t}
var todo: Array = []
var again := 0.0
func _init() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
static func ips() -> Array: # [[ip, 说明, 是否虚拟网]]，虚拟网排前面
	var o := []
	var seen := {}
	for f in IP.get_local_interfaces():
		var nm := str(f.name).to_lower() + str(f.friendly).to_lower()
		for a in f.addresses:
			var s := str(a)
			if ":" in s or s.begins_with("127.") or s.begins_with("169.254.") or s == "0.0.0.0" or seen.has(s): continue
			seen[s] = 1
			var b := int(s.get_slice(".", 1))
			var v: bool = nm.begins_with("tun") or nm.begins_with("ppp") or nm.begins_with("tap") or "oray" in nm or "pgy" in nm or (s.begins_with("172.") and b >= 16 and b < 32)
			if (nm.begins_with("rmnet") or nm.begins_with("ccmni")) and not v: continue
			o.append([s, "蒲公英" if v else ("WiFi" if "wlan" in nm or "wl" in nm else "本机"), v])
	o.sort_custom(func(p, q): return int(p[2]) > int(q[2]))
	return o
func serve(i: Dictionary) -> void:
	info = i
	if srv: return
	srv = PacketPeerUDP.new()
	if srv.bind(C.PORT + 1) != OK: srv = null
func unserve() -> void:
	if srv: srv.close()
	srv = null
func scan(known: Array) -> void:
	stop()
	cli = PacketPeerUDP.new()
	if cli.bind(0) != OK:
		cli = null
		return
	cli.set_broadcast_enabled(true)
	todo = known.duplicate()
	todo.append("255.255.255.255")
	var mine := ips()
	for m in mine: todo.append(m[0].get_slice(".", 0) + "." + m[0].get_slice(".", 1) + "." + m[0].get_slice(".", 2) + ".255")
	for m in mine: # 自己所在网段逐个问；蒲公英再多扫相邻几个网段
		var q: PackedStringArray = m[0].split(".")
		var c := int(q[2])
		var cs := [c]
		if m[2]: for k in [0, 1, 2, 3, c - 1, c + 1]: if not k in cs and k >= 0 and k < 256: cs.append(k)
		for cc in cs: for d in range(1, 255):
			var a := "%s.%s.%d.%d" % [q[0], q[1], cc, d]
			if a != m[0]: todo.append(a)
	again = 6.0
func stop() -> void:
	if cli: cli.close()
	cli = null
	todo.clear()
func busy() -> bool: return cli != null and not todo.is_empty()
func _process(dt: float) -> void:
	if srv:
		while srv.get_available_packet_count() > 0:
			var p := srv.get_packet()
			if p.get_string_from_utf8() == ASK:
				srv.set_dest_address(srv.get_packet_ip(), srv.get_packet_port())
				srv.put_packet((ANS + JSON.stringify(info)).to_utf8_buffer())
	if cli:
		var ask := ASK.to_utf8_buffer()
		for i in mini(12, todo.size()):
			cli.set_dest_address(todo.pop_front(), C.PORT + 1)
			cli.put_packet(ask)
		while cli.get_available_packet_count() > 0:
			var s := cli.get_packet().get_string_from_utf8()
			var ip := cli.get_packet_ip()
			if s.begins_with(ANS):
				var d = JSON.parse_string(s.substr(ANS.length()))
				if d is Dictionary:
					d["t"] = Time.get_ticks_msec()
					found[ip] = d
					changed.emit()
		if todo.is_empty():
			again -= dt
			if again <= 0:
				again = 5.0
				for ip in found.keys():
					if Time.get_ticks_msec() - found[ip].t > 12000: found.erase(ip); changed.emit()
				todo = found.keys() + ["255.255.255.255"]
