shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 a : source_color = vec3(0.16, 0.22, 0.06);
uniform vec3 b : source_color = vec3(0.52, 0.62, 0.14);
varying vec3 wp;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = wp.xz;
	float t = TIME * 0.25;
	float n = noise(u * 0.7 + t) * 0.6 + noise(u * 1.7 - t * 1.4) * 0.4;
	float m = noise(u * 1.1 + vec2(n * 2.0, -t));
	float s = smoothstep(0.62, 0.72, m) - smoothstep(0.76, 0.9, m);
	float fr = pow(1.0 - abs(normalize(CAMERA_POSITION_WORLD - wp).y), 3.0);
	ALBEDO = mix(a, b, n * n) + b * s * 0.7 + vec3(0.35, 0.4, 0.3) * fr * 0.4;
}
