shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.35, 0.85, 1.0, 1.0);
varying vec3 wp;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = vec2(wp.x + wp.z, wp.y);
	vec2 g = floor(u * vec2(14.0, 5.0) + vec2(0.0, TIME * 2.0));
	float sp = step(0.90, hash(g + floor(TIME * 3.0)));
	float l = 0.5 + 0.5 * sin(u.y * 22.0 + TIME * 3.0 + sin(u.x * 3.0) * 2.0);
	float ed = smoothstep(0.40, 0.5, abs(UV.x - 0.5));
	ALBEDO = col.rgb * (0.10 + 0.13 * l + 0.55 * sp + 0.6 * ed);
}
