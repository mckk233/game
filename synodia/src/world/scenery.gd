class_name Scenery
extends Node3D
## 天空、光照、台基、地形与散落的遗迹。每个世界有自己的时辰

const DAYS := {
	1: {"zen": Color(0.2, 0.4, 0.68), "hor": Color(0.93, 0.8, 0.64), "sun": Color(1.0, 0.86, 0.66), "el": 28.0, "az": -50.0, "e": 1.5, "cover": 0.42, "fog": Color(0.85, 0.76, 0.64)},
	2: {"zen": Color(0.15, 0.36, 0.68), "hor": Color(0.74, 0.82, 0.86), "sun": Color(1.0, 0.96, 0.88), "el": 52.0, "az": 35.0, "e": 1.6, "cover": 0.35, "fog": Color(0.72, 0.78, 0.82)},
	3: {"zen": Color(0.2, 0.24, 0.42), "hor": Color(0.85, 0.5, 0.34), "sun": Color(1.0, 0.62, 0.36), "el": 21.0, "az": 60.0, "e": 1.7, "cover": 0.45, "fog": Color(0.62, 0.45, 0.4), "amb": 1.7},
	4: {"zen": Color(0.18, 0.4, 0.6), "hor": Color(0.86, 0.86, 0.78), "sun": Color(1.0, 0.92, 0.78), "el": 40.0, "az": 140.0, "e": 1.55, "cover": 0.6, "fog": Color(0.76, 0.78, 0.74)},
	5: {"zen": Color(0.3, 0.36, 0.44), "hor": Color(0.68, 0.7, 0.7), "sun": Color(0.92, 0.94, 1.0), "el": 48.0, "az": -110.0, "e": 1.1, "cover": 0.85, "fog": Color(0.6, 0.64, 0.66)},
	6: {"zen": Color(0.13, 0.3, 0.5), "hor": Color(0.95, 0.68, 0.42), "sun": Color(1.0, 0.76, 0.46), "el": 20.0, "az": 100.0, "e": 1.5, "cover": 0.5, "fog": Color(0.8, 0.62, 0.45)},
	7: {"zen": Color(0.09, 0.13, 0.3), "hor": Color(0.5, 0.42, 0.55), "sun": Color(0.85, 0.72, 0.9), "el": 16.0, "az": -140.0, "e": 1.2, "cover": 0.45, "fog": Color(0.36, 0.32, 0.45), "stars": 0.5, "amb": 1.0, "night": 0.45},
	8: {"zen": Color(0.015, 0.03, 0.08), "hor": Color(0.1, 0.16, 0.26), "sun": Color(0.6, 0.72, 1.0), "el": 38.0, "az": 25.0, "e": 1.15, "cover": 0.4, "fog": Color(0.07, 0.1, 0.17), "stars": 1.2, "amb": 0.8, "night": 0.75},
}

var env: Environment
var sun: DirectionalLight3D

func build(world: World, wid: int) -> void:
	var d: Dictionary = DAYS.get(wid, DAYS[1])
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/sky.gdshader")
	sm.set_shader_parameter("cloud_tex", load("res://assets/tex/cloud.png"))
	sm.set_shader_parameter("zenith", d.zen)
	sm.set_shader_parameter("horizon", d.hor)
	sm.set_shader_parameter("ground", d.fog * 0.5)
	sm.set_shader_parameter("cover", d.cover)
	sm.set_shader_parameter("stars", d.get("stars", 0.0))
	sm.set_shader_parameter("cloud_lit", d.sun.lerp(d.hor, 0.35))
	sm.set_shader_parameter("cloud_dark", d.zen.lerp(d.hor, 0.35) * 0.8)
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = d.zen.lerp(d.hor, 0.45).lerp(Color(0.55, 0.62, 0.8), d.get("night", 0.0))
	env.ambient_light_sky_contribution = 1.0 - d.get("night", 0.0) # 夜里天空太暗，靠补光看清墙面
	env.ambient_light_energy = d.get("amb", 0.9)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = d.fog
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.15
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 2.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = d.sun
	sun.light_energy = d.e
	sun.rotation_degrees = Vector3(-d.el, d.az, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.6
	add_child(sun)
	apply_quality()
	_terrain(world)
	_ruins(world, wid)

func apply_quality() -> void:
	var q := Prefs.quality
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.85, 1.0][q]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q]
	sun.directional_shadow_max_distance = [40.0, 55.0, 80.0][q]

func _terrain(w: World) -> void:
	var sx := w.lv.w * World.T
	var sz := w.lv.h * World.T
	var c := w.center()
	var pit := false
	for ce in w.lv.cells:
		if ce.kind == LevelData.Kind.WATER:
			pit = true
	# 三级台基
	for i in 3:
		var o := 1.2 + i * 1.1
		Shapes.inst(self, Shapes.block(Vector3(sx + o * 2, 0.32, sz + o * 2), 0.03), Mats.marble() if i > 0 else Mats.marble_plain(), Vector3(c.x, -0.54 - i * 0.32, c.z))
	if pit:
		pass
	var nz := FastNoiseLite.new()
	nz.seed = hash(w.lv.id)
	nz.frequency = 0.011
	nz.fractal_octaves = 5
	var n := 110
	var ext := 260.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var f := func(i: int, j: int) -> Vector3:
		# 靠近关卡处网格更密
		var u := (float(i) / n) * 2.0 - 1.0
		var v := (float(j) / n) * 2.0 - 1.0
		var x := signf(u) * pow(absf(u), 1.8) * ext
		var z := signf(v) * pow(absf(v), 1.8) * ext
		var out := maxf(absf(x) - sx * 0.5 - 4.6, absf(z) - sz * 0.5 - 4.6)
		var k := smoothstep(0.0, 26.0, out)
		var y := -1.45 + (nz.get_noise_2d(x, z) * 9.0 + 1.0) * k + smoothstep(60.0, 240.0, out) * (18.0 + 40.0 * maxf(0.0, nz.get_noise_2d(x * 0.6 + 90.0, z * 0.6)))
		return Vector3(c.x + x, y, c.z + z)
	for j in n:
		for i in n:
			var a: Vector3 = f.call(i, j)
			var b: Vector3 = f.call(i + 1, j)
			var e: Vector3 = f.call(i + 1, j + 1)
			var g: Vector3 = f.call(i, j + 1)
			for v in [a, b, e, a, e, g]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	Shapes.inst(self, st.commit(), Mats.ground(), Vector3.ZERO, Vector3.ZERO, false)

func _ruins(w: World, wid: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash("ruin" + w.lv.id)
	var c := w.center()
	var hx := w.lv.w * World.T * 0.5
	var hz := w.lv.h * World.T * 0.5
	# 外圈列柱：一部分完整，一部分折断
	var step := 4.6
	var per := []
	var ox := hx + 2.6
	var oz := hz + 2.6
	var x := -ox
	while x <= ox:
		per.append(Vector3(x, 0, -oz))
		per.append(Vector3(x, 0, oz))
		x += step
	var z := -oz + step
	while z < oz:
		per.append(Vector3(-ox, 0, z))
		per.append(Vector3(ox, 0, z))
		z += step
	var full := w.wall_h + 2.4
	for p in per:
		var q: Vector3 = c + p + Vector3.UP * -0.56
		var k := r.randf()
		if k < 0.16:
			continue
		Shapes.inst(self, Shapes.base(0.5), Mats.marble_plain(), q)
		var h := full if k > 0.55 else snappedf(r.randf_range(0.8, full * 0.75), 0.5)
		Shapes.inst(self, Shapes.column(h, 0.5), Mats.marble_plain(), q + Vector3.UP * 0.3, Vector3(0, r.randf() * TAU, 0))
		if k > 0.55:
			Shapes.inst(self, Shapes.capital(0.42), Mats.marble_plain(), q + Vector3.UP * (0.3 + h))
			if k > 0.74:
				var along_x := absf(absf(p.z) - oz) < 0.1
				Shapes.inst(self, Shapes.block(Vector3(step * r.randf_range(0.7, 1.05), 0.55, 0.9), 0.05), Mats.marble(), q + Vector3.UP * (0.64 + h), Vector3(0, 0.0 if along_x else PI / 2, 0))
		elif r.randf() < 0.7:
			# 倒下的柱段
			var L := r.randf_range(1.0, 2.6)
			var a := r.randf() * TAU
			var off := Vector3(cos(a), 0, sin(a)) * r.randf_range(1.8, 3.6)
			if absf(p.x + off.x) > hx + 1.6 or absf(p.z + off.z) > hz + 1.6:
				Shapes.inst(self, Shapes.column(L, 0.48), Mats.marble_plain(), q + off + Vector3.UP * -0.2, Vector3(PI / 2, r.randf() * TAU, 0))
	# 现代介入：巨大的混凝土薄片与金属框，斜插进遗迹
	for i in 5:
		var a := TAU * (i + r.randf() * 0.7) / 5.0
		var dist := maxf(hx, hz) + r.randf_range(14.0, 34.0)
		var q := c + Vector3(cos(a) * dist, -3.0, sin(a) * dist)
		var hh := r.randf_range(12.0, 28.0)
		if i % 2 == 0:
			var m := Shapes.inst(self, Shapes.block(Vector3(r.randf_range(4.0, 9.0), hh, 1.1), 0.05), Mats.concrete(), q, Vector3(r.randf_range(-0.06, 0.06), a + r.randf_range(-0.5, 0.5), r.randf_range(-0.12, 0.12)))
			Shapes.inst(m, Shapes.block(Vector3(0.12, hh * 0.86, 0.06), 0.0), Mats.glow(DAYS[wid].sun, 2.5), Vector3(r.randf_range(-1.2, 1.2), 1.5, 0.56), Vector3.ZERO, false)
		else:
			var fr := Node3D.new()
			fr.position = q
			fr.rotation = Vector3(0, a, r.randf_range(-0.2, 0.2))
			add_child(fr)
			var s := hh * 0.7
			for sd in [-1, 1]:
				Shapes.inst(fr, Shapes.block(Vector3(0.6, s, 0.6), 0.04), Mats.dark_steel(), Vector3(sd * s * 0.42, 0, 0))
			Shapes.inst(fr, Shapes.block(Vector3(s * 0.84 + 0.6, 0.6, 0.6), 0.04), Mats.dark_steel(), Vector3(0, s - 0.6, 0))
	# 远处散落的石块
	var xf := []
	for i in 60:
		var a := r.randf() * TAU
		var dist := maxf(hx, hz) + r.randf_range(7.0, 40.0)
		var s := r.randf_range(0.4, 1.5)
		xf.append(Transform3D(Basis.from_euler(Vector3(r.randf() * 0.7, r.randf() * TAU, r.randf() * 0.7)).scaled(Vector3(s, s * 0.7, s * 1.2)), c + Vector3(cos(a) * dist, -1.6, sin(a) * dist)))
	Shapes.multi(self, Shapes.block(Vector3(1.4, 1.1, 1.0), 0.08), Mats.marble(), xf)
