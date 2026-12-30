shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec2 u = abs(wn.x) > 0.5 ? wp.zy : (abs(wn.y) > 0.5 ? wp.xz : wp.xy);
	vec2 q = vec2(u.x + u.y, u.x - u.y) * 3.0;
	vec2 g = abs(fract(q) - 0.5);
	if (max(g.x, g.y) < 0.40) discard;
	ALBEDO = vec3(0.42, 0.44, 0.47) * (0.75 + 0.3 * wn.y);
}
