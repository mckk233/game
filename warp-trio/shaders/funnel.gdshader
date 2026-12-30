shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.25, 0.6, 1.0, 1.0);
uniform float dirn = 1.0;
varying float len;
varying vec3 wn;
varying vec3 wp;
void vertex() {
	len = length(MODEL_MATRIX[2].xyz) * UV.y;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float a = UV.x * 6.2831853;
	float s = sin(a * 3.0 + len * 2.2 - TIME * 5.0 * dirn);
	float s2 = sin(a * 2.0 - len * 3.1 + TIME * 6.0 * dirn);
	float f = 1.0 - abs(dot(normalize(CAMERA_POSITION_WORLD - wp), wn));
	float ring = smoothstep(0.92, 1.0, sin(len * 3.1415 - TIME * 6.0 * dirn));
	ALBEDO = col.rgb * (0.10 + 0.30 * f * f + 0.14 * max(s, 0.0) + 0.07 * max(s2, 0.0) + 0.22 * ring);
}
