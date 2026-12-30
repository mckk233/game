shader_type spatial;
render_mode specular_disabled;
uniform sampler2D side_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D side_nm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 deep : source_color = vec4(0.02, 0.02, 0.05, 1.0);
uniform float scl = 0.25;
uniform float glowy = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	TANGENT = abs(NORMAL.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	BINORMAL = abs(NORMAL.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec2 uv = abs(wn.z) > 0.5 ? vec2(wp.x, -wp.y) : (abs(wn.y) > 0.5 ? wp.xz : vec2(wp.z, -wp.y));
	uv *= scl;
	vec3 t = texture(side_tex, uv).rgb;
	float big = 0.8 + 0.4 * texture(side_tex, uv * 0.13 + vec2(0.37)).r;
	float ao = COLOR.r;
	vec3 c = t * tint.rgb * 1.9 * big;
	ALBEDO = mix(deep.rgb, c, ao);
	NORMAL_MAP = texture(side_nm, uv).rgb;
	NORMAL_MAP_DEPTH = 1.1;
	EMISSION = deep.rgb * (1.0 - ao) * 0.9 + c * glowy;
	ROUGHNESS = 1.0;
}
void light() {
	float d = clamp(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR * 0.42;
}
