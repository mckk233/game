class_name UI
## 统一样式控件工厂
const INK := Color("0d171c")
const PAPER := Color("efe3c6")
const LAMP := Color("ffa347")
const TEAL := Color("3e8f8c")
const MUTE := Color("93a5a4")
const BAD := Color("e8573f")
static func sb(bg: Color, bd := Color.TRANSPARENT, w := 0, r := 10, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(w)
	s.set_corner_radius_all(r)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * .6
	s.content_margin_bottom = pad * .6
	return s
static func theme(font: Font) -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 22
	t.set_stylebox("normal", "Button", sb(Color("1d3238"), Color("3a5a5e"), 2))
	t.set_stylebox("hover", "Button", sb(Color("24404a"), Color("4e7a7c"), 2))
	t.set_stylebox("pressed", "Button", sb(LAMP, LAMP, 2))
	t.set_stylebox("disabled", "Button", sb(Color("141f24"), Color("243238"), 2))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", PAPER)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("56686a"))
	t.set_color("font_color", "Label", PAPER)
	t.set_stylebox("panel", "PanelContainer", sb(Color(INK, .94), Color("35545a"), 2, 14, 22))
	t.set_stylebox("normal", "LineEdit", sb(Color("081014"), Color("3a5a5e"), 2))
	t.set_stylebox("focus", "LineEdit", sb(Color("081014"), LAMP, 2))
	t.set_color("font_color", "LineEdit", PAPER)
	var g := sb(Color("0a1418"), Color.TRANSPARENT, 0, 8, 4)
	t.set_stylebox("slider", "HSlider", g)
	t.set_stylebox("grabber_area", "HSlider", sb(TEAL, TEAL, 0, 8, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(TEAL, TEAL, 0, 8, 4))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 12)
	t.set_constant("h_separation", "GridContainer", 12)
	t.set_constant("v_separation", "GridContainer", 10)
	var sc := sb(Color("0a1418"), Color.TRANSPARENT, 0, 6, 5)
	t.set_stylebox("scroll", "VScrollBar", sc)
	t.set_stylebox("grabber", "VScrollBar", sb(TEAL, TEAL, 0, 6, 5))
	return t
static func lab(s: String, sz := 22, c := PAPER, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
static func btn(s: String, f: Callable, hot := false, h := 58, sz := 22) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", sz)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sfx.ui("ui"); f.call())
	if hot:
		b.add_theme_stylebox_override("normal", sb(LAMP, LAMP, 2))
		b.add_theme_stylebox_override("hover", sb(Color("ffb566"), LAMP, 2))
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", INK)
	return b
static func vb(a := [], sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for x in a:
		v.add_child(x)
	return v
static func hb(a := [], sep := 12) -> HBoxContainer:
	var v := HBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for x in a:
		v.add_child(x)
	return v
static func ex(c: Control, r := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = r
	return c
static func scroll(c: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex(c)
	s.add_child(c)
	return s
