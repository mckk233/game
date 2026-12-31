class_name Mats
## 材质工厂。全部共享、缓存；日后替换成 Blender 烘焙材质时只需改这里

const GATE := Color(0.25, 0.72, 1.0)
const VEIL := Color(0.62, 0.22, 1.0)
const JAM := Color(1.0, 0.62, 0.15)
const LIT := Color(1.0, 0.82, 0.38)
const DIM := Color(0.42, 0.45, 0.5)
const LIGHT := [Color(0.55, 0.6, 0.66), Color(1.0, 0.13, 0.06), Color(0.08, 0.35, 1.0), Color(0.72, 0.16, 1.0)]
const LIGHT_NAMES := ["无", "红", "蓝", "紫"]
const BODY := [Color(0.98, 0.66, 0.2), Color(0.2, 0.78, 0.58), Color(0.93, 0.93, 0.95)]
const BODY_NAMES := ["金", "青", "银"]

static var _c := {}

static func _sh(n: String) -> Shader:
	return load("res://assets/shaders/%s.gdshader" % n)

static func _tex(n: String) -> Texture2D:
	return load("res://assets/tex/%s.png" % n)

static func stone(key: String, p := {}) -> ShaderMaterial:
	if _c.has(key):
		return _c[key]
	var m := ShaderMaterial.new()
	m.shader = _sh("stone")
	m.set_shader_parameter("mask_tex", _tex("stone_mask"))
	m.set_shader_parameter("n_tex", _tex("stone_n"))
	for k in p:
		m.set_shader_parameter(k, p[k])
	_c[key] = m
	return m

static func marble() -> ShaderMaterial:
	return stone("marble", {"joint": Vector2(1.0, 0.6), "moss_amt": 0.35, "base": Color(0.84, 0.79, 0.7), "dark": Color(0.52, 0.45, 0.36)})

static func marble_plain() -> ShaderMaterial:
	return stone("marble_plain", {"moss_amt": 0.15, "base": Color(0.88, 0.84, 0.76), "dark": Color(0.58, 0.52, 0.43)})

static func concrete() -> ShaderMaterial:
	return stone("concrete", {"base": Color(0.42, 0.43, 0.44), "dark": Color(0.27, 0.28, 0.3), "vein_amt": 0.05, "wear_amt": 0.35, "joint": Vector2(2.0, 1.2), "joint_amt": 0.8, "rough_lo": 0.35, "rough_hi": 0.7, "normal_amt": 0.35, "grime": 0.35})

static func coping() -> ShaderMaterial:
	return stone("coping", {"base": Color(0.5, 0.5, 0.5), "dark": Color(0.36, 0.36, 0.37), "vein_amt": 0.05, "wear_amt": 0.3, "rough_lo": 0.6, "rough_hi": 0.9, "normal_amt": 0.35, "grime": 0.0})

static func floor_a() -> ShaderMaterial:
	return stone("floor_a", {"base": Color(0.72, 0.68, 0.6), "dark": Color(0.47, 0.42, 0.35), "vein_amt": 0.25, "rough_lo": 0.4, "rough_hi": 0.8, "moss_amt": 0.2})

static func floor_b() -> ShaderMaterial:
	return stone("floor_b", {"base": Color(0.63, 0.6, 0.54), "dark": Color(0.4, 0.37, 0.32), "vein_amt": 0.25, "rough_lo": 0.4, "rough_hi": 0.8, "moss_amt": 0.2})

static func ledge() -> ShaderMaterial:
	return stone("ledge", {"base": Color(0.74, 0.68, 0.58), "dark": Color(0.45, 0.39, 0.31), "joint": Vector2(1.0, 0.5), "moss_amt": 0.2})

static func ground() -> ShaderMaterial:
	return stone("ground", {"base": Color(0.52, 0.47, 0.3), "dark": Color(0.27, 0.26, 0.15), "vein_amt": 0.0, "wear_amt": 0.2, "rough_lo": 0.9, "rough_hi": 1.0, "scale": 0.07, "moss_amt": 0.8, "moss": Color(0.24, 0.29, 0.11), "grime": 0.0})

static func steel() -> ShaderMaterial:
	return stone("steel", {"base": Color(0.55, 0.57, 0.6), "dark": Color(0.36, 0.38, 0.42), "metal": 1.0, "vein_amt": 0.05, "wear_amt": 0.3, "rough_lo": 0.22, "rough_hi": 0.5, "scale": 0.5, "normal_amt": 0.12, "grime": 0.0})

static func dark_steel() -> ShaderMaterial:
	return stone("dark_steel", {"base": Color(0.16, 0.17, 0.19), "dark": Color(0.09, 0.1, 0.12), "metal": 0.9, "vein_amt": 0.0, "wear_amt": 0.3, "rough_lo": 0.3, "rough_hi": 0.55, "scale": 0.5, "normal_amt": 0.12, "grime": 0.0})

static func bronze() -> ShaderMaterial:
	return stone("bronze", {"base": Color(0.78, 0.52, 0.26), "dark": Color(0.36, 0.25, 0.15), "metal": 1.0, "vein": Color(0.2, 0.42, 0.36), "vein_amt": 0.4, "wear_amt": 0.4, "rough_lo": 0.25, "rough_hi": 0.55, "scale": 0.6, "normal_amt": 0.2, "grime": 0.0})

static func water() -> ShaderMaterial:
	if not _c.has("water"):
		var m := ShaderMaterial.new()
		m.shader = _sh("water")
		m.set_shader_parameter("n_tex", _tex("ripple_n"))
		_c["water"] = m
	return _c["water"]

static func field(col: Color, style := 0, strength := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh("field")
	m.set_shader_parameter("mask_tex", _tex("stone_mask"))
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("style", float(style))
	m.set_shader_parameter("strength", strength)
	return m

static func gaze(dir: Vector2) -> ShaderMaterial:
	var k := "gaze%s" % dir
	if not _c.has(k):
		var m := ShaderMaterial.new()
		m.shader = _sh("gaze")
		m.set_shader_parameter("mask_tex", _tex("stone_mask"))
		m.set_shader_parameter("dir", dir)
		_c[k] = m
	return _c[k]

static func beam() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sh("beam")
	return m

static func glow(col: Color, e := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 0.4
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	m.roughness = 0.3
	return m

static func plain(col: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var k := "p%s%s%s" % [col, rough, metal]
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		_c[k] = m
	return _c[k]

static func ghost(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func sans() -> Font:
	return load("res://assets/fonts/NotoSansSC.otf")

static func serif() -> Font:
	return load("res://assets/fonts/NotoSerifSC-Bold.otf")
