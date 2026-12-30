shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.15, 0.1, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float y = fract(wp.y * 3.0 + 0.5) - 0.5;
	float b = smoothstep(0.10, 0.0, abs(y));
	float h = smoothstep(0.45, 0.0, abs(y));
	float f = 0.85 + 0.15 * sin(TIME * 30.0 + wp.y * 10.0);
	ALBEDO = (col.rgb * h * 0.35 + mix(col.rgb, vec3(1.0), 0.5) * b) * f;
}
