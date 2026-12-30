class_name SettingsBox
extends VBoxContainer
## 设置面板内容
signal changed

func _init(in_game := false) -> void:
	add_theme_constant_override("separation", 14)
	if not in_game:
		var e := LineEdit.new(); e.text = Settings.player_name; e.max_length = 8; e.custom_minimum_size = Vector2(0, 50)
		e.text_changed.connect(func(s):
			if s.strip_edges() != "": Settings.player_name = s.strip_edges(); Settings.save())
		_row("名字", e)
	_pick("画质", ["省电", "均衡", "精致"], Settings.gfx, func(i): Settings.gfx = i)
	_slide("视角灵敏度", 0.3, 2.5, Settings.sens, func(v): Settings.sens = v, func(v): return "%.2f" % v)
	_slide("视野", 65, 100, Settings.fov, func(v): Settings.fov = v, func(v): return "%d°" % v)
	_slide("按键大小", 0.8, 1.3, Settings.btn_scale, func(v): Settings.btn_scale = v, func(v): return "%d%%" % (v * 100))
	_slide("音效", 0, 1, Settings.sfx, func(v): Settings.sfx = v, func(v): return "%d%%" % (v * 100))
	_slide("音乐", 0, 1, Settings.music, func(v): Settings.music = v; Sfx.set_music_vol(), func(v): return "%d%%" % (v * 100))
	_pick("左右手", ["右手开门", "左手开门"], int(Settings.left_hand), func(i): Settings.left_hand = i == 1)
	_pick("上下视角", ["正常", "反转"], int(Settings.invert), func(i): Settings.invert = i == 1)
	_pick("画面震动", ["关", "开"], int(Settings.shake), func(i): Settings.shake = i == 1)

func _row(n: String, c: Control) -> HBoxContainer:
	var r := UI.row(16)
	var l := UI.label(n, 21, UI.DIM); l.custom_minimum_size = Vector2(130, 0); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(l); r.add_child(UI.grow(c)); add_child(r)
	return r

func _slide(n: String, a: float, b: float, v: float, cb: Callable, fmt: Callable) -> void:
	var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = (b - a) / 100.0; s.value = v
	s.custom_minimum_size = Vector2(0, 44); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r := _row(n, s)
	var l := UI.label(fmt.call(v), 20); l.custom_minimum_size = Vector2(64, 0); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(l)
	s.value_changed.connect(func(x): cb.call(x); l.text = fmt.call(x); changed.emit())
	s.drag_ended.connect(func(_c): Settings.save(); Sfx.ui())

func _pick(n: String, opts: Array, cur: int, cb: Callable) -> void:
	var h := UI.row(8); var bs: Array = []
	for i in opts.size():
		var b := UI.button(opts[i], func():
			cb.call(i); Settings.save()
			for j in bs.size(): bs[j].modulate = Color.WHITE if j == i else Color(1, 1, 1, 0.5)
			changed.emit(), "", 46, 20)
		b.modulate = Color.WHITE if i == cur else Color(1, 1, 1, 0.5)
		bs.append(b); h.add_child(UI.grow(b))
	_row(n, h)
