shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform vec4 rect = vec4(-0.6, -1.0, 1.2, 2.0);
uniform vec3 eye = vec3(0.0, 0.0, 1.0);
uniform vec4 col : source_color = vec4(0.1, 0.6, 1.0, 1.0);
uniform float mode = 0.0;
uniform float grow = 1.0;
uniform float linked = 1.0;
varying vec3 lp;
varying flat float inner;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { lp = VERTEX; inner = COLOR.r; }
void fragment() {
	vec2 q = lp.xy / vec2(0.62, 1.02);
	float r = length(q) / max(grow, 0.01);
	float a = atan(q.y, q.x);
	float w = noise(vec2(a * 2.5 + 8.0, TIME * 1.6)) + noise(vec2(a * 6.0 - 3.0, TIME * -2.6 + 9.0)) * 0.6;
	float edge = 0.93 - 0.05 * w;
	if (inner < 0.5 && r > 1.03 + 0.05 * w) discard;
	vec3 c;
	if (mode > 0.5) {
		vec3 p = eye + (lp - eye) * (eye.z / max(eye.z - lp.z, 0.0001));
		vec2 uv = (p.xy - rect.xy) / rect.zw;
		c = texture(tex, vec2(uv.x, 1.0 - uv.y)).rgb;
	} else {
		float s = noise(vec2(a * 1.6 + r * 5.0 - TIME * 0.8, r * 4.0 + TIME * 0.5));
		float s2 = noise(vec2(a * 3.0 - r * 7.0 + TIME * 0.6, r * 6.0 - TIME * 0.7));
		c = col.rgb * (0.16 + 0.55 * s * s2 + 0.35 * pow(r, 4.0)) * mix(1.0, 0.8, linked);
	}
	if (inner < 0.5) {
		float k = smoothstep(edge - 0.10, edge, r);
		float hot = smoothstep(edge - 0.05, edge + 0.01, r) * (1.0 - smoothstep(edge + 0.01, edge + 0.09, r));
		c = mix(c, col.rgb * 1.15, k);
		c += mix(col.rgb, vec3(1.0), 0.55) * hot * 0.9;
		c += (1.0 - k) * col.rgb * smoothstep(0.55, 1.0, r) * 0.25;
	}
	ALBEDO = c;
}
