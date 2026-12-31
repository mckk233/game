class_name Ui
## 统一的界面样式：深色磨砂 + 古铜描边 + 宋体标题

const INK := Color(0.045, 0.055, 0.075, 0.9)
const EDGE := Color(0.78, 0.6, 0.36, 0.55)
const TXT := Color(0.93, 0.91, 0.86)
const SUB := Color(0.68, 0.68, 0.66)
const GOLD := Color(1.0, 0.82, 0.48)
static var _theme: Theme

static func box(bg: Color, edge: Color, r := 6, w := 1, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(w)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = Mats.sans()
	t.default_font_size = 22
	t.set_color("font_color", "Label", TXT)
	t.set_stylebox("panel", "PanelContainer", box(INK, EDGE, 8, 1, 22))
	t.set_stylebox("normal", "Button", box(Color(0.12, 0.13, 0.16, 0.92), Color(0.6, 0.5, 0.35, 0.4), 6, 1, 12))
	t.set_stylebox("hover", "Button", box(Color(0.18, 0.18, 0.2, 0.95), EDGE, 6, 1, 12))
	t.set_stylebox("pressed", "Button", box(Color(0.42, 0.32, 0.18, 0.95), GOLD, 6, 1, 12))
	t.set_stylebox("disabled", "Button", box(Color(0.08, 0.09, 0.1, 0.7), Color(0.4, 0.4, 0.4, 0.2), 6, 1, 12))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.45))
	t.set_stylebox("normal", "LineEdit", box(Color(0.02, 0.03, 0.04, 0.9), Color(0.6, 0.5, 0.35, 0.5), 6, 1, 12))
	t.set_stylebox("focus", "LineEdit", box(Color(0.02, 0.03, 0.04, 0.9), GOLD, 6, 1, 12))
	t.set_color("font_color", "LineEdit", TXT)
	_theme = t
	return t

static func label(txt: String, size := 22, col := TXT, serif := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if serif:
		l.add_theme_font_override("font", Mats.serif())
	return l

static func para(txt: String, size: int, col: Color, width: float, serif := false) -> Label:
	var l := label(txt, size, col, serif)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

static func button(txt: String, f: Callable, minw := 0.0, size := 22) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(minw, 56)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	return b

static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 12) -> HBoxContainer:
	var v := HBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
