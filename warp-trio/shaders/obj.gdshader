shader_type spatial;
render_mode unshaded, cull_back;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float flash = 0.0;
varying vec3 wn;
varying vec3 wp;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 nn = normalize(wn);
	vec3 vd = normalize(CAMERA_POSITION_WORLD - wp);
	float l = 0.62 + 0.30 * nn.y + 0.10 * nn.x + 0.06 * nn.z;
	vec3 h = normalize(vd + normalize(vec3(0.3, 1.0, 0.2)));
	float sp = pow(max(dot(nn, h), 0.0), 40.0) * 0.35;
	float rim = pow(1.0 - max(dot(nn, vd), 0.0), 3.0) * 0.22;
	vec3 base = COLOR.rgb * COLOR.rgb * tint.rgb;
	vec3 lit = base * l + vec3(sp + rim * 0.5) * (1.0 - COLOR.a) + vec3(0.022, 0.025, 0.032) * (0.75 + 0.35 * nn.y) * (1.0 - COLOR.a);
	vec3 em = base * (1.25 + glow);
	ALBEDO = mix(lit, em, clamp(COLOR.a + glow, 0.0, 1.0)) + vec3(flash);
}
