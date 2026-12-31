shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.2, 0.1);
uniform float power = 1.0;
uniform float dash = 0.0;
uniform float len = 1.0;
varying float along;
void vertex() { along = UV.y; }
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(f, 9.0);
	float halo = pow(f, 1.8) * 0.4;
	float fl = 0.9 + 0.1 * sin(along * len * 9.0 - TIME * 18.0);
	float d = dash > 0.0 ? step(0.5, fract(along * len * dash - TIME * 0.8)) : 1.0;
	ALBEDO = col * (1.2 + core * 2.2) + vec3(core * 0.35);
	ALPHA = clamp((halo + core) * power * fl, 0.0, 1.0) * d;
}
