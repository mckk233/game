shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.65, 0.85, 0.95, 1.0);
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float fr = pow(1.0 - abs(dot(normalize(CAMERA_POSITION_WORLD - wp), normalize(wn))), 3.0);
	vec2 u = abs(wn.x) > 0.5 ? wp.zy : (abs(wn.y) > 0.5 ? wp.xz : wp.xy);
	float st = smoothstep(0.80, 0.86, fract((u.x + u.y) * 0.22)) * (1.0 - smoothstep(0.90, 0.96, fract((u.x + u.y) * 0.22)));
	ALBEDO = col.rgb + vec3(0.2) * st;
	ALPHA = 0.13 + 0.45 * fr + 0.08 * st;
}
