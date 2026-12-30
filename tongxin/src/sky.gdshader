shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 a : source_color;
uniform vec4 b : source_color;
uniform vec4 c : source_color;
uniform vec4 moon : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec2 mp = vec2(0.72, 0.24);
uniform float stars = 1.0;
uniform float aurora = 0.0;
uniform float asp = 2.2;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec3 col = UV.y < 0.55 ? mix(a.rgb, b.rgb, UV.y / 0.55) : mix(b.rgb, c.rgb, (UV.y - 0.55) / 0.45);
	vec2 p = vec2(UV.x * asp, UV.y) * 70.0;
	vec2 i = floor(p);
	float r = h(i);
	vec2 o = vec2(h(i + 3.0), h(i + 7.0)) * 0.6 + 0.2;
	float s = step(0.93, r) * smoothstep(0.12, 0.0, length(fract(p) - o)) * (0.5 + 0.5 * sin(TIME * (1.0 + r * 3.0) + r * 60.0));
	col += s * stars * (1.0 - smoothstep(0.3, 0.7, UV.y));
	vec2 m = (UV - mp) * vec2(asp, 1.0);
	float d = length(m);
	col = mix(col, moon.rgb, smoothstep(0.052, 0.049, d) * moon.a);
	col += moon.rgb * moon.a * (exp(-d * 9.0) * 0.35 + exp(-d * 28.0) * 0.3);
	if (aurora > 0.0) {
		float x = UV.x * 5.0;
		float w = sin(x + TIME * 0.15) * 0.06 + sin(x * 2.3 - TIME * 0.1) * 0.03;
		float y = UV.y - 0.26 - w;
		float g = smoothstep(-0.16, 0.0, y) * smoothstep(0.09, 0.0, y) * (0.6 + 0.4 * sin(x * 9.0 + TIME * 0.4));
		col += mix(vec3(0.1, 0.9, 0.6), vec3(0.4, 0.3, 0.9), smoothstep(0.05, -0.14, y)) * g * aurora;
	}
	ALBEDO = col;
}
