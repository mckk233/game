shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.25, 0.75, 1.0, 1.0);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float ex = smoothstep(0.80, 0.93, abs(lp.x));
	float g = smoothstep(0.90, 1.0, abs(fract(lp.z * 0.5 - TIME * 0.7) * 2.0 - 1.0));
	float gx = smoothstep(0.92, 1.0, abs(fract(lp.x * 1.05) * 2.0 - 1.0));
	float s = 0.5 + 0.5 * sin(lp.z * 3.0 - TIME * 5.0);
	ALBEDO = col.rgb * (0.75 + 0.2 * s) + vec3(0.5) * ex + vec3(0.25) * g;
	ALPHA = 0.42 + 0.4 * ex + 0.18 * g + 0.10 * gx;
}
