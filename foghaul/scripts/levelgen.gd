class_name LevelGen
## 纯数据、确定性生成（同种子同结果），主机与客户端各自生成
const P := 13
var W := 0; var H := 0; var gx := 0; var gz := 0
var t := PackedByteArray()        # 字符
var hc := PackedFloat32Array()    # 每格四角高度
var ch := PackedFloat32Array()    # 天花高度
var cells := []                   # {x,z,type,doors,dist,tpl}
var cell_at := {}
var doors := []                   # {pos:Vector2, dir}
var lamps := []                   # Vector3
var spots := []                   # {p:Vector3, big:bool, cell:int}
var scales := []                  # 世界坐标(按顺序)
var ferry := Vector3.ZERO
var theme := {}
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const RAMP := {60: Vector2i(-1, 0), 62: Vector2i(1, 0), 94: Vector2i(0, -1), 118: Vector2i(0, 1)}
const HP := 1.2

func generate(sd: int, th: Dictionary, ncell: int, nscale: int, dark := false) -> LevelGen:
	theme = th
	var r := RandomNumberGenerator.new(); r.seed = sd
	var pos := {Vector2i(0, 0): 0}; var list := [Vector2i(0, 0)]; var edges := {}
	while list.size() < ncell:
		var a: Vector2i = list[r.randi_range(maxi(0, list.size() - 5), list.size() - 1)] if r.randi() % 4 else list[r.randi() % list.size()]
		if a == Vector2i.ZERO and list.size() > 2: continue
		var d: Vector2i = DIRS[r.randi() % 4]; var b := a + d
		if pos.has(b) or absi(b.x) > 4 or absi(b.y) > 4: continue
		if b.distance_squared_to(Vector2i.ZERO) == 1 and list.size() > 1: continue
		pos[b] = list.size(); list.append(b); edges[_ek(a, b)] = true
	for a in list:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var b: Vector2i = a + d
			if pos.has(b) and not edges.has(_ek(a, b)) and a != Vector2i.ZERO and b != Vector2i.ZERO and r.randi() % 100 < 40: edges[_ek(a, b)] = true
	var mn := Vector2i(99, 99); var mx := Vector2i(-99, -99)
	for a in list: mn = Vector2i(mini(mn.x, a.x), mini(mn.y, a.y)); mx = Vector2i(maxi(mx.x, a.x), maxi(mx.y, a.y))
	gx = mx.x - mn.x + 1; gz = mx.y - mn.y + 1; W = gx * P + 1; H = gz * P + 1
	t.resize(W * H); t.fill(35); hc.resize(W * H * 4); ch.resize(W * H); ch.fill(3.4)
	for a in list:
		var c := {x=a.x - mn.x, z=a.y - mn.y, type="room", doors=[false, false, false, false], dist=0, ceil=3.4}
		cell_at[Vector2i(c.x, c.z)] = cells.size(); cells.append(c)
	for k in edges:
		var i: int = pos[k[0]]; var j: int = pos[k[1]]; var dd: Vector2i = k[1] - k[0]; var di := DIRS.find(dd)
		cells[i].doors[di] = true; cells[j].doors[(di + 2) % 4] = true
	# 距离
	var q := [0]; var seen := {0: true}
	while q.size():
		var i: int = q.pop_front()
		for di in 4:
			if cells[i].doors[di]:
				var j: int = cell_at[Vector2i(cells[i].x, cells[i].z) + DIRS[di]]
				if not seen.has(j): seen[j] = true; cells[j].dist = cells[i].dist + 1; q.append(j)
	cells[0].type = "ferry"
	# 秤台：互相尽量远
	var chosen := []
	for s in nscale:
		var best := -1; var bs := -1.0
		for i in range(1, cells.size()):
			if i in chosen or (cells[i].dist < 2 and ncell > 5): continue
			var sc := 1000.0
			for o in [0] + chosen: sc = minf(sc, absf(cells[i].x - cells[o].x) + absf(cells[i].z - cells[o].z))
			sc += r.randf() * 1.5
			if sc > bs: bs = sc; best = i
		if best > 0: chosen.append(best); cells[best].type = "scale"
	chosen.sort_custom(func(a, b): return cells[a].dist < cells[b].dist if cells[a].dist != cells[b].dist else a < b)
	# 填充模块
	var bag := []; var sp := []
	for i in cells.size():
		var c: Dictionary = cells[i]; var tpl: String; var rot := r.randi() % 4; var mir := r.randi() % 2 == 1
		if c.type == "ferry": tpl = Modules.FERRY; rot = 0; mir = false; c.ceil = 4.6
		elif c.type == "scale": tpl = Modules.SCALE[r.randi() % 2]; c.ceil = 4.6
		else:
			if sp.is_empty(): sp = _shuf([0, 1], r)
			if bag.is_empty(): bag = _shuf(range(Modules.COMMON.size()), r)
			if r.randi() % 100 < 42: tpl = Modules.SPECIAL[theme.id][sp.pop_back()]
			else: tpl = Modules.COMMON[bag.pop_back()]
			c.ceil = 4.8 if "1" in tpl else [3.2, 3.4, 3.8][r.randi() % 3]
		_stamp(c, Modules.rows(tpl), rot, mir)
	for i in cells.size():
		for di in [1, 2]:
			if cells[i].doors[di]: _open(i, di, r)
	_heights()
	for i in cells.size():
		var c: Dictionary = cells[i]
		for z in range(c.z * P + 1, c.z * P + P):
			for x in range(c.x * P + 1, c.x * P + P): _collect(x, z, i, dark)
		if c.type != "room": continue
		var cand := []
		for z in range(c.z * P + 1, c.z * P + P):
			for x in range(c.x * P + 1, c.x * P + P):
				if at(x, z) == 46 and (blocked(at(x - 1, z)) or blocked(at(x + 1, z)) or blocked(at(x, z - 1)) or blocked(at(x, z + 1))): cand.append(Vector2i(x, z))
		cand = _shuf(cand, r)
		for k in mini(3, cand.size()): spots.append({p=Vector3(cand[k].x + .5, .5, cand[k].y + .5), big=k == 2, cell=i})
	var fc := center(0); ferry = fc
	lamps.append(fc + Vector3(0, 3.6, 0))
	for i in chosen:
		scales.append(center(i))
	return self

func _ek(a: Vector2i, b: Vector2i) -> Array: return [a, b] if (b - a).x + (b - a).y > 0 else [b, a]
func _shuf(a: Array, r: RandomNumberGenerator) -> Array:
	var o := a.duplicate()
	for i in range(o.size() - 1, 0, -1):
		var j := r.randi() % (i + 1); var x = o[i]; o[i] = o[j]; o[j] = x
	return o
func center(i: int) -> Vector3: return Vector3(cells[i].x * P + 7.0, 0, cells[i].z * P + 7.0)
func idx(x: int, z: int) -> int: return z * W + x
func at(x: int, z: int) -> int: return 35 if x < 0 or z < 0 or x >= W or z >= H else t[z * W + x]
func _stamp(c: Dictionary, rows: PackedStringArray, rot: int, mir: bool) -> void:
	for z in 12:
		for x in 12:
			var sx := 11 - x if mir else x; var sz := z
			for k in rot: var tmp := sx; sx = sz; sz = 11 - tmp
			var v := rows[sz].unicode_at(sx) if sx < rows[sz].length() else 46
			if RAMP.has(v):
				var d: Vector2i = RAMP[v]
				# 逆变换：源→目标
				for k in rot: d = Vector2i(-d.y, d.x)
				if mir: d.x = -d.x
				v = RAMP.find_key(d)
			var i := idx(c.x * P + 1 + x, c.z * P + 1 + z); t[i] = v; ch[i] = c.ceil
	# 门前清空
	for di in 4:
		if not c.doors[di]: continue
		for a in [5, 6]:
			for b in 2:
				var lp: Vector2i = [Vector2i(a, b), Vector2i(11 - b, a), Vector2i(a, 11 - b), Vector2i(b, a)][di]
				var i := idx(c.x * P + 1 + lp.x, c.z * P + 1 + lp.y)
				if not char(t[i]) in ".~oL1lqQ": t[i] = 46
func _open(i: int, di: int, r: RandomNumberGenerator) -> void:
	var c: Dictionary = cells[i]; var o: Dictionary = cells[cell_at[Vector2i(c.x, c.z) + DIRS[di]]]
	var kind := r.randi() % 10; var wide: bool = kind < 3 and c.type != "ferry" and o.type != "ferry"
	var rng_ := range(4, 10) if wide else range(6, 8)
	for a in rng_:
		var x: int = c.x * P + (P if di == 1 else a); var z: int = c.z * P + (a if di == 1 else P)
		var k := idx(x, z); t[k] = 46; ch[k] = 2.9 if wide else 2.4
	if not wide and kind < 8:
		doors.append({p=Vector3(c.x * P + (P + .5 if di == 1 else 7.0), 0, c.z * P + (7.0 if di == 1 else P + .5)), ax=di})
func _ish(v: int) -> bool: return v == 49 or v == 113 or v == 81 or v == 108
func _heights() -> void:
	for z in H:
		for x in W:
			var v := t[idx(x, z)]; var h := 0.0
			if _ish(v): h = HP
			elif v == 88: h = -9.0
			var i := idx(x, z) * 4
			for k in 4: hc[i + k] = h
	for z in H:
		for x in W:
			var v := t[idx(x, z)]
			if not RAMP.has(v): continue
			var d: Vector2i = RAMP[v]; var a := 0; var b := 0
			while at(x - d.x * (a + 1), z - d.y * (a + 1)) == v: a += 1
			while at(x + d.x * (b + 1), z + d.y * (b + 1)) == v: b += 1
			var n := a + b + 1; var top := HP if _ish(at(x + d.x * (b + 1), z + d.y * (b + 1))) else 0.0
			var lo := top * a / n; var hi := top * (a + 1) / n; var i := idx(x, z) * 4
			for k in 4: # 角: 0(0,0) 1(1,0) 2(0,1) 3(1,1)
				var cx := k & 1; var cz := k >> 1
				var f := float(cx if d.x > 0 else 1 - cx) if d.x != 0 else float(cz if d.y > 0 else 1 - cz)
				hc[i + k] = lerpf(lo, hi, f)
func _collect(x: int, z: int, ci: int, dark: bool) -> void:
	var i := idx(x, z); var v := char(t[i]); var p := Vector3(x + .5, hc[i * 4], z + .5)
	match v:
		"o", "q": spots.append({p=p + Vector3(0, .35, 0), big=false, cell=ci}); t[i] = 46 if v == "o" else 49
		"O", "Q": spots.append({p=p + Vector3(0, .8, 0), big=true, cell=ci}); t[i] = 46 if v == "O" else 49
		"T": spots.append({p=p + Vector3(0, 1.15, 0), big=false, cell=ci})
		"S":
			if walkable(at(x-1,z)) or walkable(at(x+1,z)) or walkable(at(x,z-1)) or walkable(at(x,z+1)): spots.append({p=p + Vector3(0, 1.45, 0), big=false, cell=ci, shelf=true})
		"L", "l":
			if not dark: lamps.append(Vector3(x + .5, ch[i] - .75, z + .5))
			t[i] = 46 if v == "L" else 49
func height_at(x: float, z: float) -> float:
	var ix := int(floor(x)); var iz := int(floor(z))
	if ix < 0 or iz < 0 or ix >= W or iz >= H: return 0.0
	var i := (iz * W + ix) * 4; var fx := x - ix; var fz := z - iz
	return lerpf(lerpf(hc[i], hc[i + 1], fx), lerpf(hc[i + 2], hc[i + 3], fx), fz)
func blocked(v: int) -> bool: return v == 35 or v == 83 or v == 80 or v == 124 or v == 68      # # S P | D 挡视线
func walkable(v: int) -> bool: return not (blocked(v) or v == 67 or v == 66 or v == 84 or v == 88)  # 怪物可走
func los(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z); var n := int(ceil(d.length() * 2.5)) + 1
	for k in range(1, n):
		var f := float(k) / n; var x := int(floor(a.x + d.x * f)); var z := int(floor(a.z + d.y * f))
		if x < 0 or z < 0 or x >= W or z >= H: return false
		if blocked(t[z * W + x]): return false
	return true
func cell_index(p: Vector3) -> int: return cell_at.get(Vector2i(int(p.x - .5) / P, int(p.z - .5) / P), -1)
