shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 white_col : source_color = vec3(0.87, 0.89, 0.92);
uniform vec3 dark_col : source_color = vec3(0.23, 0.25, 0.29);
uniform vec3 light_col : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 amb_col : source_color = vec3(0.52, 0.60, 0.72);
uniform vec3 fog_col : source_color = vec3(0.40, 0.47, 0.55);
varying vec3 wp;
varying vec3 wn;
varying flat float vmat;
varying flat float vrnd;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	vmat = COLOR.b; vrnd = COLOR.a;
}
void fragment() {
	vec2 uv = UV;
	vec3 vd = normalize(CAMERA_POSITION_WORLD - wp);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float lod = clamp(1.0 - dist / 45.0, 0.0, 1.0);
	vec2 e = min(uv, 1.0 - uv);
	float ed = min(e.x, e.y);
	float n = noise(uv * 5.0 + vrnd * 40.0) * 0.5 + noise(uv * 17.0 + vrnd * 13.0) * 0.5;
	vec3 base;
	float gloss;
	if (vmat > 0.5) {
		base = white_col * (0.96 + 0.05 * (vrnd - 0.5)) * (0.97 + 0.05 * n);
		float seam = smoothstep(0.004, 0.012, ed);
		float bev = smoothstep(0.012, 0.035, ed);
		base *= mix(0.45, 1.0, mix(1.0, seam, lod));
		base *= mix(0.93, 1.0, bev);
		float half_s = smoothstep(0.0015, 0.005, abs(uv.y - 0.5));
		base *= mix(1.0, mix(0.82, 1.0, half_s), lod);
		gloss = 0.16;
	} else {
		vec2 u2 = fract(uv * 2.0); vec2 e2 = min(u2, 1.0 - u2);
		float ed2 = min(e2.x, e2.y);
		base = dark_col * (0.88 + 0.28 * (vrnd - 0.5)) * (0.86 + 0.24 * n);
		base *= mix(1.0, mix(0.45, 1.0, smoothstep(0.012, 0.03, ed2)), lod);
		base += dark_col * 0.35 * lod * (smoothstep(0.03, 0.045, ed2) - smoothstep(0.045, 0.07, ed2));
		vec2 b = abs(u2 - 0.5) - 0.40;
		float bolt = smoothstep(0.022, 0.014, length(b));
		base = mix(base, dark_col * 1.7, bolt * lod);
		gloss = 0.26;
	}
	float ao = COLOR.g;
	float li = COLOR.r * 2.0;
	vec3 nn = normalize(wn);
	vec3 lit = base * (amb_col * (0.66 + 0.16 * nn.y) * ao + light_col * li * mix(0.72, 1.0, ao));
	vec3 r = reflect(-vd, nn);
	float fr = pow(1.0 - max(dot(vd, nn), 0.0), 4.0);
	float strip = smoothstep(0.55, 1.0, r.y) * (0.6 + 0.4 * n);
	lit += light_col * gloss * (strip * 0.22 + fr * 0.35) * (li + 0.25) * ao;
	float fog = 1.0 - exp(-dist * 0.011);
	ALBEDO = mix(lit, fog_col, fog * 0.75);
}
