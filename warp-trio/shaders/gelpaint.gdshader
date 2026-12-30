shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec4 col : source_color = vec4(0.1, 0.45, 1.0, 1.0);
varying vec3 wp;
varying vec3 wn;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 u = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy);
	float n = noise(u * 4.0) * 0.6 + noise(u * 9.0) * 0.4;
	float d = length(UV - 0.5) * 2.0;
	if (d > 0.72 + n * 0.32) discard;
	vec3 vd = normalize(CAMERA_POSITION_WORLD - wp);
	vec2 g = vec2(noise(u * 6.0 + TIME * 0.12), noise(u * 6.0 + 20.0 - TIME * 0.1)) - 0.5;
	vec3 t1 = abs(wn.y) > 0.5 ? vec3(1, 0, 0) : vec3(0, 1, 0);
	vec3 t2 = cross(wn, t1);
	vec3 nn = normalize(wn + (t1 * g.x + t2 * g.y) * 0.9);
	float sp = pow(max(dot(reflect(-vd, nn), normalize(vec3(0.2, 1.0, 0.3))), 0.0), 18.0);
	ALBEDO = col.rgb * (0.55 + 0.35 * n + 0.15 * nn.y) + vec3(sp) * 0.55;
}
