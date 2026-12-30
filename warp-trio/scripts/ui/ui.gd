class_name UI
extends RefCounted
## 界面工具：主题与常用控件
const BG := Color(0.055, 0.070, 0.092)
const PANEL := Color(0.088, 0.108, 0.140, 0.97)
const LINE := Color(1, 1, 1, 0.10)
const TXT := Color(0.93, 0.95, 0.98)
const DIM := Color(0.62, 0.68, 0.76)
const ACC := Color(0.16, 0.62, 1.0)
const ORG := Color(1.0, 0.52, 0.12)
const OK := Color(0.30, 0.86, 0.52)
const BAD := Color(1.0, 0.36, 0.34)
static var _t: Theme

static func box(c: Color, r := 12, bw := 0, bc := LINE, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c; s.set_corner_radius_all(r); s.set_border_width_all(bw); s.border_color = bc
	s.content_margin_left = pad; s.content_margin_right = pad; s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6
	s.anti_aliasing_size = 0.7
	return s

static func theme() -> Theme:
	if _t: return _t
	var t := Theme.new()
	t.default_font = Tags.font(); t.default_font_size = 22
	var b := Color(0.150, 0.182, 0.232)
	t.set_stylebox("normal", "Button", box(b, 12, 1))
	t.set_stylebox("hover", "Button", box(b.lightened(0.07), 12, 1, Color(1, 1, 1, 0.22)))
	t.set_stylebox("pressed", "Button", box(b.darkened(0.25), 12, 1, ACC))
	t.set_stylebox("disabled", "Button", box(Color(0.11, 0.13, 0.165), 12, 1, Color(1, 1, 1, 0.04)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]: t.set_color(k, "Button", TXT)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.50, 0.58))
	t.set_color("font_color", "Label", TXT)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 18, 1, LINE, 24))
	var le := box(Color(0.045, 0.058, 0.078), 10, 1, Color(1, 1, 1, 0.16), 14)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), 10, 2, ACC, 14))
	t.set_color("font_color", "LineEdit", TXT); t.set_color("font_placeholder_color", "LineEdit", Color(0.45, 0.5, 0.58))
	t.set_color("caret_color", "LineEdit", ACC)
	var sl := box(Color(1, 1, 1, 0.14), 4, 0, LINE, 0); sl.content_margin_top = 4; sl.content_margin_bottom = 4
	var sf := box(ACC, 4, 0, LINE, 0); sf.content_margin_top = 4; sf.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", sl); t.set_stylebox("grabber_area", "HSlider", sf); t.set_stylebox("grabber_area_highlight", "HSlider", sf)
	var g := _dot(30, Color.WHITE)
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]: t.set_icon(k, "HSlider", g)
	var sb := box(Color(1, 1, 1, 0.05), 4, 0, LINE, 0); sb.content_margin_left = 4; sb.content_margin_right = 4
	t.set_stylebox("scroll", "VScrollBar", sb)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(k, "VScrollBar", box(Color(1, 1, 1, 0.22), 4, 0, LINE, 4))
	t.set_constant("separation", "VBoxContainer", 12); t.set_constant("separation", "HBoxContainer", 12)
	_t = t
	return t

static func _dot(s: int, c: Color) -> ImageTexture:
	var im := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5 - s / 2.0, y + 0.5 - s / 2.0).length()
			im.set_pixel(x, y, Color(c, clampf(s / 2.0 - 1.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)

static func label(txt: String, sz := 22, c := TXT, wrap := false) -> Label:
	var l := Label.new(); l.text = txt
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(txt: String, cb: Callable, kind := "", h := 58, sz := 22) -> Button:
	## kind: ""普通 main主按钮 warn危险 flat无框
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", sz)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # 让滚动容器能在按钮上拖动
	if kind == "main" or kind == "warn":
		var c := Color(0.10, 0.44, 0.82) if kind == "main" else Color(0.50, 0.17, 0.18)
		b.add_theme_stylebox_override("normal", box(c, 12, 1, c.lightened(0.25)))
		b.add_theme_stylebox_override("hover", box(c.lightened(0.08), 12, 1, c.lightened(0.4)))
		b.add_theme_stylebox_override("pressed", box(c.darkened(0.2), 12, 1, Color.WHITE))
	elif kind == "flat":
		for k in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(k, box(Color(1, 1, 1, 0.0 if k != "pressed" else 0.08), 12))
	b.pressed.connect(func(): Sfx.ui(); cb.call())
	return b

static func col(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v
static func row(sep := 12) -> HBoxContainer:
	var v := HBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v
static func grow(c: Control, k := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_stretch_ratio = k; return c
static func gap(h: float) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c

static func scroll(inner: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(inner)
	return s

static func safe_margins(vp: Viewport) -> Vector4:
	## 刘海/圆角安全边距(画布单位) 左上右下
	var full := Vector2(DisplayServer.window_get_size())
	if full.x < 1 or DisplayServer.get_name() == "headless": return Vector4.ZERO
	var sa := DisplayServer.get_display_safe_area()
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var k := vp.get_visible_rect().size / full
	return Vector4(maxf(0, sa.position.x) * k.x, maxf(0, sa.position.y) * k.y, maxf(0, full.x - sa.end.x) * k.x, maxf(0, full.y - sa.end.y) * k.y)

static func dim_layer() -> ColorRect:
	var c := ColorRect.new(); c.color = Color(0.02, 0.03, 0.045, 0.72); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c

static func center(inner: Control, w := 0.0, h := 0.0) -> CenterContainer:
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w > 0: inner.custom_minimum_size = Vector2(w, h)
	c.add_child(inner)
	return c

static func mmss(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]
