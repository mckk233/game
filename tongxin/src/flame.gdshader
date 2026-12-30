shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * 2.4 + seed;
	float w = n(vec2(p.x * 2.5 + seed, p.y * 3.0 - t)) * 0.6 + n(vec2(p.x * 6.0, p.y * 6.0 - t * 1.8)) * 0.3;
	p.x += (w - 0.45) * 0.5 * p.y;
	float body = 1.0 - smoothstep(0.0, 0.62 * (1.0 - p.y * 0.85), abs(p.x));
	body *= smoothstep(0.0, 0.12, p.y) * (1.0 - smoothstep(0.55, 1.0, p.y + w * 0.35));
	float k = body * (0.7 + w * 0.6);
	ALBEDO = mix(vec3(1.0, 0.22, 0.04), vec3(1.0, 0.85, 0.45), smoothstep(0.35, 0.95, k)) * k * 1.5;
	ALPHA = clamp(k, 0.0, 1.0);
}
